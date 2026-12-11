// ignore_for_file: deprecated_member_use
// The collection-based Databases API is used on purpose: it is what the
// website (node-appwrite Databases) uses and works on servers before 1.8.
import 'dart:async';
import 'dart:convert';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/enums.dart' as aw;
import 'package:appwrite/models.dart' as m;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import 'models.dart';

final clientProvider = Provider<Client>((ref) => Client().setEndpoint(Env.endpoint).setProject(Env.project));
final accountProvider = Provider((ref) => Account(ref.watch(clientProvider)));
final databasesProvider = Provider((ref) => Databases(ref.watch(clientProvider)));
final storageProvider = Provider((ref) => Storage(ref.watch(clientProvider)));
final realtimeProvider = Provider((ref) => Realtime(ref.watch(clientProvider)));

/// A failure the UI can show as-is: it says what happened.
class AppError implements Exception {
  AppError(this.message, {this.code});
  final String message;
  final String? code;
  @override
  String toString() => message;

  static AppError from(Object e) {
    if (e is AppError) return e;
    if (e is AppwriteException) {
      final type = e.type ?? '';
      final msg = switch (type) {
        'user_invalid_credentials' => 'That email and password don\'t match. Try again or reset your password.',
        'user_already_exists' || 'user_email_already_exists' => 'This email already has an account.',
        'user_blocked' => 'Your account is inactive – contact the store owner or support.',
        'user_more_factors_required' => 'Enter the code we emailed you to finish signing in.',
        'user_invalid_token' || 'user_challenge_required' => 'That code is wrong or has expired.',
        'general_rate_limit_exceeded' => 'Too many attempts. Wait a minute and try again.',
        'storage_file_type_unsupported' => 'That file type isn\'t supported. Use a photo, image or PDF.',
        'storage_invalid_file_size' => 'That file is larger than 10 MB. Try a smaller photo or a PDF.',
        'user_unauthorized' || 'general_unauthorized_scope' => 'You don\'t have access to this yet.',
        _ => (e.code == null || e.code == 0) ? 'You\'re offline. Check your connection and try again.' : (e.message ?? 'Something went wrong. Please try again.'),
      };
      return AppError(msg, code: type);
    }
    return AppError('Something went wrong. Please try again.');
  }
}

Future<T> guard<T>(Future<T> Function() f) async {
  try {
    return await f();
  } catch (e) {
    throw AppError.from(e);
  }
}

String fileViewUrl(String bucket, String fileId) => '${Env.endpoint}/storage/buckets/$bucket/files/$fileId/view?project=${Env.project}';
String filePreviewUrl(String bucket, String fileId, {int width = 600}) => '${Env.endpoint}/storage/buckets/$bucket/files/$fileId/preview?project=${Env.project}&width=$width';

/// Product images may be full URLs, public paths or file IDs (see the
/// website's lib/utils.ts getImageUrl).
String? productImageUrl(String raw) {
  if (raw.isEmpty) return null;
  if (raw.startsWith('http')) return raw;
  if (raw.startsWith('/')) return 'https://premifylk.com$raw';
  if (Env.productBucket.isEmpty) return null;
  return filePreviewUrl(Env.productBucket, raw);
}

AppUser _user(m.User u) => AppUser(id: u.$id, name: u.name, email: u.email, labels: u.labels, emailVerified: u.emailVerification, prefs: u.prefs.data);

// ---------------------------------------------------------------- Auth

/// Outcome of the password step.
enum SignInStep { needsCode, done, unverified }

class AuthRepository {
  AuthRepository(this._account);
  final Account _account;
  String? _challengeId;

  /// Kept in memory only, for the first-sign-in password change (MG-06).
  String? lastPassword;

  Future<AppUser?> current() async {
    try {
      return _user(await _account.get());
    } on AppwriteException catch (e) {
      if (e.type == 'user_more_factors_required') return null;
      if (e.code == 401) return null;
      rethrow;
    }
  }

  /// Email + password, then an emailed 6-digit code (Appwrite MFA email
  /// challenge) — the same two-step sign-in as the website.
  Future<SignInStep> signIn(String email, String password) => guard(() async {
    try {
      await _account.deleteSession(sessionId: 'current');
    } catch (_) {}
    await _account.createEmailPasswordSession(email: email.trim(), password: password);
    lastPassword = password;
    m.User? u;
    try {
      u = await _account.get();
    } on AppwriteException catch (e) {
      if (e.type != 'user_more_factors_required') rethrow;
    }
    if (u != null && !u.emailVerification) {
      return SignInStep.unverified;
    }
    await sendCode();
    return SignInStep.needsCode;
  });

  Future<void> sendCode() => guard(() async {
    final c = await _account.createMFAChallenge(factor: aw.AuthenticationFactor.email);
    _challengeId = c.$id;
  });

  Future<AppUser> verifyCode(String code) => guard(() async {
    final id = _challengeId;
    if (id == null) throw AppError('Your code expired. Request a new one.');
    await _account.updateMFAChallenge(challengeId: id, otp: code);
    _challengeId = null;
    return _user(await _account.get());
  });

  Future<void> signUp({required String name, required String email, required String password}) => guard(() async {
    await _account.create(userId: ID.unique(), email: email.trim(), password: password, name: name.trim());
    await _account.createEmailPasswordSession(email: email.trim(), password: password);
    try {
      await _account.createVerification(url: Env.verifyUrl);
    } finally {
      await _account.deleteSession(sessionId: 'current');
    }
  });

  /// Sends a fresh verification link. Needs a session, so it signs in briefly.
  Future<void> resendVerification(String email, String password) => guard(() async {
    try {
      await _account.get();
    } catch (_) {
      await _account.createEmailPasswordSession(email: email.trim(), password: password);
    }
    await _account.createVerification(url: Env.verifyUrl);
    await _account.deleteSession(sessionId: 'current');
  });

  Future<void> confirmVerification(String userId, String secret) => guard(() => _account.updateVerification(userId: userId, secret: secret));

  /// Password reset with a 6-digit code (Appwrite recovery OTP).
  Future<String> startRecovery(String email) => guard(() async => (await _account.createRecoveryOTP(email: email.trim())).$id);

  Future<void> finishRecovery({required String tokenId, required String code, required String password}) => guard(() => _account.updateRecoveryOTP(tokenId: tokenId, secret: code, password: password));

  Future<AppUser> updateProfile({required String name, required String whatsapp, required Map<String, dynamic> prefs}) => guard(() async {
    await _account.updateName(name: name.trim());
    return _user(await _account.updatePrefs(prefs: {...prefs, 'whatsapp': whatsapp}));
  });

  Future<AppUser> setAvatar(String fileId, Map<String, dynamic> prefs) => guard(() async => _user(await _account.updatePrefs(prefs: {...prefs, 'avatarId': fileId})));

  Future<void> changePassword(String current, String next) => guard(() => _account.updatePassword(password: next, oldPassword: current));

  Future<void> signOut() async {
    try {
      await _account.deleteSession(sessionId: 'current');
    } catch (_) {}
  }

  Future<void> googleSignIn() => guard(() => _account.createOAuth2Session(provider: aw.OAuthProvider.google));
}

final authRepoProvider = Provider((ref) => AuthRepository(ref.watch(accountProvider)));

// ---------------------------------------------------------------- Catalog

class CatalogRepository {
  CatalogRepository(this._db);
  final Databases _db;

  Future<List<Product>> products() => guard(() async {
    final r = await _db.listDocuments(databaseId: Env.databaseId, collectionId: Env.productsCollection, queries: [Query.equal('status', 'active'), Query.orderDesc(r'$createdAt'), Query.limit(200)]);
    return r.documents.map((d) => Product.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt})).toList();
  });

  Future<Product> product(String id) => guard(() async {
    final d = await _db.getDocument(databaseId: Env.databaseId, collectionId: Env.productsCollection, documentId: id);
    return Product.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt});
  });

  Future<List<Category>> categories() => guard(() async {
    final r = await _db.listDocuments(databaseId: Env.databaseId, collectionId: Env.categoriesCollection, queries: [Query.orderAsc('name'), Query.limit(100)]);
    return r.documents.map((d) => Category.fromDoc({...d.data, r'$id': d.$id})).where((c) => c.active).toList();
  });

  Future<List<Faq>> faqs() => guard(() async {
    final r = await _db.listDocuments(databaseId: Env.databaseId, collectionId: Env.faqsCollection, queries: [Query.orderDesc(r'$createdAt'), Query.limit(100)]);
    return r.documents.map((d) => Faq.fromDoc(d.data)).toList();
  });

  Future<List<Review>> reviews(String productId) => guard(() async {
    final r = await _db.listDocuments(
      databaseId: Env.databaseId,
      collectionId: Env.reviewsCollection,
      queries: [Query.equal('productId', productId), Query.orderDesc(r'$createdAt'), Query.limit(100)],
    );
    return r.documents.map((d) => Review.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt})).toList();
  });
}

final catalogRepoProvider = Provider((ref) => CatalogRepository(ref.watch(databasesProvider)));

// ---------------------------------------------------------------- Orders

class OrderRepository {
  OrderRepository(this._db, this._storage);
  final Databases _db;
  final Storage _storage;

  Future<List<Order>> myOrders(String email) => guard(() async {
    final r = await _db.listDocuments(databaseId: Env.databaseId, collectionId: Env.ordersCollection, queries: [Query.equal('customerEmail', email), Query.orderDesc(r'$createdAt'), Query.limit(100)]);
    return r.documents.map((d) => Order.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt})).toList();
  });

  Future<Order> order(String id) => guard(() async {
    final d = await _db.getDocument(databaseId: Env.databaseId, collectionId: Env.ordersCollection, documentId: id);
    return Order.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt});
  });

  /// Staff (admin and manager labels) can read and update; the customer can
  /// read their own documents.
  List<String> _perms(String userId) => [
    Permission.read(Role.user(userId)),
    Permission.read(Role.label('admin')),
    Permission.read(Role.label('manager')),
    Permission.update(Role.label('admin')),
    Permission.update(Role.label('manager')),
    Permission.delete(Role.label('admin')),
  ];

  /// Uploads the slip to the private payment bucket, reporting 0–1 progress.
  Future<String> uploadSlip({required String userId, required String path, required String filename, required void Function(double) onProgress}) => guard(() async {
    final f = await _storage.createFile(
      bucketId: Env.paymentBucket,
      fileId: ID.unique(),
      file: InputFile.fromPath(path: path, filename: filename),
      permissions: [Permission.read(Role.user(userId)), Permission.read(Role.label('admin')), Permission.read(Role.label('manager'))],
      onProgress: (p) => onProgress((p.progress / 100).clamp(0, 1)),
    );
    return f.$id;
  });

  Future<void> deleteSlip(String fileId) async {
    try {
      await _storage.deleteFile(bucketId: Env.paymentBucket, fileId: fileId);
    } catch (_) {}
  }

  /// Creates the order in the same shape as the website's createOrder. Like
  /// the website, attributes the collection doesn't have are dropped and
  /// retried, so older schemas still accept the order.
  Future<Order> placeOrder({required AppUser user, required String name, required String whatsapp, required List<OrderItem> items, required String slipId}) => guard(() async {
    final id = ID.unique();
    final amount = items.fold<num>(0, (a, i) => a + i.total);
    final data = <String, dynamic>{
      'customerName': name.trim(),
      'customerEmail': user.email,
      'customerWhatsapp': whatsapp,
      'amount': amount,
      'status': 'pending',
      'paymentStatus': 'pending',
      'paymentMethod': 'manual',
      'items': jsonEncode([for (final i in items) i.toJson()]),
      'productId': 'multi',
      'productName': 'Multiple Items',
      'quantity': items.fold<int>(0, (a, i) => a + i.qty),
      'paymentSlipId': slipId,
      'orderId': id,
      'orderDate': DateTime.now().toUtc().toIso8601String(),
      'source': 'android',
    };
    for (var attempt = 0; attempt < 10; attempt++) {
      try {
        final d = await _db.createDocument(databaseId: Env.databaseId, collectionId: Env.ordersCollection, documentId: id, data: data, permissions: _perms(user.id));
        return Order.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt});
      } on AppwriteException catch (e) {
        final bad = RegExp(r'''(?:Unknown attribute|Invalid parameter): ["']?(\w+)["']?''').firstMatch(e.message ?? '')?.group(1);
        if (e.code == 400 && bad != null && data.containsKey(bad) && !const {'customerName', 'customerEmail', 'amount', 'items'}.contains(bad)) {
          data.remove(bad);
          continue;
        }
        rethrow;
      }
    }
    throw AppError('We couldn\'t save your order. Please try again.');
  });

  Future<m.File> slipInfo(String fileId) => guard(() => _storage.getFile(bucketId: Env.paymentBucket, fileId: fileId));
  Future<List<int>> slipBytes(String fileId) => guard(() => _storage.getFileView(bucketId: Env.paymentBucket, fileId: fileId));

  Future<String> uploadAvatar(String userId, String path, String filename) => guard(() async {
    final f = await _storage.createFile(
      bucketId: Env.productBucket,
      fileId: ID.unique(),
      file: InputFile.fromPath(path: path, filename: filename),
      permissions: [Permission.read(Role.any()), Permission.update(Role.user(userId)), Permission.delete(Role.user(userId))],
    );
    return f.$id;
  });
}

final orderRepoProvider = Provider((ref) => OrderRepository(ref.watch(databasesProvider), ref.watch(storageProvider)));

// ---------------------------------------------------------------- Support

class SupportRepository {
  SupportRepository(this._db);
  final Databases _db;

  /// Guests (contact form) get staff-only permissions.
  List<String> _perms(String userId) => [
    if (userId != 'guest') Permission.read(Role.user(userId)),
    if (userId != 'guest') Permission.update(Role.user(userId)),
    Permission.read(Role.label('admin')),
    Permission.read(Role.label('manager')),
    Permission.update(Role.label('admin')),
    Permission.update(Role.label('manager')),
  ];

  Future<List<Ticket>> myTickets(String email) => guard(() async {
    final r = await _db.listDocuments(databaseId: Env.databaseId, collectionId: Env.ticketsCollection, queries: [Query.equal('customerEmail', email), Query.orderDesc(r'$createdAt'), Query.limit(50)]);
    return r.documents.map((d) => Ticket.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt})).toList();
  });

  Future<Ticket> ticket(String id) => guard(() async {
    final d = await _db.getDocument(databaseId: Env.databaseId, collectionId: Env.ticketsCollection, documentId: id);
    return Ticket.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt});
  });

  Future<Ticket> create({required AppUser user, required String subject, required String message, required String priority}) => guard(() async {
    final data = <String, dynamic>{
      'subject': subject.trim(),
      'customerName': user.name,
      'customerEmail': user.email,
      'message': message.trim(),
      'status': 'pending',
      'replies': '[]',
      'priority': priority,
    };
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final d = await _db.createDocument(databaseId: Env.databaseId, collectionId: Env.ticketsCollection, documentId: ID.unique(), data: data, permissions: _perms(user.id));
        return Ticket.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt});
      } on AppwriteException catch (e) {
        if (e.code == 400 && (e.message ?? '').contains('priority') && data.containsKey('priority')) {
          data.remove('priority');
          continue;
        }
        rethrow;
      }
    }
    throw AppError('We couldn\'t send your ticket. Please try again.');
  });

  Future<Ticket> reply(Ticket t, TicketReply r) => guard(() async {
    final replies = jsonEncode([...t.replies.map((x) => x.toJson()), r.toJson()]);
    final d = await _db.updateDocument(databaseId: Env.databaseId, collectionId: Env.ticketsCollection, documentId: t.id, data: {'replies': replies});
    return Ticket.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt});
  });

  Future<void> close(String id) => guard(() => _db.updateDocument(databaseId: Env.databaseId, collectionId: Env.ticketsCollection, documentId: id, data: {'status': 'closed'}));

  Future<void> requestProduct({required AppUser? user, required String name, required String plan, required String notes, required String whatsapp}) => guard(() async {
    await _db.createDocument(
      databaseId: Env.databaseId,
      collectionId: Env.productRequestsCollection,
      documentId: ID.unique(),
      data: {'productName': name.trim(), 'plan': plan.trim(), 'notes': notes.trim(), 'whatsapp': whatsapp, 'email': user?.email ?? '', 'name': user?.name ?? '', 'status': 'new'},
    );
  });

  Future<void> subscribe(String email) => guard(() async {
    await _db.createDocument(
      databaseId: Env.databaseId,
      collectionId: Env.subscribersCollection,
      documentId: ID.unique(),
      data: {'email': email.trim(), 'active': true, 'ip_address': 'android-app', 'source': 'android'},
    );
  });
}

final supportRepoProvider = Provider((ref) => SupportRepository(ref.watch(databasesProvider)));

// ---------------------------------------------------------------- Chat

/// Same `chat_messages` collection the website's /customer/chat uses.
class ChatRepository {
  ChatRepository(this._db, this._rt);
  final Databases _db;
  final Realtime _rt;

  Future<List<ChatMessage>> involving(String me) => guard(() async {
    final r = await _db.listDocuments(
      databaseId: Env.databaseId,
      collectionId: Env.chatCollection,
      queries: [
        Query.or([Query.equal('senderId', me), Query.equal('receiverId', me)]),
        Query.orderDesc('sentTimestamp'),
        Query.limit(500),
      ],
    );
    return r.documents.map((d) => ChatMessage.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt})).toList().reversed.toList();
  });

  Future<ChatMessage> send({required String me, required String to, required String text}) => guard(() async {
    final d = await _db.createDocument(
      databaseId: Env.databaseId,
      collectionId: Env.chatCollection,
      documentId: ID.unique(),
      data: {'senderId': me, 'receiverId': to, 'content': text, 'isRead': false, 'sentTimestamp': DateTime.now().toUtc().toIso8601String()},
      permissions: [Permission.read(Role.user(me)), Permission.read(Role.user(to)), Permission.update(Role.user(to))],
    );
    return ChatMessage.fromDoc({...d.data, r'$id': d.$id, r'$createdAt': d.$createdAt});
  });

  Future<void> markRead(Iterable<String> ids) async {
    for (final id in ids) {
      try {
        await _db.updateDocument(databaseId: Env.databaseId, collectionId: Env.chatCollection, documentId: id, data: {'isRead': true});
      } catch (_) {}
    }
  }

  /// New messages for this user, live.
  Stream<ChatMessage> live(String me) {
    final sub = _rt.subscribe(['databases.${Env.databaseId}.collections.${Env.chatCollection}.documents']);
    final out = StreamController<ChatMessage>(onCancel: () => sub.close());
    sub.stream.listen((e) {
      if (!e.events.any((x) => x.endsWith('.create'))) return;
      final msg = ChatMessage.fromDoc(e.payload);
      if (msg.senderId == me || msg.receiverId == me) out.add(msg);
    });
    return out.stream;
  }
}

final chatRepoProvider = Provider((ref) => ChatRepository(ref.watch(databasesProvider), ref.watch(realtimeProvider)));
