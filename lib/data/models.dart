import 'dart:convert';

import '../core/config.dart';
import '../core/format.dart';

/// Roles come from Appwrite user labels, exactly as on the website.
enum UserRole { customer, manager, admin }

class AppUser {
  AppUser({required this.id, required this.name, required this.email, required this.labels, required this.emailVerified, this.prefs = const {}});

  final String id, name, email;
  final List<String> labels;
  final bool emailVerified;
  final Map<String, dynamic> prefs;

  UserRole get role {
    if (labels.contains('admin') || email.toLowerCase() == Env.ownerEmail.toLowerCase()) return UserRole.admin;
    if (labels.contains('manager')) return UserRole.manager;
    return UserRole.customer;
  }

  String get whatsapp => (prefs['whatsapp'] as String?) ?? '';
  bool get mustChangePassword => prefs['mustChangePassword'] == true;
  String? get avatarId => prefs['avatarId'] as String?;
  String get firstName => name.trim().isEmpty ? 'there' : name.trim().split(' ').first;
}

/// A plan of a product. Products without variations get one plan built from
/// price + subscriptionDuration.
class Plan {
  const Plan({required this.id, required this.name, required this.price, this.cost = 0, this.stock, this.raw = const {}});
  final String id, name;
  final num price, cost;

  /// Some variations track their own stock; null means the product's stock.
  final int? stock;
  final Map<String, dynamic> raw;

  /// Rough length in months, used for "Save x%" badges.
  int get months {
    final n = int.tryParse(RegExp(r'\d+').firstMatch(name)?.group(0) ?? '') ?? 1;
    if (RegExp('year', caseSensitive: false).hasMatch(name)) return 12 * n;
    if (RegExp('week', caseSensitive: false).hasMatch(name)) return 0;
    return n;
  }

  Map<String, dynamic> toJson() => {...raw, 'id': id, 'name': name, 'price': price, 'costPrice': cost, 'margin': price == 0 ? 0 : (((price - cost) / price) * 100).round(), 'stock': ?stock};
}

class Product {
  Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.stock,
    required this.images,
    required this.plans,
    required this.createdAt,
    this.description = '',
    this.status = 'active',
    this.ownership = '',
    this.duration = '',
    this.rating,
    this.reviewCount = 0,
    this.costPrice = 0,
    this.hasVariations = false,
    this.subscriptionType = '',
    this.updatedAt,
    this.raw = const {},
  });

  final String id, name, category, description, status, ownership, duration;
  final num price;
  final int stock;
  final List<String> images;
  final List<Plan> plans;
  final DateTime createdAt;
  final double? rating;
  final int reviewCount;

  factory Product.fromDoc(Map<String, dynamic> d) {
    final price = (d['price'] as num?) ?? 0;
    final duration = (d['subscriptionDuration'] as String?) ?? '';
    var plans = <Plan>[];
    final raw = d['variations'];
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final list = jsonDecode(raw);
        if (list is List) {
          plans = [
            for (final (i, v) in list.indexed)
              if (v is Map)
                Plan(
                  id: '${v['id'] ?? i}',
                  name: '${v['name'] ?? 'Plan ${i + 1}'}',
                  price: num.tryParse('${v['price']}') ?? price,
                  cost: num.tryParse('${v['costPrice'] ?? 0}') ?? 0,
                  stock: v['stock'] == null ? null : num.tryParse('${v['stock']}')?.toInt(),
                  raw: Map<String, dynamic>.from(v),
                ),
          ];
        }
      } catch (_) {}
    }
    final hasVariations = plans.isNotEmpty;
    if (plans.isEmpty) plans = [Plan(id: 'base', name: duration.isEmpty ? 'Standard' : duration, price: price, cost: (d['costPrice'] as num?) ?? 0)];
    return Product(
      id: d[r'$id'] as String,
      name: (d['name'] as String?) ?? 'Product',
      category: (d['category'] as String?) ?? '',
      price: price,
      stock: (d['stock'] as num?)?.toInt() ?? 0,
      images: [for (final i in (d['images'] as List? ?? const [])) '$i'],
      plans: plans,
      createdAt: parseDate(d[r'$createdAt']) ?? DateTime.now(),
      description: (d['description'] as String?) ?? '',
      status: (d['status'] as String?) ?? 'active',
      ownership: (d['ownership'] as String?) ?? (d['subscriptionType'] as String?) ?? '',
      duration: duration,
      rating: (d['rating'] as num?)?.toDouble(),
      reviewCount: (d['reviewCount'] as num?)?.toInt() ?? 0,
      costPrice: (d['costPrice'] as num?) ?? 0,
      hasVariations: hasVariations,
      subscriptionType: (d['subscriptionType'] as String?) ?? '',
      updatedAt: parseDate(d[r'$updatedAt']),
      raw: d,
    );
  }

  final num costPrice;
  final bool hasVariations;
  final String subscriptionType;
  final DateTime? updatedAt;
  final Map<String, dynamic> raw;

  bool get visible => status == 'active';
  num get maxPrice => plans.map((p) => p.price).reduce((a, b) => a > b ? a : b);
  num get margin => price == 0 ? 0 : ((price - costPrice) / price * 100);

  num get minPrice => plans.map((p) => p.price).reduce((a, b) => a < b ? a : b);
  bool get hasManyPlans => plans.length > 1;
  bool get isNew => DateTime.now().difference(createdAt).inDays <= 30;
  bool get inStock => stock > 0;

  /// Monogram for the placeholder product art ("ChatGPT Plus" -> "CP").
  String get mono {
    final words = name.split(RegExp(r'[\s\-–]+')).where((w) => w.isNotEmpty && RegExp(r'[A-Za-z0-9]').hasMatch(w[0])).toList();
    if (words.isEmpty) return 'P';
    if (words.length == 1) return words.first.substring(0, words.first.length.clamp(1, 2));
    return (words[0][0] + words[1][0]).toUpperCase();
  }

  /// Which of the four art colour pairs this product uses (stable per id).
  int get art => id.codeUnits.fold<int>(0, (a, b) => a + b) % 4;

  Plan planAt(int i) => plans[i.clamp(0, plans.length - 1)];

  /// "Save 12%" for longer plans compared with the first plan's monthly rate.
  String saveLabel(int i) {
    if (i == 0) return '';
    final base = plans.first;
    if (base.months <= 0) return '';
    final monthly = base.price / base.months;
    final p = plans[i];
    final full = monthly * p.months;
    if (p.months <= 0 || full <= p.price) return '';
    return 'Save ${((1 - p.price / full) * 100).round()}%';
  }
}

class Category {
  Category({required this.id, required this.name, required this.slug, this.description = '', this.active = true});
  final String id, name, slug, description;
  final bool active;

  factory Category.fromDoc(Map<String, dynamic> d) => Category(
    id: d[r'$id'] as String,
    name: (d['name'] as String?) ?? '',
    slug: (d['slug'] as String?) ?? '',
    description: (d['description'] as String?) ?? '',
    active: (d['active'] as bool?) ?? true,
  );
}

class Faq {
  Faq(this.question, this.answer, [this.topic = '', this.id = '']);
  final String question, answer, topic, id;
  factory Faq.fromDoc(Map<String, dynamic> d) =>
      Faq((d['question'] as String?) ?? '', (d['answer'] as String?) ?? '', (d['category'] as String?) ?? (d['topic'] as String?) ?? '', (d[r'$id'] as String?) ?? '');
}

class Review {
  Review({required this.id, required this.userName, required this.rating, required this.comment, required this.createdAt, this.verified = true, this.hasPhoto = false});
  final String id, userName, comment;
  final int rating;
  final DateTime createdAt;
  final bool verified, hasPhoto;

  factory Review.fromDoc(Map<String, dynamic> d) => Review(
    id: d[r'$id'] as String,
    userName: (d['userName'] as String?) ?? 'Customer',
    rating: (d['rating'] as num?)?.toInt() ?? 5,
    comment: (d['comment'] as String?) ?? '',
    createdAt: parseDate(d[r'$createdAt']) ?? DateTime.now(),
    verified: (d['isVerified'] as bool?) ?? true,
    hasPhoto: (d['images'] is List && (d['images'] as List).isNotEmpty) || (d['image'] is String && (d['image'] as String).isNotEmpty),
  );
}

/// Customer-facing order status. The website stores `status`
/// (pending/processing/completed/cancelled/refunded) plus `paymentStatus`
/// (pending/paid); "Payment verified" is pending + paid.
enum OrderStatus { pending, verified, processing, completed, cancelled, refunded }

extension OrderStatusText on OrderStatus {
  String get label => const {
    OrderStatus.pending: 'Awaiting verification',
    OrderStatus.verified: 'Payment verified',
    OrderStatus.processing: 'Processing',
    OrderStatus.completed: 'Completed',
    OrderStatus.cancelled: 'Cancelled',
    OrderStatus.refunded: 'Refunded',
  }[this]!;
}

class OrderItem {
  OrderItem({required this.productId, required this.name, required this.price, required this.qty, this.raw = const {}});
  final String productId, name;
  final num price;
  final int qty;

  /// Every field the website stores on an item (cost, type, duration,
  /// startDate, endDate, isPaused, remainingDaysAtPause…), kept so staff
  /// edits round-trip without losing data.
  final Map<String, dynamic> raw;

  factory OrderItem.fromJson(Map j) => OrderItem(
    productId: '${j['id'] ?? j['productId'] ?? ''}',
    name: '${j['name'] ?? 'Item'}',
    price: num.tryParse('${j['price']}') ?? 0,
    qty: num.tryParse('${j['qty'] ?? j['quantity'] ?? 1}')?.toInt() ?? 1,
    raw: Map<String, dynamic>.from(j),
  );

  num get total => price * qty;
  num get cost => num.tryParse('${raw['cost'] ?? 0}') ?? 0;
  String get type => '${raw['type'] ?? ''}';
  String get duration => '${raw['duration'] ?? ''}';
  DateTime? get startDate => parseDate(raw['startDate']);
  DateTime? get endDate => parseDate(raw['endDate']);
  bool get paused => raw['isPaused'] == true;
  int get pausedDaysLeft => num.tryParse('${raw['remainingDaysAtPause'] ?? 0}')?.toInt() ?? 0;
  int get daysLeft {
    if (paused) return pausedDaysLeft;
    final e = endDate;
    if (e == null) return 0;
    final d = e.difference(DateTime.now()).inHours;
    return d <= 0 ? 0 : (d / 24).ceil();
  }

  /// Website stores "Product - Plan" as the name.
  String get productName => name.contains(' - ') ? name.substring(0, name.lastIndexOf(' - ')) : name;
  String get planName => name.contains(' - ') ? name.substring(name.lastIndexOf(' - ') + 3) : duration;

  OrderItem copyWith(Map<String, dynamic> changes) => OrderItem.fromJson({...toJson(), ...changes});

  Map<String, dynamic> toJson() => {...raw, 'id': productId, 'name': name, 'price': price, 'qty': qty};
}

class OrderEvent {
  OrderEvent(this.message, this.at, this.type, {this.user = '', this.amount});
  final String message, type, user;
  final DateTime at;
  final num? amount;

  String encode() => jsonEncode({'type': type, 'msg': message, 'timestamp': at.toUtc().toIso8601String(), 'user': user, 'amount': ?amount});
}

class Order {
  Order({
    required this.id,
    required this.createdAt,
    required this.rawStatus,
    required this.paymentStatus,
    required this.amount,
    required this.items,
    required this.customerName,
    required this.customerEmail,
    required this.customerWhatsapp,
    this.paymentSlipId,
    this.refundedAmount = 0,
    this.history = const [],
    this.rawHistory = const [],
    this.subscriptionStart,
    this.subscriptionEnd,
    this.paymentMethod = 'manual',
    this.processedBy = '',
    this.source = '',
    this.profit,
    this.data = const {},
  });

  final String id, rawStatus, paymentStatus, customerName, customerEmail, customerWhatsapp;
  final DateTime createdAt;
  final num amount, refundedAmount;
  final List<OrderItem> items;
  final String? paymentSlipId;
  final List<OrderEvent> history;
  final List<String> rawHistory;
  final DateTime? subscriptionStart, subscriptionEnd;
  final String paymentMethod, processedBy, source;
  final num? profit;
  final Map<String, dynamic> data;

  factory Order.fromDoc(Map<String, dynamic> d) {
    final items = <OrderItem>[];
    final raw = d['items'];
    try {
      final list = raw is String ? jsonDecode(raw) : raw;
      if (list is List) {
        for (final i in list) {
          if (i is Map) items.add(OrderItem.fromJson(i));
        }
      }
    } catch (_) {}
    if (items.isEmpty && d['productName'] != null && d['productName'] != 'Multiple Items') {
      items.add(OrderItem(productId: '${d['productId'] ?? ''}', name: '${d['productName']}', price: (d['amount'] as num?) ?? 0, qty: 1));
    }
    final history = <OrderEvent>[];
    final rawHistory = <String>[];
    for (final h in (d['history'] as List? ?? const [])) {
      rawHistory.add('$h');
      try {
        final m = jsonDecode('$h');
        if (m is Map) {
          history.add(
            OrderEvent('${m['msg'] ?? ''}', DateTime.tryParse('${m['timestamp']}') ?? DateTime.now(), '${m['type'] ?? 'order'}', user: '${m['user'] ?? ''}', amount: num.tryParse('${m['amount']}')),
          );
        }
      } catch (_) {
        history.add(OrderEvent('$h', DateTime.now(), 'order'));
      }
    }
    return Order(
      id: d[r'$id'] as String,
      createdAt: parseDate(d[r'$createdAt']) ?? DateTime.now(),
      rawStatus: ((d['status'] as String?) ?? 'pending').toLowerCase(),
      paymentStatus: ((d['paymentStatus'] as String?) ?? 'pending').toLowerCase(),
      amount: (d['amount'] as num?) ?? (d['totalAmount'] as num?) ?? 0,
      items: items,
      customerName: (d['customerName'] as String?) ?? '',
      customerEmail: (d['customerEmail'] as String?) ?? '',
      customerWhatsapp: (d['customerWhatsapp'] as String?) ?? '',
      paymentSlipId: (d['paymentSlipId'] as String?)?.isEmpty ?? true ? null : d['paymentSlipId'] as String,
      refundedAmount: (d['refundedAmount'] as num?) ?? 0,
      history: history,
      rawHistory: rawHistory,
      subscriptionStart: parseDate(d['subscriptionStart']),
      subscriptionEnd: parseDate(d['subscriptionEnd']),
      paymentMethod: (d['paymentMethod'] as String?) ?? 'manual',
      processedBy: (d['processedBy'] as String?) ?? '',
      source: (d['source'] as String?) ?? (d['orderSource'] as String?) ?? '',
      profit: d['profit'] as num?,
      data: d,
    );
  }

  /// Paid once staff verified the slip (website: status "paid" or later).
  bool get isPaid => paymentStatus == 'paid' || const {'paid', 'verified', 'processing', 'completed'}.contains(rawStatus);

  num get cost => items.fold<num>(0, (a, i) => a + i.cost * i.qty);
  num get net => amount - refundedAmount;
  num get computedProfit => profit ?? (net - cost);

  /// WEB / ANDROID / WHATSAPP / FB / MANUAL chip.
  String get sourceLabel {
    final s = source.toLowerCase();
    if (s.isEmpty) return paymentMethod == 'cash' ? 'MANUAL' : 'WEB';
    if (s.startsWith('fb') || s.contains('facebook')) return 'FB';
    return s.toUpperCase();
  }

  OrderStatus get status {
    switch (rawStatus) {
      case 'refunded':
        return OrderStatus.refunded;
      case 'cancelled':
        return refundedAmount > 0 ? OrderStatus.refunded : OrderStatus.cancelled;
      case 'completed':
        return OrderStatus.completed;
      case 'processing':
        return OrderStatus.processing;
      case 'paid':
      case 'verified':
        return OrderStatus.verified;
      default:
        return paymentStatus == 'paid' ? OrderStatus.verified : OrderStatus.pending;
    }
  }

  String get number => orderNo(id);
  int get qty => items.fold(0, (a, i) => a + i.qty);

  /// When a step of the timeline happened, from the staff history log.
  DateTime? when(OrderStatus s) {
    bool match(OrderEvent e) {
      final m = e.message.toLowerCase();
      return switch (s) {
        OrderStatus.verified => m.contains('paid') || m.contains('verified'),
        OrderStatus.processing => m.contains('processing'),
        OrderStatus.completed => m.contains('completed'),
        OrderStatus.refunded => m.contains('refund'),
        OrderStatus.cancelled => m.contains('cancel'),
        OrderStatus.pending => false,
      };
    }

    for (final e in history) {
      if (match(e)) return e.at;
    }
    return null;
  }
}

enum TicketStatus { pending, processing, closed }

class TicketReply {
  TicketReply({required this.text, required this.author, required this.at, required this.fromCustomer, this.role = ''});
  final String text, author, role;
  final DateTime at;
  final bool fromCustomer;

  Map<String, dynamic> toJson() => {'message': text, 'sender': fromCustomer ? 'customer' : 'admin', 'name': author, 'timestamp': at.toUtc().toIso8601String()};
}

class Ticket {
  Ticket({
    required this.id,
    required this.subject,
    required this.message,
    required this.status,
    required this.createdAt,
    required this.replies,
    this.priority = 'Medium',
    this.customerName = '',
    this.customerEmail = '',
    this.updatedAt,
  });
  final String id, subject, message, priority, customerName, customerEmail;
  final DateTime? updatedAt;

  /// Staff see an unread dot when the customer wrote last.
  bool get awaitingStaff => status != TicketStatus.closed && (replies.isEmpty || replies.last.fromCustomer);
  final TicketStatus status;
  final DateTime createdAt;
  final List<TicketReply> replies;

  factory Ticket.fromDoc(Map<String, dynamic> d) {
    final replies = <TicketReply>[];
    try {
      final list = jsonDecode((d['replies'] as String?) ?? '[]');
      if (list is List) {
        for (final r in list) {
          if (r is! Map) continue;
          final sender = '${r['sender'] ?? r['role'] ?? ''}'.toLowerCase();
          final fromCustomer = sender == 'customer' || sender == 'user';
          replies.add(
            TicketReply(
              text: '${r['message'] ?? r['text'] ?? ''}',
              author: '${r['name'] ?? (fromCustomer ? 'You' : 'Premify support')}',
              role: fromCustomer ? '' : (sender == 'manager' ? 'Manager' : 'Support'),
              at: DateTime.tryParse('${r['timestamp'] ?? r['date'] ?? ''}') ?? DateTime.now(),
              fromCustomer: fromCustomer,
            ),
          );
        }
      }
    } catch (_) {}
    final s = (d['status'] as String?) ?? 'pending';
    return Ticket(
      id: d[r'$id'] as String,
      subject: (d['subject'] as String?) ?? '',
      message: (d['message'] as String?) ?? '',
      status: TicketStatus.values.firstWhere((e) => e.name == s, orElse: () => TicketStatus.pending),
      createdAt: parseDate(d[r'$createdAt']) ?? DateTime.now(),
      replies: replies,
      priority: (d['priority'] as String?) ?? 'Medium',
      customerName: (d['customerName'] as String?) ?? '',
      customerEmail: (d['customerEmail'] as String?) ?? '',
      updatedAt: parseDate(d[r'$updatedAt']),
    );
  }

  Ticket withReplies(List<TicketReply> r, {TicketStatus? status}) => Ticket(
    id: id,
    subject: subject,
    message: message,
    status: status ?? this.status,
    createdAt: createdAt,
    replies: r,
    priority: priority,
    customerName: customerName,
    customerEmail: customerEmail,
    updatedAt: DateTime.now(),
  );

  String get shortId => 'T-${id.substring(0, id.length.clamp(0, 4)).toUpperCase()}';
}

class ChatMessage {
  ChatMessage({required this.id, required this.senderId, required this.receiverId, required this.content, required this.sentAt, this.isRead = false, this.state = SendState.sent});
  final String id, senderId, receiverId, content;
  final DateTime sentAt;
  final bool isRead;
  final SendState state;

  factory ChatMessage.fromDoc(Map<String, dynamic> d) => ChatMessage(
    id: d[r'$id'] as String,
    senderId: '${d['senderId']}',
    receiverId: '${d['receiverId']}',
    content: (d['content'] as String?) ?? '',
    sentAt: parseDate(d['sentTimestamp']) ?? parseDate(d[r'$createdAt']) ?? DateTime.now(),
    isRead: (d['isRead'] as bool?) ?? false,
  );

  ChatMessage copyWith({SendState? state, String? id}) =>
      ChatMessage(id: id ?? this.id, senderId: senderId, receiverId: receiverId, content: content, sentAt: sentAt, isRead: isRead, state: state ?? this.state);
}

enum SendState { sending, sent, failed }

/// An active or past subscription, from completed orders with start/end dates.
class Subscription {
  Subscription({required this.orderId, required this.item, required this.start, required this.end});
  final String orderId;
  final OrderItem item;
  final DateTime start, end;

  int get totalDays => end.difference(start).inDays.clamp(1, 100000);
  int get daysLeft => end.difference(DateTime.now()).inDays.clamp(0, 100000);
  bool get expired => daysLeft == 0;
  bool get endingSoon => !expired && daysLeft < 7;
}

enum CustomerStatus { active, blocked, lead }

class Customer {
  Customer({
    required this.id,
    required this.name,
    required this.email,
    this.whatsapp = '',
    this.phone = '',
    this.totalOrders = 0,
    this.totalSpent = 0,
    this.lastOrder,
    this.status = CustomerStatus.active,
    this.userId = '',
    required this.createdAt,
  });
  final String id, name, email, whatsapp, phone, userId;
  final int totalOrders;
  final num totalSpent;
  final DateTime? lastOrder;
  final DateTime createdAt;
  final CustomerStatus status;

  factory Customer.fromDoc(Map<String, dynamic> d) => Customer(
    id: d[r'$id'] as String,
    name: (d['name'] as String?) ?? '',
    email: (d['email'] as String?) ?? '',
    whatsapp: (d['whatsapp'] as String?) ?? '',
    phone: (d['phone'] as String?) ?? '',
    totalOrders: (d['totalOrders'] as num?)?.toInt() ?? 0,
    totalSpent: (d['totalSpent'] as num?) ?? 0,
    lastOrder: parseDate(d['lastOrderDate']),
    status: CustomerStatus.values.firstWhere((s) => s.name == d['status'], orElse: () => CustomerStatus.active),
    userId: (d['userId'] as String?) ?? '',
    createdAt: parseDate(d[r'$createdAt']) ?? DateTime.now(),
  );
}

class Manager {
  Manager({required this.id, required this.name, required this.email, this.whatsapp = '', this.nic = '', this.photo, this.active = true, this.verified = false, required this.createdAt});
  final String id, name, email, whatsapp, nic;
  final String? photo;
  final bool active, verified;
  final DateTime createdAt;

  /// The website uses the Auth user ID as the document ID.
  String get userId => id;

  factory Manager.fromDoc(Map<String, dynamic> d) => Manager(
    id: d[r'$id'] as String,
    name: (d['name'] as String?) ?? '',
    email: (d['email'] as String?) ?? '',
    whatsapp: (d['whatsapp_number'] as String?) ?? '',
    nic: (d['nic'] as String?) ?? '',
    photo: d['profile_pic'] as String?,
    active: (d['status'] as bool?) ?? true,
    verified: (d['isVerified'] as bool?) ?? ((d['verification_token'] as String?)?.isEmpty ?? true),
    createdAt: parseDate(d[r'$createdAt']) ?? DateTime.now(),
  );
}

class Subscriber {
  Subscriber({required this.id, required this.email, required this.active, required this.source, required this.createdAt});
  final String id, email, source;
  final bool active;
  final DateTime createdAt;
  factory Subscriber.fromDoc(Map<String, dynamic> d) => Subscriber(
    id: d[r'$id'] as String,
    email: (d['email'] as String?) ?? '',
    active: (d['active'] as bool?) ?? true,
    source: (d['source'] as String?) ?? 'website',
    createdAt: parseDate(d[r'$createdAt']) ?? DateTime.now(),
  );
}

/// A user returned by the staff-api function (Users API is server-only).
class StaffUserRow {
  StaffUserRow({required this.id, required this.name, required this.email, required this.labels, required this.verified, required this.active, required this.joined, this.lastActive});
  final String id, name, email;
  final List<String> labels;
  final bool verified, active;
  final DateTime joined;
  final DateTime? lastActive;
  String get role => labels.contains('admin')
      ? 'Admin'
      : labels.contains('manager')
      ? 'Manager'
      : 'Customer';
  factory StaffUserRow.fromJson(Map j) => StaffUserRow(
    id: '${j[r'$id'] ?? j['id']}',
    name: '${j['name'] ?? ''}',
    email: '${j['email'] ?? ''}',
    labels: [for (final l in (j['labels'] as List? ?? const [])) '$l'],
    verified: j['emailVerification'] == true,
    active: j['status'] != false,
    joined: parseDate(j['registration'] ?? j[r'$createdAt']) ?? DateTime.now(),
    lastActive: parseDate(j['accessedAt']),
  );
}
