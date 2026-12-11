import 'dart:convert';

import 'package:premify_lk/data/models.dart';
import 'package:premify_lk/state/app_state.dart';
import 'package:premify_lk/features/staff/staff_state.dart';
import 'package:premify_lk/state/data_providers.dart';

/// Documents shaped exactly like the website writes them to Appwrite.
Map<String, dynamic> _p(String id, String name, String cat, int stock, List<(String, int)> plans, {int reviews = 0, double? rating, String own = 'Private account', int ageDays = 60}) => {
  r'$id': id,
  r'$createdAt': DateTime.now().subtract(Duration(days: ageDays)).toUtc().toIso8601String(),
  'name': name,
  'category': cat,
  'price': plans.first.$2,
  'stock': stock,
  'images': <String>[],
  'status': 'active',
  'ownership': own,
  'reviewCount': reviews,
  'rating': rating,
  'variations': jsonEncode([
    for (final (i, (n, pr)) in plans.indexed) {'id': 'v$i', 'name': n, 'price': pr, 'costPrice': 0, 'margin': 0},
  ]),
};

final fakeProducts = [
  _p('gpt', 'ChatGPT Plus', 'AI Tools', 8, [('1 Month', 6900), ('3 Months', 19500), ('1 Year', 72000)], reviews: 128, rating: 4.9, ageDays: 5),
  _p('nfx', 'Netflix Premium', 'Streaming', 12, [('1 Month', 2450), ('3 Months', 6900)], reviews: 342, rating: 4.8, own: 'Shared · 1 profile'),
  _p('cnv', 'Canva Pro', 'Design', 25, [('1 Year', 3500)], reviews: 210, rating: 4.9, ageDays: 10),
  _p('o365', 'Microsoft Office 365 Family – 12 Months', 'Software', 3, [('12 Months', 12500)], reviews: 86, rating: 4.7, own: 'Private · 6 users'),
  _p('adb', 'Adobe Creative Cloud All Apps', 'Design', 0, [('1 Month', 8900), ('1 Year', 98000)], reviews: 54, rating: 4.6, ageDays: 3),
  _p('spt', 'Spotify Premium', 'Music', 40, [('1 Month', 1150), ('6 Months', 6500)], reviews: 190, rating: 4.8),
  _p('cap', 'CapCut Pro', 'Editing', 15, [('1 Month', 1800), ('1 Year', 13900)], reviews: 73, rating: 4.7, ageDays: 12),
  _p('nord', 'NordVPN', 'VPN', 6, [('1 Year', 9900)], reviews: 41, rating: 4.6, own: 'Private · 6 devices'),
].map(Product.fromDoc).toList();

final fakeCategories = [
  for (final n in ['AI Tools', 'Design', 'Editing', 'Education', 'Music', 'Software', 'Streaming', 'VPN']) Category(id: n, name: n, slug: n.toLowerCase()),
];

final fakeCartJson = jsonEncode([
  {'p': 'gpt', 'v': 0, 'q': 1},
  {'p': 'cnv', 'v': 0, 'q': 1},
  {'p': 'spt', 'v': 0, 'q': 2},
]);

final _now = DateTime.now().toUtc();
String _ago(Duration d) => _now.subtract(d).toIso8601String();
String _log(String msg, Duration ago) => jsonEncode({'type': 'order', 'msg': msg, 'timestamp': _ago(ago), 'user': 'Admin'});

final fakeOrders = [
  {
    r'$id': '69a2c025xyz',
    r'$createdAt': _ago(const Duration(hours: 3)),
    'status': 'pending',
    'paymentStatus': 'paid',
    'amount': 6900,
    'items': jsonEncode([
      {'id': 'gpt', 'name': 'ChatGPT Plus - 1 Month', 'price': 6900, 'qty': 1},
    ]),
    'customerName': 'Kasun Perera',
    'customerEmail': 'kasun.perera@gmail.com',
    'customerWhatsapp': '+94771234567',
    'paymentSlipId': 'slip1',
    'history': [_log('Payment marked as paid', const Duration(hours: 2))],
  },
  {
    r'$id': '3b7e9f14xyz',
    r'$createdAt': _ago(const Duration(days: 9)),
    'status': 'completed',
    'paymentStatus': 'paid',
    'amount': 5950,
    'items': jsonEncode([
      {'id': 'nfx', 'name': 'Netflix Premium - 1 Month', 'price': 2450, 'qty': 1},
      {'id': 'cnv', 'name': 'Canva Pro - 1 Year', 'price': 3500, 'qty': 1},
    ]),
    'customerName': 'Kasun Perera',
    'customerEmail': 'kasun.perera@gmail.com',
    'customerWhatsapp': '+94771234567',
    'paymentSlipId': 'slip2',
    'subscriptionStart': _ago(const Duration(days: 9)),
    'subscriptionEnd': _now.add(const Duration(days: 5)).toIso8601String(),
    'history': [
      _log('Payment marked as paid', const Duration(days: 9, hours: -1)),
      _log('Status changed to processing', const Duration(days: 9, hours: -2)),
      _log('Status changed to completed', const Duration(days: 9, hours: -3)),
    ],
  },
  {
    r'$id': '1d05a6c2xyz',
    r'$createdAt': _ago(const Duration(days: 20)),
    'status': 'cancelled',
    'paymentStatus': 'paid',
    'amount': 1800,
    'refundedAmount': 1200,
    'items': jsonEncode([
      {'id': 'cap', 'name': 'CapCut Pro - 1 Month', 'price': 1800, 'qty': 1},
    ]),
    'customerName': 'Kasun Perera',
    'customerEmail': 'kasun.perera@gmail.com',
    'customerWhatsapp': '+94771234567',
    'paymentSlipId': 'slip3',
    'history': [_log('Refund issued Rs. 1,200', const Duration(days: 17))],
  },
].map(Order.fromDoc).toList();

final fakeTickets = [
  Ticket.fromDoc({
    r'$id': 't1042',
    'customerName': 'Kasun Perera',
    'customerEmail': 'kasun@gmail.com',
    r'$createdAt': _ago(const Duration(days: 6)),
    'subject': 'Netflix asks for a household code',
    'status': 'processing',
    'priority': 'High',
    'message': 'Netflix keeps asking me for a household verification code on my TV. I can not get past this screen.',
    'replies': jsonEncode([
      {
        'message': 'Sorry about that, Kasun. Please send us a photo of the TV screen and we will send you a fresh code.',
        'sender': 'admin',
        'name': 'Dinuka',
        'timestamp': _ago(const Duration(days: 6, hours: -1)),
      },
      {'message': 'Sent the photo on WhatsApp just now.', 'sender': 'customer', 'name': 'Kasun Perera', 'timestamp': _ago(const Duration(days: 6, hours: -2))},
    ]),
  }),
  Ticket.fromDoc({
    r'$id': 't1031',
    'customerName': 'Kasun Perera',
    'customerEmail': 'kasun@gmail.com',
    r'$createdAt': _ago(const Duration(days: 13)),
    'subject': 'Change my WhatsApp number',
    'status': 'closed',
    'message': 'Please change my WhatsApp number to 77 123 4567.',
    'replies': '[]',
  }),
];

final fakeUser = AppUser(id: 'u1', name: 'Kasun Perera', email: 'kasun.perera@gmail.com', labels: const ['customer'], emailVerified: true, prefs: const {'whatsapp': '+94771234567'});
final fakeStaff = AppUser(id: 's1', name: 'Nimal Silva', email: 'nimal@premifylk.com', labels: const ['manager'], emailVerified: true);

class _FakeSession extends SessionNotifier {
  _FakeSession(this.u);
  final AppUser? u;
  @override
  Future<AppUser?> build() async => u;
}

final fakeChat = [
  ChatMessage(id: 'm1', senderId: 'agent', receiverId: 'u1', content: 'Hi Kasun, we received your slip for #69A2C025.', sentAt: DateTime.now().subtract(const Duration(minutes: 30)), isRead: true),
  ChatMessage(id: 'm2', senderId: 'u1', receiverId: 'agent', content: 'Great, thanks! How long does it usually take?', sentAt: DateTime.now().subtract(const Duration(minutes: 25)), isRead: true),
  ChatMessage(
    id: 'm3',
    senderId: 'agent',
    receiverId: 'u1',
    content: "Usually under 30 minutes. I'll message here as soon as it's done.",
    sentAt: DateTime.now().subtract(const Duration(minutes: 20)),
  ),
];

final _reviews = [
  Review(id: 'r1', userName: 'Nadeesha R.', rating: 5, comment: 'Got my login on WhatsApp in about 20 minutes. Works perfectly.', createdAt: DateTime(2026, 12, 3), hasPhoto: true),
  Review(id: 'r2', userName: 'Ashan F.', rating: 5, comment: 'Paid by bank transfer, uploaded the slip, done. Will buy again.', createdAt: DateTime(2026, 11, 28)),
  Review(id: 'r3', userName: 'Tharushi M.', rating: 4, comment: 'Took about 45 minutes on a Sunday, but support kept me updated.', createdAt: DateTime(2026, 11, 20), hasPhoto: true),
];

List fakeOverrides({bool signedIn = true, bool staff = false, AppUser? user}) => [
  productsProvider.overrideWith((ref) async => fakeProducts),
  categoriesProvider.overrideWith((ref) async => fakeCategories),
  faqsProvider.overrideWith((ref) async => defaultFaqs),
  sessionProvider.overrideWith(() => _FakeSession(user ?? (signedIn ? (staff ? fakeStaff : fakeUser) : null))),
  myOrdersProvider.overrideWith((ref) async => signedIn ? fakeOrders : <Order>[]),
  myTicketsProvider.overrideWith((ref) async => fakeTickets),
  ticketProvider.overrideWith((ref, id) async => fakeTickets.firstWhere((t) => t.id == id)),
  chatMessagesProvider.overrideWith((ref) async => fakeChat),
  reviewsProvider.overrideWith((ref, id) async => id == 'gpt' ? _reviews : <Review>[]),
];

// ---------------------------------------------------------------- Staff

final fakeAdmin = AppUser(id: 'a1', name: 'Darshana Wishwajith', email: 'admin@premifylk.com', labels: const ['admin'], emailVerified: true);
final fakeManager = AppUser(id: 'm1', name: 'Nimal Silva', email: 'nimal@premifylk.com', labels: const ['manager'], emailVerified: true);

Map<String, dynamic> _o(
  String id,
  Duration ago,
  String status,
  String pay,
  String name,
  String wa,
  List<(String, String, num, int, num)> items, {
  String? slip,
  num refund = 0,
  String source = '',
  String by = '',
}) => {
  r'$id': id,
  r'$createdAt': _ago(ago),
  r'$updatedAt': _ago(ago),
  'status': status,
  'paymentStatus': pay,
  'amount': items.fold<num>(0, (a, i) => a + i.$3 * i.$4),
  'items': jsonEncode([
    for (final i in items)
      {
        'id': i.$1,
        'name': i.$2,
        'price': i.$3,
        'qty': i.$4,
        'cost': i.$5,
        'duration': i.$2.split(' - ').last,
        'type': 'Private',
        if (status == 'completed') 'startDate': _ago(ago),
        if (status == 'completed') 'endDate': _now.add(const Duration(days: 20)).toIso8601String(),
      },
  ]),
  'customerName': name,
  'customerEmail': '${name.split(' ').first.toLowerCase()}@gmail.com',
  'customerWhatsapp': wa,
  'paymentSlipId': slip,
  'refundedAmount': refund,
  'source': source,
  'processedBy': by,
  'paymentMethod': 'bank_transfer',
  'history': [_log('Status changed to Pending', ago)],
};

final fakeStaffOrders = [
  _o('69a2c025aa', const Duration(hours: 7), 'pending', 'pending', 'Kasun Perera', '+94771234567', [
    ('gpt', 'ChatGPT Plus - 1 Month', 6900, 1, 5200),
    ('cnv', 'Canva Pro - 1 Year', 3500, 2, 1800),
  ], slip: 'slip1'),
  _o('7c3d9a12bb', const Duration(hours: 2), 'pending', 'pending', 'Sachini Wickramasinghe', '+94712223344', [('nfx', 'Netflix Premium - 1 Month', 2450, 1, 1600)], source: 'whatsapp'),
  _o('5e1f0b77cc', const Duration(hours: 1), 'paid', 'paid', 'Ruwan Kumara', '+94765556677', [('spt', 'Spotify Premium - 6 Months', 6500, 1, 4200)], slip: 'slip2', by: 'm1'),
  _o('2a9c4d10dd', const Duration(minutes: 40), 'processing', 'paid', 'Tharushi Madushani', '+94758889900', [('cap', 'CapCut Pro - 1 Year', 13900, 1, 9000)], slip: 'slip3', by: 'm1'),
  _o(
    '3b7e9f14ee',
    const Duration(days: 2),
    'completed',
    'paid',
    'Ashan Fernando',
    '+94701112233',
    [('o365', 'Microsoft Office 365 Family – 12 Months - 12 Months', 12500, 1, 8000)],
    slip: 'slip4',
    by: 'm1',
  ),
  _o('1d05a6c2ff', const Duration(days: 5), 'cancelled', 'paid', 'Nadeesha Rathnayake', '+94779998877', [('cap', 'CapCut Pro - 1 Month', 1800, 1, 1100)], slip: 'slip5', refund: 1200),
].map(Order.fromDoc).toList();

final fakeCustomers = [
  Customer(id: 'c1', name: 'Kasun Perera', email: 'kasun@gmail.com', whatsapp: '+94771234567', totalOrders: 4, totalSpent: 32400, userId: 'u1', createdAt: DateTime(2026, 3, 2)),
  Customer(
    id: 'c2',
    name: 'Sachini Wickramasinghe',
    email: 'sachini@gmail.com',
    whatsapp: '+94712223344',
    totalOrders: 9,
    totalSpent: 148500,
    status: CustomerStatus.lead,
    createdAt: DateTime(2026, 6, 12),
  ),
  Customer(
    id: 'c3',
    name: 'Ruwan Kumara',
    email: 'ruwan@gmail.com',
    whatsapp: '+94765556677',
    totalOrders: 1,
    totalSpent: 6500,
    status: CustomerStatus.blocked,
    userId: 'u3',
    createdAt: DateTime(2026, 9, 21),
  ),
];

final fakeManagers = [
  Manager(id: 'm1', name: 'Nimal Silva', email: 'nimal@premifylk.com', whatsapp: '+94770001122', nic: '199912345678', verified: true, createdAt: DateTime(2026, 4, 1)),
  Manager(id: 'm2', name: 'Dilini Weerasinghe', email: 'dilini@premifylk.com', whatsapp: '+94770003344', active: false, createdAt: DateTime(2026, 11, 20)),
];

final fakeSubscribers = [
  Subscriber(id: 's1', email: 'kasun@gmail.com', active: true, source: 'website', createdAt: DateTime.now().subtract(const Duration(days: 3))),
  Subscriber(id: 's2', email: 'ashan@gmail.com', active: false, source: 'android', createdAt: DateTime(2026, 8, 1)),
];

final fakeUsers = [
  StaffUserRow(id: 'a1', name: 'Darshana Wishwajith', email: 'admin@premifylk.com', labels: const ['admin'], verified: true, active: true, joined: DateTime(2025, 12, 1)),
  StaffUserRow(id: 'm1', name: 'Nimal Silva', email: 'nimal@premifylk.com', labels: const ['manager'], verified: true, active: true, joined: DateTime(2026, 4, 1)),
  StaffUserRow(id: 'u1', name: 'Kasun Perera', email: 'kasun@gmail.com', labels: const ['customer'], verified: false, active: true, joined: DateTime(2026, 3, 2)),
];

List staffOverrides(AppUser me) => [
  ...fakeOverrides(user: me),
  staffOrdersProvider.overrideWith((ref) async => fakeStaffOrders),
  staffProductsProvider.overrideWith((ref) async => fakeProducts),
  staffCustomersProvider.overrideWith((ref) async => fakeCustomers),
  staffManagersProvider.overrideWith((ref) async => fakeManagers),
  staffTicketsProvider.overrideWith((ref) async => fakeTickets),
  staffFaqsProvider.overrideWith((ref) async => defaultFaqs),
  staffSubscribersProvider.overrideWith((ref) async => fakeSubscribers),
  staffUsersProvider.overrideWith((ref) async => fakeUsers),
  staffChatProvider.overrideWith(
    (ref) async => [
      ChatMessage(id: 'x1', senderId: 'u1', receiverId: me.id, content: 'Hi, I uploaded my slip for #69A2C025', sentAt: DateTime.now().subtract(const Duration(minutes: 12))),
      ChatMessage(id: 'x2', senderId: me.id, receiverId: 'u1', content: 'Thanks Kasun, checking it now.', sentAt: DateTime.now().subtract(const Duration(minutes: 10)), isRead: true),
    ],
  ),
];
