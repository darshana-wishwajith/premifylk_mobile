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
  String? get avatarId => prefs['avatarId'] as String?;
  String get firstName => name.trim().isEmpty ? 'there' : name.trim().split(' ').first;
}

/// A plan of a product. Products without variations get one plan built from
/// price + subscriptionDuration.
class Plan {
  const Plan({required this.id, required this.name, required this.price});
  final String id, name;
  final num price;

  /// Rough length in months, used for "Save x%" badges.
  int get months {
    final n = int.tryParse(RegExp(r'\d+').firstMatch(name)?.group(0) ?? '') ?? 1;
    if (RegExp('year', caseSensitive: false).hasMatch(name)) return 12 * n;
    if (RegExp('week', caseSensitive: false).hasMatch(name)) return 0;
    return n;
  }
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
              if (v is Map) Plan(id: '${v['id'] ?? i}', name: '${v['name'] ?? 'Plan ${i + 1}'}', price: (v['price'] as num?) ?? price),
          ];
        }
      } catch (_) {}
    }
    if (plans.isEmpty) plans = [Plan(id: 'base', name: duration.isEmpty ? 'Standard' : duration, price: price)];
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
    );
  }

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
  Faq(this.question, this.answer, [this.topic = '']);
  final String question, answer, topic;
  factory Faq.fromDoc(Map<String, dynamic> d) => Faq((d['question'] as String?) ?? '', (d['answer'] as String?) ?? '', (d['category'] as String?) ?? (d['topic'] as String?) ?? '');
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
  OrderItem({required this.productId, required this.name, required this.price, required this.qty});
  final String productId, name;
  final num price;
  final int qty;

  num get total => price * qty;

  /// Website stores "Product - Plan" as the name.
  String get productName => name.contains(' - ') ? name.substring(0, name.lastIndexOf(' - ')) : name;
  String get planName => name.contains(' - ') ? name.substring(name.lastIndexOf(' - ') + 3) : '';

  Map<String, dynamic> toJson() => {'id': productId, 'name': name, 'price': price, 'qty': qty};
}

class OrderEvent {
  OrderEvent(this.message, this.at, this.type);
  final String message, type;
  final DateTime at;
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
    this.subscriptionStart,
    this.subscriptionEnd,
  });

  final String id, rawStatus, paymentStatus, customerName, customerEmail, customerWhatsapp;
  final DateTime createdAt;
  final num amount, refundedAmount;
  final List<OrderItem> items;
  final String? paymentSlipId;
  final List<OrderEvent> history;
  final DateTime? subscriptionStart, subscriptionEnd;

  factory Order.fromDoc(Map<String, dynamic> d) {
    final items = <OrderItem>[];
    final raw = d['items'];
    try {
      final list = raw is String ? jsonDecode(raw) : raw;
      if (list is List) {
        for (final i in list) {
          if (i is Map) {
            items.add(OrderItem(productId: '${i['id'] ?? ''}', name: '${i['name'] ?? 'Item'}', price: (i['price'] as num?) ?? 0, qty: (i['qty'] as num?)?.toInt() ?? int.tryParse('${i['qty']}') ?? 1));
          }
        }
      }
    } catch (_) {}
    if (items.isEmpty && d['productName'] != null) {
      items.add(OrderItem(productId: '${d['productId'] ?? ''}', name: '${d['productName']}', price: (d['amount'] as num?) ?? 0, qty: 1));
    }
    final history = <OrderEvent>[];
    for (final h in (d['history'] as List? ?? const [])) {
      try {
        final m = jsonDecode('$h');
        if (m is Map) history.add(OrderEvent('${m['msg'] ?? ''}', DateTime.tryParse('${m['timestamp']}') ?? DateTime.now(), '${m['type'] ?? 'order'}'));
      } catch (_) {}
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
      subscriptionStart: parseDate(d['subscriptionStart']),
      subscriptionEnd: parseDate(d['subscriptionEnd']),
    );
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
  Ticket({required this.id, required this.subject, required this.message, required this.status, required this.createdAt, required this.replies, this.priority = 'Medium'});
  final String id, subject, message, priority;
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
    );
  }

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
