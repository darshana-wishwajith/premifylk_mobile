// staff-api: server actions for the Admin and Manager apps.
// Executed from the app with Functions.createExecution (synchronously).
// Appwrite passes the caller's user ID in x-appwrite-user-id; every action
// checks the caller's labels here, so the app can't do more than the role allows.
//
// Variables (Function settings): APPWRITE_API_KEY is provided via the
// x-appwrite-key header (enable "Scopes" users.read/write, databases.read/write),
// SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS, SMTP_FROM, APP_URL,
// APPWRITE_DATABASE_ID, APPWRITE_ORDERS_COLLECTION_ID, APPWRITE_MANAGERS_COLLECTION_ID,
// APPWRITE_CUSTOMERS_COLLECTION_ID, APPWRITE_SUBSCRIBERS_COLLECTION_ID.
import crypto from 'node:crypto';
import nodemailer from 'nodemailer';
import { Client, Databases, Users, Query, ID } from 'node-appwrite';

const E = process.env;
const DB = E.APPWRITE_DATABASE_ID;
const COL = {
  orders: E.APPWRITE_ORDERS_COLLECTION_ID || 'orders',
  managers: E.APPWRITE_MANAGERS_COLLECTION_ID || 'managers',
  customers: E.APPWRITE_CUSTOMERS_COLLECTION_ID || 'customer',
  subscribers: E.APPWRITE_SUBSCRIBERS_COLLECTION_ID || 'newsletter_subscribers',
};
const APP_URL = E.APP_URL || 'https://premifylk.com';

const STATUS_TEXT = {
  pending: 'We received your order and are checking your payment slip.',
  paid: 'Your payment is verified. We are preparing your subscription.',
  processing: 'We are activating your subscription now.',
  completed: 'Your order is complete. Your details were sent separately.',
  cancelled: 'Your order was cancelled. Reply to this email if you have questions.',
  refunded: 'We refunded your order to your bank account.',
};

const esc = (s) => String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

function mailer() {
  const port = Number(E.SMTP_PORT) || 587;
  return nodemailer.createTransport({ host: E.SMTP_HOST, port, secure: port === 465, requireTLS: port === 587, auth: { user: E.SMTP_USER, pass: E.SMTP_PASS } });
}

const from = () => `"Premify LK" <${E.SMTP_FROM || E.SMTP_USER}>`;

function frame(title, body) {
  return `<div style="font-family:Arial,sans-serif;max-width:600px;margin:0 auto;border:1px solid #e5e5e5;border-radius:12px;overflow:hidden">
<div style="background:#171717;padding:24px;text-align:center"><span style="color:#F59E0B;font-size:22px;font-weight:700">PREMIFY LK</span></div>
<div style="padding:28px 24px;color:#171717;line-height:1.6"><h2 style="margin:0 0 12px;font-size:18px">${esc(title)}</h2>${body}</div>
<div style="background:#f5f5f5;padding:16px;text-align:center;font-size:12px;color:#737373">Premify LK · Premium tools for everyone</div></div>`;
}

export default async ({ req, res, log, error }) => {
  const client = new Client()
    .setEndpoint(E.APPWRITE_FUNCTION_API_ENDPOINT)
    .setProject(E.APPWRITE_FUNCTION_PROJECT_ID)
    .setKey(req.headers['x-appwrite-key'] || E.APPWRITE_API_KEY);
  const db = new Databases(client);
  const users = new Users(client);
  const body = req.bodyJson || {};
  const action = body.action;
  const fail = (msg, code = 400) => res.json({ ok: false, error: msg }, code);

  try {
    // Public action: manager invite link (MG-05). Token is the proof.
    if (action === 'verify-manager') {
      const r = await db.listDocuments(DB, COL.managers, [Query.equal('email', String(body.email || '')), Query.equal('verification_token', String(body.token || '')), Query.limit(1)]);
      const m = r.documents[0];
      if (!m || !body.token) return fail('This invite link is invalid or was already used.', 404);
      await db.updateDocument(DB, COL.managers, m.$id, { verification_token: '', isVerified: true }).catch(() => db.updateDocument(DB, COL.managers, m.$id, { verification_token: '' }));
      await users.updateEmailVerification(m.$id, true).catch(() => {});
      return res.json({ ok: true, name: m.name });
    }

    const uid = req.headers['x-appwrite-user-id'];
    if (!uid) return fail('Sign in first.', 401);
    const me = await users.get(uid);
    const labels = me.labels || [];
    const isAdmin = labels.includes('admin');
    const isStaff = isAdmin || labels.includes('manager');
    if (!isStaff) return fail('This needs a staff account.', 403);
    const adminOnly = () => { if (!isAdmin) throw Object.assign(new Error('Only the owner can do that.'), { code: 403 }); };

    switch (action) {
      // ---------------------------------------------------- emails (staff)
      case 'notify-status': {
        const o = await db.getDocument(DB, COL.orders, String(body.orderId));
        if (!o.customerEmail) return res.json({ ok: true, skipped: true });
        const no = o.$id.slice(0, 8).toUpperCase();
        const note = body.note ? `<p style="background:#f5f5f5;padding:12px;border-radius:8px">${esc(body.note)}</p>` : '';
        await mailer().sendMail({ from: from(), to: o.customerEmail, subject: `Order #${no} – ${String(o.status).replace(/^./, (c) => c.toUpperCase())}`, html: frame(`Hi ${o.customerName || 'there'},`, `<p>${STATUS_TEXT[o.status] || 'Your order was updated.'}</p>${note}<p>Order <b>#${no}</b></p>`) });
        return res.json({ ok: true });
      }
      case 'send-delivery': {
        const o = await db.getDocument(DB, COL.orders, String(body.orderId));
        const msg = `<pre style="background:#f8fafc;border:1px solid #e2e8f0;border-radius:8px;padding:16px;font-family:Menlo,monospace;white-space:pre-wrap">${esc(body.message)}</pre>`;
        const chip = body.product ? `<span style="background:#FEF3C7;color:#B45309;padding:4px 8px;border-radius:4px;font-size:12px;font-weight:600">${esc(body.product)}</span>` : '';
        await mailer().sendMail({ from: from(), to: o.customerEmail, subject: String(body.subject || 'Your delivery details'), html: frame(`Hi ${o.customerName || 'there'},`, `${chip}<p>Here are your details:</p>${msg}<p>Keep them private. Reply on WhatsApp if anything doesn't work.</p>`) });
        return res.json({ ok: true });
      }
      case 'message-customer': {
        await mailer().sendMail({ from: from(), to: String(body.to), subject: String(body.subject || 'About your Premify LK order'), html: frame('Hi there,', `<p>${esc(body.message).replace(/\n/g, '<br>')}</p>`) });
        return res.json({ ok: true });
      }

      // ---------------------------------------------------- admin only
      case 'list-users': {
        adminOnly();
        const out = [];
        let cursor = null;
        for (let i = 0; i < 20; i++) {
          const r = await users.list([Query.limit(100), ...(cursor ? [Query.cursorAfter(cursor)] : [])]);
          out.push(...r.users.map((u) => ({ $id: u.$id, name: u.name, email: u.email, labels: u.labels, emailVerification: u.emailVerification, status: u.status, registration: u.registration, accessedAt: u.accessedAt })));
          if (r.users.length < 100) break;
          cursor = r.users.at(-1).$id;
        }
        return res.json({ ok: true, users: out });
      }
      case 'set-user-active': {
        adminOnly();
        if (body.userId === uid) return fail("You can't block your own account.");
        await users.updateStatus(String(body.userId), !!body.active);
        if (!body.active) await users.deleteSessions(String(body.userId)).catch(() => {});
        return res.json({ ok: true });
      }
      case 'set-customer-status': {
        adminOnly();
        const c = await db.getDocument(DB, COL.customers, String(body.customerId));
        await db.updateDocument(DB, COL.customers, c.$id, { status: body.status });
        if (c.userId) {
          await users.updateStatus(c.userId, body.status !== 'blocked').catch(() => {});
          if (body.status === 'blocked') await users.deleteSessions(c.userId).catch(() => {});
        }
        return res.json({ ok: true });
      }
      case 'sync-customers': {
        adminOnly();
        const leads = await db.listDocuments(DB, COL.customers, [Query.equal('status', 'lead'), Query.limit(1000)]);
        let n = 0;
        for (const c of leads.documents) {
          const u = await users.list([Query.equal('email', c.email)]);
          if (u.total) {
            await db.updateDocument(DB, COL.customers, c.$id, { status: 'active', userId: u.users[0].$id });
            n++;
          }
        }
        return res.json({ ok: true, updated: n });
      }
      case 'create-manager': {
        adminOnly();
        const password = body.password || crypto.randomBytes(5).toString('hex');
        const u = await users.create(ID.unique(), String(body.email), undefined, password, String(body.name));
        await users.updateLabels(u.$id, ['manager']);
        await users.updatePrefs(u.$id, { mustChangePassword: true, whatsapp: body.whatsapp || '' });
        const token = crypto.randomBytes(32).toString('hex');
        await db.createDocument(DB, COL.managers, u.$id, { name: body.name, email: body.email, whatsapp_number: body.whatsapp || '', nic: body.nic || '', status: true, verification_token: token, ...(body.photo ? { profile_pic: body.photo } : {}) });
        const link = `${APP_URL}/manager/verify?email=${encodeURIComponent(body.email)}&token=${token}`;
        await mailer().sendMail({ from: from(), to: body.email, subject: 'Welcome to the Premify LK team', html: frame(`Welcome, ${body.name}`, `<p>The owner created your manager account.</p><p>Temporary password: <b style="font-family:monospace">${esc(password)}</b></p><p><a href="${link}" style="background:#F59E0B;color:#171717;padding:10px 16px;border-radius:8px;text-decoration:none;font-weight:600">Verify your account</a></p><p>You'll set your own password the first time you sign in.</p>`) });
        return res.json({ ok: true, id: u.$id });
      }
      case 'update-manager': {
        adminOnly();
        const id = String(body.id);
        const data = {};
        for (const k of ['name', 'whatsapp_number', 'nic', 'profile_pic']) if (body[k] !== undefined) data[k] = body[k];
        if (body.active !== undefined) data.status = !!body.active;
        await db.updateDocument(DB, COL.managers, id, data);
        if (body.name) await users.updateName(id, body.name).catch(() => {});
        if (body.active !== undefined) {
          await users.updateStatus(id, !!body.active).catch(() => {});
          if (!body.active) await users.deleteSessions(id).catch(() => {});
        }
        if (body.password) {
          await users.updatePassword(id, body.password);
          await users.updatePrefs(id, { ...(await users.getPrefs(id)), mustChangePassword: true });
        }
        return res.json({ ok: true });
      }
      case 'manager-stats': {
        adminOnly();
        const since = body.since ? [Query.greaterThanEqual('$updatedAt', String(body.since))] : [];
        const r = await db.listDocuments(DB, COL.orders, [Query.equal('processedBy', String(body.id)), Query.notEqual('status', 'cancelled'), ...since, Query.limit(1)]);
        return res.json({ ok: true, count: r.total });
      }
      case 'newsletter': {
        adminOnly();
        const subs = await db.listDocuments(DB, COL.subscribers, [Query.equal('active', true), Query.limit(5000)]);
        const t = mailer();
        let sent = 0, failed = 0;
        for (const s of subs.documents) {
          try {
            await t.sendMail({ from: from(), to: s.email, subject: String(body.subject), html: frame(String(body.subject), `${body.html}<hr style="border:0;border-top:1px solid #eee;margin:20px 0"><p style="font-size:12px;color:#999;text-align:center">You subscribed to Premify LK deals. <a href="${APP_URL}/unsubscribe?email=${encodeURIComponent(s.email)}" style="color:#B45309">Unsubscribe</a></p>`) });
            sent++;
          } catch (e) {
            failed++;
            log(`newsletter to ${s.email} failed: ${e.message}`);
          }
        }
        return res.json({ ok: true, sent, failed });
      }
      case 'sign-out-all': {
        await users.deleteSessions(uid);
        return res.json({ ok: true });
      }
      default:
        return fail(`Unknown action "${action}".`);
    }
  } catch (e) {
    error(e.message);
    return fail(e.message, e.code === 403 ? 403 : 500);
  }
};
