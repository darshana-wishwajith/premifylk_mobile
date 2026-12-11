// ignore_for_file: deprecated_member_use
// Staff (Admin / Manager) data access. Staff read and update collections
// through label-based collection permissions (label:admin, label:manager).
// Anything that needs the secret API key — sending email, the Users API,
// creating manager accounts — goes through the `staff-api` Appwrite Function,
// which checks the caller's labels on the server.
import 'dart:convert';

import 'package:appwrite/appwrite.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import 'backend.dart';
import 'models.dart';

final functionsProvider = Provider((ref) => Functions(ref.watch(clientProvider)));

Map<String, dynamic> _doc(dynamic d) => {...d.data as Map<String, dynamic>, r'$id': d.$id, r'$createdAt': d.$createdAt, r'$updatedAt': d.$updatedAt};

/// Retries without attributes the collection doesn't have, as the website does.
Future<T> _schemaSafe<T>(Map<String, dynamic> data, Future<T> Function(Map<String, dynamic>) op, {Set<String> required = const {}}) async {
  final d = {...data};
  for (var i = 0; i < 12; i++) {
    try {
      return await op(d);
    } on AppwriteException catch (e) {
      final bad = RegExp(r'''(?:Unknown attribute|Invalid parameter|Invalid document structure: Unknown attribute): ["']?(\w+)["']?''').firstMatch(e.message ?? '')?.group(1);
      if (e.code == 400 && bad != null && d.containsKey(bad) && !required.contains(bad)) {
        d.remove(bad);
        continue;
      }
      rethrow;
    }
  }
  throw AppError("The database is missing fields this screen needs. Run Admin → Setup on the website.");
}

class StaffRepository {
  StaffRepository(this._db, this._storage, this._fn);
  final Databases _db;
  final Storage _storage;
  final Functions _fn;

  String get _dbId => Env.databaseId;

  // ------------------------------------------------------------ Orders

  Future<List<Order>> orders({int limit = 500}) => guard(() async {
    final r = await _db.listDocuments(databaseId: _dbId, collectionId: Env.ordersCollection, queries: [Query.orderDesc(r'$createdAt'), Query.limit(limit)]);
    return r.documents.map((d) => Order.fromDoc(_doc(d))).toList();
  });

  Future<Order> order(String id) => guard(() async => Order.fromDoc(_doc(await _db.getDocument(databaseId: _dbId, collectionId: Env.ordersCollection, documentId: id))));

  /// Updates an order and appends one history entry, like the website's
  /// OrderDetailsModal (history is a list of JSON strings).
  Future<Order> updateOrder(Order o, Map<String, dynamic> data, {required AppUser by, String? log, String type = 'order', num? amount}) => guard(() async {
    final history = [
      ...o.rawHistory,
      if (log != null) OrderEvent(log, DateTime.now(), type, user: by.name.isEmpty ? (by.role == UserRole.admin ? 'Admin' : 'Manager') : by.name, amount: amount).encode(),
    ];
    final payload = {...data, 'history': history, 'processedBy': by.id};
    final d = await _schemaSafe(
      payload,
      (p) => _db.updateDocument(databaseId: _dbId, collectionId: Env.ordersCollection, documentId: o.id, data: p),
      required: data.keys.toSet().difference({'paymentStatus', 'source'}),
    );
    return Order.fromDoc(_doc(d));
  });

  Future<Order> createManualOrder({
    required String name,
    required String email,
    required String whatsapp,
    required String source,
    required String paymentMethod,
    required String status,
    required List<OrderItem> items,
    required num amount,
    String? slipId,
    required AppUser by,
  }) => guard(() async {
    final id = ID.unique();
    final cost = items.fold<num>(0, (a, i) => a + i.cost * i.qty);
    final data = <String, dynamic>{
      'customerName': name.trim(),
      'customerEmail': email.trim(),
      'customerWhatsapp': whatsapp,
      'amount': amount,
      'status': status,
      'paymentStatus': status == 'pending' ? 'pending' : 'paid',
      'paymentMethod': paymentMethod,
      'items': jsonEncode([for (final i in items) i.toJson()]),
      'productId': 'multi',
      'productName': 'Multiple Items',
      'quantity': items.fold<int>(0, (a, i) => a + i.qty),
      'paymentSlipId': ?slipId,
      'orderId': id,
      'orderDate': DateTime.now().toUtc().toIso8601String(),
      'profit': amount - cost,
      'source': source,
      'processedBy': by.id,
      'history': [OrderEvent('Manual order created ($source)', DateTime.now(), 'order', user: by.name).encode()],
    };
    final perms = [
      Permission.read(Role.label('admin')),
      Permission.read(Role.label('manager')),
      Permission.update(Role.label('admin')),
      Permission.update(Role.label('manager')),
      Permission.delete(Role.label('admin')),
    ];
    final d = await _schemaSafe(
      data,
      (p) => _db.createDocument(databaseId: _dbId, collectionId: Env.ordersCollection, documentId: id, data: p, permissions: perms),
      required: {'customerName', 'customerEmail', 'amount', 'items'},
    );
    final o = Order.fromDoc(_doc(d));
    lastManualOrderWarnings = data.keys.where((k) => !d.data.containsKey(k)).toList();
    return o;
  });

  /// Attributes dropped on the last manual order (shown on AD-20).
  List<String> lastManualOrderWarnings = [];

  Future<String> uploadSlipForOrder(String path, String filename) => guard(() async {
    final f = await _storage.createFile(
      bucketId: Env.paymentBucket,
      fileId: ID.unique(),
      file: InputFile.fromPath(path: path, filename: filename),
      permissions: [Permission.read(Role.label('admin')), Permission.read(Role.label('manager'))],
    );
    return f.$id;
  });

  // ------------------------------------------------------------ Products

  Future<List<Product>> products() => guard(() async {
    final r = await _db.listDocuments(databaseId: _dbId, collectionId: Env.productsCollection, queries: [Query.orderDesc(r'$createdAt'), Query.limit(500)]);
    return r.documents.map((d) => Product.fromDoc(_doc(d))).toList();
  });

  Future<Product> saveProduct(String? id, Map<String, dynamic> data) => guard(() async {
    final d = await _schemaSafe(
      data,
      (p) => id == null
          ? _db.createDocument(databaseId: _dbId, collectionId: Env.productsCollection, documentId: ID.unique(), data: p, permissions: [Permission.read(Role.any())])
          : _db.updateDocument(databaseId: _dbId, collectionId: Env.productsCollection, documentId: id, data: p),
      required: {'name', 'price', 'stock', 'category', 'status', 'slug', 'images'},
    );
    return Product.fromDoc(_doc(d));
  });

  Future<void> deleteProduct(String id) => guard(() => _db.deleteDocument(databaseId: _dbId, collectionId: Env.productsCollection, documentId: id));

  Future<Product> setStock(Product p, int stock, {List<Plan>? plans}) => guard(() async {
    final data = <String, dynamic>{'stock': stock};
    if (plans != null && p.hasVariations) data['variations'] = jsonEncode([for (final pl in plans) pl.toJson()]);
    final d = await _db.updateDocument(databaseId: _dbId, collectionId: Env.productsCollection, documentId: p.id, data: data);
    return Product.fromDoc(_doc(d));
  });

  Future<String> uploadProductImage(String path, String filename, {void Function(double)? onProgress}) => guard(() async {
    final f = await _storage.createFile(
      bucketId: Env.productBucket,
      fileId: ID.unique(),
      file: InputFile.fromPath(path: path, filename: filename),
      permissions: [Permission.read(Role.any()), Permission.update(Role.label('admin')), Permission.delete(Role.label('admin'))],
      onProgress: (u) => onProgress?.call((u.progress / 100).clamp(0, 1)),
    );
    return f.$id;
  });

  // ------------------------------------------------------------ People

  Future<List<Customer>> customers() => guard(() async {
    final r = await _db.listDocuments(databaseId: _dbId, collectionId: Env.customersCollection, queries: [Query.orderDesc(r'$createdAt'), Query.limit(1000)]);
    return r.documents.map((d) => Customer.fromDoc(_doc(d))).toList();
  });

  Future<void> updateCustomer(String id, Map<String, dynamic> data) =>
      guard(() => _schemaSafe(data, (p) => _db.updateDocument(databaseId: _dbId, collectionId: Env.customersCollection, documentId: id, data: p)));

  Future<List<Manager>> managers() => guard(() async {
    final r = await _db.listDocuments(databaseId: _dbId, collectionId: Env.managersCollection, queries: [Query.orderDesc(r'$createdAt'), Query.limit(200)]);
    return r.documents.map((d) => Manager.fromDoc(_doc(d))).toList();
  });

  Future<void> updateManager(String id, Map<String, dynamic> data) =>
      guard(() => _schemaSafe(data, (p) => _db.updateDocument(databaseId: _dbId, collectionId: Env.managersCollection, documentId: id, data: p)));

  // ------------------------------------------------------------ Support

  Future<List<Ticket>> tickets() => guard(() async {
    final r = await _db.listDocuments(databaseId: _dbId, collectionId: Env.ticketsCollection, queries: [Query.orderDesc(r'$createdAt'), Query.limit(300)]);
    return r.documents.map((d) => Ticket.fromDoc(_doc(d))).toList();
  });

  Future<Ticket> updateTicket(Ticket t, {List<TicketReply>? replies, TicketStatus? status}) => guard(() async {
    final d = await _db.updateDocument(
      databaseId: _dbId,
      collectionId: Env.ticketsCollection,
      documentId: t.id,
      data: {
        if (replies != null) 'replies': jsonEncode([for (final r in replies) r.toJson()]),
        if (status != null) 'status': status.name,
      },
    );
    return Ticket.fromDoc(_doc(d));
  });

  Future<List<Faq>> faqs() => guard(() async {
    final r = await _db.listDocuments(databaseId: _dbId, collectionId: Env.faqsCollection, queries: [Query.orderDesc(r'$createdAt'), Query.limit(200)]);
    return r.documents.map((d) => Faq.fromDoc(_doc(d))).toList();
  });

  Future<void> saveFaq(String? id, String q, String a) => guard(() async {
    if (id == null || id.isEmpty) {
      await _db.createDocument(
        databaseId: _dbId,
        collectionId: Env.faqsCollection,
        documentId: ID.unique(),
        data: {'question': q.trim(), 'answer': a.trim()},
        permissions: [Permission.read(Role.any())],
      );
    } else {
      await _db.updateDocument(databaseId: _dbId, collectionId: Env.faqsCollection, documentId: id, data: {'question': q.trim(), 'answer': a.trim()});
    }
  });

  Future<void> deleteFaq(String id) => guard(() => _db.deleteDocument(databaseId: _dbId, collectionId: Env.faqsCollection, documentId: id));

  Future<List<Subscriber>> subscribers() => guard(() async {
    final r = await _db.listDocuments(databaseId: _dbId, collectionId: Env.subscribersCollection, queries: [Query.orderDesc(r'$createdAt'), Query.limit(5000)]);
    return r.documents.map((d) => Subscriber.fromDoc(_doc(d))).toList();
  });

  // ------------------------------------------------------------ Server actions

  /// Calls the staff-api function. The server checks the caller is staff.
  Future<Map<String, dynamic>> api(String action, [Map<String, dynamic> payload = const {}]) => guard(() async {
    if (Env.staffApiFunction.isEmpty) throw AppError('This needs the staff-api function. Set STAFF_API_FUNCTION_ID in the build.');
    final e = await _fn.createExecution(functionId: Env.staffApiFunction, body: jsonEncode({'action': action, ...payload}), xasync: false);
    Map<String, dynamic> body = {};
    try {
      body = Map<String, dynamic>.from(jsonDecode(e.responseBody) as Map);
    } catch (_) {}
    if (e.responseStatusCode >= 400 || body['ok'] == false) throw AppError('${body['error'] ?? 'The server could not finish that. Try again.'}');
    return body;
  });
}

final staffRepoProvider = Provider((ref) => StaffRepository(ref.watch(databasesProvider), ref.watch(storageProvider), ref.watch(functionsProvider)));
