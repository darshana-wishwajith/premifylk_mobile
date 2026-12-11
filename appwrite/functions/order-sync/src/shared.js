// Shared logic for the function and the backfill script. It mirrors what the
// website's createOrder server action does after saving an order, so orders
// placed from the app and from premifylk.com end up identical.
import { Client, Databases, Users, Query, Permission, Role, ID } from 'node-appwrite';

export function clients(key) {
  const client = new Client()
    .setEndpoint(process.env.APPWRITE_FUNCTION_API_ENDPOINT || process.env.APPWRITE_ENDPOINT)
    .setProject(process.env.APPWRITE_FUNCTION_PROJECT_ID || process.env.APPWRITE_PROJECT)
    .setKey(key || process.env.APPWRITE_API_KEY);
  return { databases: new Databases(client), users: new Users(client) };
}

export const env = () => ({
  db: process.env.APPWRITE_DATABASE_ID,
  orders: process.env.APPWRITE_ORDERS_COLLECTION_ID || 'orders',
  customers: process.env.APPWRITE_CUSTOMERS_COLLECTION_ID || 'customer',
  tickets: process.env.APPWRITE_SUPPORT_TICKETS_COLLECTION_ID || 'support_ticket',
});

const staff = [
  Permission.read(Role.label('admin')),
  Permission.read(Role.label('manager')),
  Permission.update(Role.label('admin')),
  Permission.update(Role.label('manager')),
  Permission.delete(Role.label('admin')),
];

/** Gives the customer (matched by email) read access, keeps staff access. */
export async function syncOrder({ databases, users }, order, log = console.log) {
  const { db, orders, customers } = env();
  const email = (order.customerEmail || '').trim().toLowerCase();
  if (!email) return;

  const found = await users.list([Query.equal('email', email)]);
  const user = found.users[0];

  const perms = new Set([...(order.$permissions || []), ...staff]);
  if (user) perms.add(Permission.read(Role.user(user.$id)));
  await databases.updateDocument(db, orders, order.$id, {}, [...perms]);

  // The website's createOrder already does the rest for its own orders.
  if (order.source !== 'android') return;

  if (user && !(user.labels || []).includes('customer')) {
    await users.updateLabels(user.$id, [...(user.labels || []), 'customer']);
  }

  // Customer record, like the website's "lead"/"active" customers table.
  const existing = await databases.listDocuments(db, customers, [Query.equal('email', email), Query.limit(1)]);
  const now = new Date().toISOString();
  if (existing.total === 0) {
    await databases.createDocument(db, customers, ID.unique(), {
      name: order.customerName || email,
      email,
      whatsapp: order.customerWhatsapp || '',
      totalOrders: 1,
      totalSpent: Number(order.amount) || 0,
      lastOrderDate: now,
      status: user ? 'active' : 'lead',
      userId: user ? user.$id : null,
    }).catch((e) => log(`customer create skipped: ${e.message}`));
  } else {
    const c = existing.documents[0];
    await databases.updateDocument(db, customers, c.$id, {
      totalOrders: (c.totalOrders || 0) + 1,
      totalSpent: (c.totalSpent || 0) + (Number(order.amount) || 0),
      lastOrderDate: now,
      ...(user ? { status: 'active', userId: user.$id } : {}),
    }).catch((e) => log(`customer update skipped: ${e.message}`));
  }
}

/** Read access for the ticket's customer (website tickets have none). */
export async function syncTicket({ databases, users }, ticket) {
  const { db, tickets } = env();
  const email = (ticket.customerEmail || '').trim().toLowerCase();
  if (!email) return;
  const found = await users.list([Query.equal('email', email)]);
  const user = found.users[0];
  const perms = new Set([...(ticket.$permissions || []), ...staff]);
  if (user) {
    perms.add(Permission.read(Role.user(user.$id)));
    perms.add(Permission.update(Role.user(user.$id)));
  }
  await databases.updateDocument(db, tickets, ticket.$id, {}, [...perms]);
}
