import 'package:intl/intl.dart';

final _num = NumberFormat('#,##0', 'en_US');

/// Prices are always written "Rs. 12,500".
String rs(num n) => 'Rs. ${_num.format(n.round())}';

/// Order numbers: first 8 characters of the Appwrite document ID, upper case
/// ("#69A2C025"), matching how the website shows them.
String orderNo(String id) => id.length <= 8 ? id.toUpperCase() : id.substring(0, 8).toUpperCase();

String dayMonthYear(DateTime d) => DateFormat('d MMM yyyy').format(d.toLocal());
String dayMonth(DateTime d) => DateFormat('d MMM').format(d.toLocal());
String dayMonthTime(DateTime d) => DateFormat('d MMM, h:mm a').format(d.toLocal());
String timeOnly(DateTime d) => DateFormat('HH:mm').format(d.toLocal());

/// "10:51" today, "5 Dec" otherwise.
String shortStamp(DateTime d) {
  final now = DateTime.now();
  final l = d.toLocal();
  return (l.year == now.year && l.month == now.month && l.day == now.day) ? timeOnly(l) : dayMonth(l);
}

/// Two-letter initials for avatars ("Kasun Perera" -> "KP").
String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, parts.first.length.clamp(1, 2)).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// "k***@gmail.com"
String maskEmail(String email) {
  final m = RegExp(r'^(.)[^@]*(@.*)$').firstMatch(email);
  return m == null ? email : '${m.group(1)}***${m.group(2)}';
}

DateTime? parseDate(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
