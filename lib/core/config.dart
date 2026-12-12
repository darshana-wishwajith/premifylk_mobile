/// Backend configuration. Values are passed at build time and override
/// the defaults below (the Premify LK project on Appwrite Cloud, Singapore), e.g.
///
///   flutter run --dart-define-from-file=env/dev.json
///
/// See env/example.json. They are the same IDs the premifylk website reads
/// from its NEXT_PUBLIC_APPWRITE_* variables, so both apps share one backend.
abstract final class Env {
  static const endpoint = String.fromEnvironment('APPWRITE_ENDPOINT', defaultValue: 'https://sgp.cloud.appwrite.io/v1');
  static const project = String.fromEnvironment('APPWRITE_PROJECT', defaultValue: '692b1aec002a2d833dd1');
  static const projectName = String.fromEnvironment('APPWRITE_PROJECT_NAME', defaultValue: 'Premify LK');
  static const databaseId = String.fromEnvironment('APPWRITE_DATABASE_ID');

  static const productsCollection = String.fromEnvironment('APPWRITE_PRODUCTS_COLLECTION_ID', defaultValue: 'products');
  static const categoriesCollection = String.fromEnvironment('APPWRITE_CATEGORIES_COLLECTION_ID', defaultValue: 'categories');
  static const ordersCollection = String.fromEnvironment('APPWRITE_ORDERS_COLLECTION_ID', defaultValue: 'orders');
  static const customersCollection = String.fromEnvironment('APPWRITE_CUSTOMERS_COLLECTION_ID', defaultValue: 'customer');
  static const faqsCollection = String.fromEnvironment('APPWRITE_FAQS_COLLECTION_ID', defaultValue: 'faq');
  static const ticketsCollection = String.fromEnvironment('APPWRITE_SUPPORT_TICKETS_COLLECTION_ID', defaultValue: 'support_ticket');
  static const subscribersCollection = String.fromEnvironment('APPWRITE_SUBSCRIBERS_COLLECTION_ID', defaultValue: 'newsletter_subscribers');
  static const reviewsCollection = String.fromEnvironment('APPWRITE_REVIEWS_COLLECTION_ID', defaultValue: 'reviews');
  static const chatCollection = String.fromEnvironment('APPWRITE_CHAT_COLLECTION_ID', defaultValue: 'chat_messages');
  static const managersCollection = String.fromEnvironment('APPWRITE_MANAGERS_COLLECTION_ID', defaultValue: 'managers');
  static const productRequestsCollection = String.fromEnvironment('APPWRITE_PRODUCT_REQUESTS_COLLECTION_ID', defaultValue: 'product_requests');

  /// Product images (the website's NEXT_PUBLIC_APPWRITE_BUCKET_ID).
  static const productBucket = String.fromEnvironment('APPWRITE_BUCKET_ID');

  /// Payment slips. The website hard-codes this bucket in actions/orders.ts.
  static const paymentBucket = String.fromEnvironment('APPWRITE_PAYMENT_BUCKET_ID', defaultValue: '697f9c13000599e340c6');

  /// Where Appwrite's email verification link points (must be a platform
  /// registered in the Appwrite console).
  static const verifyUrl = String.fromEnvironment('VERIFY_URL', defaultValue: 'https://premifylk.com/verify');

  /// Public contact details shown in the app.
  static const whatsapp = String.fromEnvironment('SUPPORT_WHATSAPP', defaultValue: '+94777001122');
  static const supportPhone = String.fromEnvironment('SUPPORT_PHONE', defaultValue: '+94812223344');
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL', defaultValue: 'hello@premifylk.com');

  /// Bank account customers transfer to. Shown on checkout step 2.
  static const bankName = String.fromEnvironment('BANK_NAME', defaultValue: 'Commercial Bank of Ceylon');
  static const bankBranch = String.fromEnvironment('BANK_BRANCH', defaultValue: 'Kandy City');
  static const bankAccountName = String.fromEnvironment('BANK_ACCOUNT_NAME', defaultValue: 'Premify LK (Pvt) Ltd');
  static const bankAccountNumber = String.fromEnvironment('BANK_ACCOUNT_NUMBER', defaultValue: '8001 2345 6789');

  /// Appwrite user ID of the staff account that answers new customer chats
  /// (the website lets customers pick from staff; the app opens this one).
  static const supportAgentId = String.fromEnvironment('SUPPORT_AGENT_ID');
  static const supportAgentName = String.fromEnvironment('SUPPORT_AGENT_NAME', defaultValue: 'Premify support');

  /// The staff-api Appwrite Function (email, users, manager accounts).
  static const staffApiFunction = String.fromEnvironment('STAFF_API_FUNCTION_ID');

  /// Owner email; it always gets the admin role, as on the website.
  static const ownerEmail = String.fromEnvironment('OWNER_EMAIL', defaultValue: 'admin@premifylk.com');

  static bool get isConfigured => project.isNotEmpty && databaseId.isNotEmpty;
}
