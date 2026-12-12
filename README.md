# Premify LK — Android app (Flutter)

One Android app for the three Premify LK roles. After sign-in it opens the
**Customer**, **Manager** or **Admin** experience from the account's Appwrite
labels, the same way premifylk.com does. It talks to the **same Appwrite
project** as the website, so products, orders, tickets and chat stay in sync.

Built from the Claude Design handoff (`Premify LK App.dc.html`) and the
"Flutter app UI design guide": Material 3, the Premify LK design system
(Geist, amber on neutral, 4dp grid), light and dark themes.

## Status

| Part | State |
|---|---|
| Design system: tokens, theme, shared components | Done (`lib/core/theme`, `lib/widgets`) |
| Role-based sign-in (email + password, emailed 6-digit code) | Done |
| Customer app, CU-01 – CU-52 | Done, see the screen map below |
| Manager app, MG-01 – MG-28 | Done, see the staff screen map below |
| Admin app, AD-01 – AD-45 | Done, see the staff screen map below |
| Push notifications (FCM) | Needs backend; in-app list is built from orders, renewals and ticket replies |

## Run it

```bash
cp env/example.json env/dev.json        # fill in your Appwrite IDs (git-ignored)
echo "appwrite.project=<your-project-id>" >> android/local.properties   # Google sign-in callback
flutter pub get
flutter run --dart-define-from-file=env/dev.json
```

The IDs are the same ones the website reads from its `NEXT_PUBLIC_APPWRITE_*`
variables. The endpoint (`https://sgp.cloud.appwrite.io/v1`) and project ID
(`692b1aec002a2d833dd1`, "Premify LK") are built in as defaults; the database
ID still comes from your env file. Without it the app opens an "App not
configured" screen.

**Check the connection:** tap **Send a ping** (Settings → Backend connection,
or on the "App not configured" screen). It calls `client.ping()` and shows
the response time, or the error if the app can't reach the project. If it
fails on a phone, add the Android platform in the Appwrite console (step 1
below).

Release build: `flutter build apk --release --dart-define-from-file=env/prod.json`

## Backend setup (one time, in the Appwrite console)

The website reaches Appwrite only from its Next.js server with the secret API
key, and its collections have no per-user permissions. The app can't hold that
key, so it uses the Appwrite SDK with the signed-in user's session. That
needs these changes in the console:

1. **Platform.** Add an Android app with package name `lk.premify.premify_lk`.
2. **Auth.** Keep Email/Password on. Turn on Google OAuth if you want
   "Continue with Google". The emailed sign-in code uses Appwrite's email MFA
   challenge. The "Forgot password" code uses Appwrite's recovery OTP, which needs
   Appwrite 1.8+ (Cloud has it). Brand the email templates under
   Auth → Templates.
3. **Collection permissions** (Settings → Permissions on each collection):

   | Collection / bucket | Permissions | Document security |
   |---|---|---|
   | products | Read: Any · Update: label `admin`, `manager` · Create/Delete: label `admin` | Off |
   | categories, reviews | Read: Any | Off |
   | faq | Read: Any · Create/Update/Delete: label `admin` | Off |
   | orders | Create: Users · Read/Update: label `admin`, `manager` | **On** |
   | support_ticket | Create: Any · Read/Update: label `admin`, `manager` | **On** |
   | chat_messages | Create: Users · Read/Update: label `admin`, `manager` | **On** |
   | newsletter_subscribers | Create: Any · Read/Delete: label `admin` | Off |
   | customer | Read/Update: label `admin` | Off |
   | managers | Read/Create/Update: label `admin` | Off |
   | product_requests (new, see below) | Create: Any · Read: label `admin`, `manager` | Off |
   | Payment_Receipts bucket (`697f9c13…`) | Create: Users · Read: label `admin`, `manager` | **On** (file security) |
   | product images bucket | Read: Any · Create: Users (profile photos and product images) · Delete: label `admin` | On |

   The app sets per-document permissions on everything it creates: the
   customer can read their own order, slip, ticket and chat messages, and staff
   can read and update them. Roles are the Appwrite user labels the website
   already uses: `admin` for the owner, `manager` for managers.

4. **New attributes** (optional; the app drops them if missing, like the website does):
   `orders.paymentStatus` (string), `orders.source` (string),
   `support_ticket.priority` (string).
   New collection `product_requests`: `productName`, `plan`, `notes`,
   `whatsapp`, `email`, `name`, `status` (strings). Until it exists, "Request
   a product" falls back to WhatsApp.

5. **Function `order-sync`** (`appwrite/functions/order-sync`, Node 18+).
   Deploy it with events `databases.*.collections.orders.documents.*.create`
   and `databases.*.collections.support_ticket.documents.*.create`, and the
   scopes `databases.read`, `databases.write`, `users.read`, `users.write`.
   It gives customers read access to orders and tickets created on the
   website. For app orders it also does what the website's `createOrder` does
   on the server: it adds the `customer` label and updates the customers table.

6. **Backfill once**, so existing website orders and tickets show up in the app:
   ```bash
   cd appwrite/functions/order-sync && npm install
   APPWRITE_ENDPOINT=… APPWRITE_PROJECT=… APPWRITE_API_KEY=… APPWRITE_DATABASE_ID=… npm run backfill
   ```
   It only adds permissions.

7. **Chat.** Set `SUPPORT_AGENT_ID` to the Appwrite user ID that should answer
   new customer chats. Later replies go to whichever staff member wrote last.

8. **Function `staff-api`** (`appwrite/functions/staff-api`, Node 18+, no
   events, Execute: Any). It does the jobs that need the server key: manager
   invites and verification, blocking accounts, listing users, syncing
   customers, status and delivery emails, newsletters, and "sign out all
   devices". Each action checks the caller's labels from the
   `x-appwrite-user-id` header; only `verify-manager` is public.
   Scopes: `users.read`, `users.write`, `databases.read`, `databases.write`.
   Variables: `APPWRITE_API_KEY`, `APPWRITE_DATABASE_ID`, the collection IDs
   (`APPWRITE_ORDERS_COLLECTION_ID`, `APPWRITE_MANAGERS_COLLECTION_ID`,
   `APPWRITE_CUSTOMERS_COLLECTION_ID`, `APPWRITE_SUBSCRIBERS_COLLECTION_ID`,
   all optional with the website's defaults), `APP_URL` (invite links), and
   `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM` (the
   website's mail account). Put its function ID in `STAFF_API_FUNCTION_ID`.
   Without it the staff app still runs, but those actions show an error
   and delivery falls back to WhatsApp.

9. **Email links (optional).** Serve `/.well-known/assetlinks.json` on
   premifylk.com for `lk.premify.premify_lk` so verification links open the app
   (`/verify?userId=…&secret=…`).

## Project layout

```
lib/
  core/            config (dart-defines), theme tokens, formatting, validators
  data/            models (same shape as the website's types/index.ts), Appwrite repositories
  state/           Riverpod: session, cart + wishlist (saved on device), data providers
  widgets/         component sheet: Btn, PField, PBadge/StatusBadge/StockBadge, ProductCard, sheets, dialogs
  features/
    auth/          splash, onboarding, login, 2FA code, sign up, forgot password, verify, notification prompt
    shop/          home, search, shop + filter sheet, categories, category, deals, product, reviews, viewer, wishlist, request
    buy/           cart + guest sign-in sheet, checkout (details, payment, slip upload), order placed
    account/       account, orders, order detail, slip, subscriptions, notifications, settings + password sheet
    help/          support, ticket, chat list + thread (Appwrite Realtime), help centre, about, contact, legal
    system/        message screens (verified, expired, maintenance, offline, error, not found, update)
    staff/         Manager + Admin: shell, dashboard, orders + order detail sheets, slip check,
                   manual order, products + form, inventory, customers, users, managers,
                   support desk + FAQ, subscribers, newsletter, chat, settings
appwrite/functions/order-sync/   server-side sync + one-time backfill
appwrite/functions/staff-api/    server-key actions for staff (invites, blocking, emails)
test/              every customer, manager and admin screen rendered at 360×800 in light and dark against fake data
```

## Screen map (customer)

| ID | Screen | Route |
|---|---|---|
| CU-01 | Splash | `/splash` |
| CU-02 | Onboarding | `/onboarding` |
| CU-03 | Login | `/login` |
| CU-04 | Login code (2FA) | `/otp` |
| CU-05/06 | Sign up · Check your email | `/signup` |
| CU-07 | Email verified / link expired | `/verify`, `/msg/verify-ok`, `/msg/verify-exp` |
| CU-08–10 | Forgot password (email, code, new password) | `/forgot` |
| CU-11 | Wrong portal | Not needed: one app routes each role after sign-in |
| CU-12 | Notification prompt | sheet after first sign-in |
| CU-13 | Home (+ offline banner) | `/home` |
| CU-14 | Search | `/search` |
| CU-15/16 | Shop · Filter & sort sheet | `/shop` |
| CU-17/18 | Categories · Category page | `/categories`, `/category/:name` |
| CU-19 | Deals & plans | `/deals` |
| CU-20–22 | Product · All reviews · Image viewer | `/product/:id`, `…/reviews`, `…/viewer` |
| CU-23 | Wishlist | `/wishlist` |
| CU-24 | Request a product | `/request` |
| CU-25/26 | Cart · Sign in to check out | `/cart` |
| CU-27–29 | Checkout details · payment · slip source sheet | `/checkout` |
| CU-30 | Order placed | `/placed/:id` |
| CU-31–33 | Account · My orders · Order detail | `/account`, `/orders`, `/order/:id` |
| CU-34 | My payment slip | `/order/:id/slip` |
| CU-35 | My subscriptions | `/subscriptions` |
| CU-36 | Notifications | `/notifications` |
| CU-37/38 | Support · Ticket detail | `/support`, `/ticket/:id` |
| CU-39/40 | Chat list · thread | `/chats`, `/chat` |
| CU-41/42 | Settings · Change password | `/settings` |
| CU-43–46 | Help centre · About · Contact · Legal | `/help`, `/about`, `/contact`, `/legal` |
| CU-47–51 | Unsubscribe, maintenance, offline, error, not found, update | `/msg/:kind` |
| CU-52 | Log out dialog | Account, Settings |

## Screen map (staff)

Managers and admins share one app; admins get the extra screens and the money.

| Screens | Route | File |
|---|---|---|
| AD-06 / MG-08 Dashboard, AD-07 sales report PDF | `/staff` | `staff/dashboard_screen.dart` |
| AD-08 / MG-09 Notifications | `/staff/notifications` | `staff/orders_screens.dart` |
| AD-09 / MG-10 Orders, AD-10 / MG-11 date range | `/staff/orders`, `/staff/range` | `staff/orders_screens.dart` |
| AD-11 / MG-12 Order detail, AD-12 status, AD-14 edit item, AD-15 delivery, AD-16 refund, AD-17 history | `/staff/order/:id`, `…/history` | `staff/order_actions.dart` |
| AD-13 / MG-14 Slip check | `/staff/order/:id/slip` | `staff/order_actions.dart` |
| AD-18 – AD-20 Manual order, product picker, saved | `/staff/new-order` | `staff/manual_order.dart` |
| AD-21 – AD-22 Products + quick view, MG-19 – MG-20 catalogue | `/staff/p`, `/staff/catalogue` | `staff/catalog_screens.dart` |
| AD-23 – AD-26 Product form, variations, images | `/staff/product/new`, `…/:id/edit` | `staff/product_form.dart` |
| AD-27 / MG-17 Inventory, MG-18 restock | `/staff/inventory` (manager tab) | `staff/catalog_screens.dart` |
| AD-28 – AD-34 Customers, users, managers | `/staff/customers`, `/staff/users`, `/staff/managers` | `staff/people_screens.dart` |
| AD-35 – AD-37 / MG-21 – MG-22 Support desk, tickets, FAQs | `/staff/support`, `/staff/ticket/:id` | `staff/engage_screens.dart` |
| AD-38 – AD-39 Subscribers, newsletter | `/staff/subscribers`, `/staff/newsletter` | `staff/engage_screens.dart` |
| AD-40 – AD-41 / MG-23 – MG-24 Chat | `/staff/chat`, `/staff/chat/:userId` | `staff/engage_screens.dart` |
| AD-42 – AD-44 / MG-25 – MG-27 More, settings, sign out | `/staff/more`, `/staff/settings` | `staff/more_screens.dart` |
| MG-05 – MG-06 Invite link, set password | `/manager/verify`, `/staff/set-password` | `staff/more_screens.dart` |

Admin-only routes send managers back to the dashboard, and managers never see
revenue, profit or cost prices.

## Where the app differs from the prototype

- **Real data.** The prototype's demo products, orders, tickets and chat are
  replaced by Appwrite data. Product art uses the product's real image when it
  has one, and the design's monogram tile when it doesn't.
- **Deals** are products whose longer plans cost less than paying monthly
  ("Save x%"), with a countdown to Monday midnight. The backend has no
  separate deals table.
- **Subscriptions** come from completed orders where staff set
  `subscriptionStart` and `subscriptionEnd`.
- **Wishlist and cart** are kept on the device, as they are on the website.

## Tests

```bash
flutter analyze
flutter test                     # renders every customer, manager and admin route, light + dark
flutter test --update-goldens    # also writes screenshots to test/goldens/
```
