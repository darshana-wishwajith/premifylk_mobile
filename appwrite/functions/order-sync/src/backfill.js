// One-time: give existing website orders and tickets customer read access so
// they appear in the app. Run with an API key that has databases + users scopes:
//   APPWRITE_ENDPOINT=... APPWRITE_PROJECT=... APPWRITE_API_KEY=... \
//   APPWRITE_DATABASE_ID=... npm run backfill
// It only adds permissions; it never removes data. Customer totals are not
// touched (pass --orders-only to skip tickets).
import { Query } from 'node-appwrite';
import { clients, env } from './shared.js';
import { Permission, Role } from 'node-appwrite';

const c = clients();
const { db, orders, tickets } = env();
const staff = [Permission.read(Role.label('admin')), Permission.read(Role.label('manager')), Permission.update(Role.label('admin')), Permission.update(Role.label('manager')), Permission.delete(Role.label('admin'))];
const userIds = new Map();

async function userFor(email) {
  const key = (email || '').trim().toLowerCase();
  if (!key) return null;
  if (!userIds.has(key)) {
    const r = await c.users.list([Query.equal('email', key)]);
    userIds.set(key, r.users[0]?.$id || null);
  }
  return userIds.get(key);
}

async function run(collection, withUpdate) {
  let cursor = null, n = 0;
  for (;;) {
    const q = [Query.limit(100), ...(cursor ? [Query.cursorAfter(cursor)] : [])];
    const page = await c.databases.listDocuments(db, collection, q);
    for (const d of page.documents) {
      const uid = await userFor(d.customerEmail);
      const perms = new Set([...(d.$permissions || []), ...staff]);
      if (uid) {
        perms.add(Permission.read(Role.user(uid)));
        if (withUpdate) perms.add(Permission.update(Role.user(uid)));
      }
      await c.databases.updateDocument(db, collection, d.$id, {}, [...perms]);
      n++;
    }
    if (page.documents.length < 100) break;
    cursor = page.documents.at(-1).$id;
  }
  console.log(`${collection}: updated ${n} documents`);
}

await run(orders, false);
if (!process.argv.includes('--orders-only')) await run(tickets, true);
