// Appwrite Function, triggered on create of orders and support tickets:
//   databases.<DB>.collections.<orders>.documents.*.create
//   databases.<DB>.collections.<support_ticket>.documents.*.create
// It runs for orders from both the app and the website.
import { clients, env, syncOrder, syncTicket } from './shared.js';

export default async ({ req, res, log, error }) => {
  const doc = req.bodyJson || {};
  const event = req.headers['x-appwrite-event'] || '';
  const c = clients(req.headers['x-appwrite-key']);
  try {
    if (event.includes(`.collections.${env().orders}.`)) await syncOrder(c, doc, log);
    else if (event.includes(`.collections.${env().tickets}.`)) await syncTicket(c, doc);
    return res.json({ ok: true });
  } catch (e) {
    error(e.message);
    return res.json({ ok: false, error: e.message }, 500);
  }
};
