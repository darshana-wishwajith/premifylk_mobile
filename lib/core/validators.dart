import 'package:material_ui/material_ui.dart';

import 'theme/tokens.dart';

final _emailRe = RegExp(r'^\S+@\S+\.\S+$');
bool isEmail(String v) => _emailRe.hasMatch(v.trim());

/// Sri Lankan mobile: 9 digits starting with 7 (the +94 prefix is shown
/// separately).
String waDigits(String v) {
  var d = v.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('94') && d.length > 9) d = d.substring(2);
  if (d.startsWith('0') && d.length == 10) d = d.substring(1);
  return d;
}

bool waValid(String v) => RegExp(r'^7\d{8}$').hasMatch(waDigits(v));

/// Show an error as soon as the input can no longer become valid.
bool waInvalid(String v) {
  final d = waDigits(v);
  return d.isNotEmpty && !waValid(v) && (d.length >= 9 || !d.startsWith('7'));
}

/// "77 123 4567"
String waPretty(String v) {
  final d = waDigits(v);
  if (d.length != 9) return v;
  return '${d.substring(0, 2)} ${d.substring(2, 5)} ${d.substring(5)}';
}

String waE164(String v) => '+94${waDigits(v)}';

/// Password strength exactly as the prototype scores it (0–4).
class Strength {
  Strength(String pw)
    : score = pw.isEmpty
          ? 0
          : ((pw.length >= 8 ? 1 : 0) +
                    (RegExp(r'[A-Z]').hasMatch(pw) && RegExp(r'[a-z]').hasMatch(pw) ? 1 : 0) +
                    (RegExp(r'\d').hasMatch(pw) ? 1 : 0) +
                    (RegExp(r'[^A-Za-z0-9]').hasMatch(pw) ? 1 : 0))
                .clamp(1, 4),
      longEnough = pw.length >= 8,
      hasNumber = RegExp(r'\d').hasMatch(pw);

  final int score;
  final bool longEnough;
  final bool hasNumber;

  String get label => const ['', 'Weak', 'Fair', 'Good', 'Strong'][score];

  Color color(PremifyColors c) => [c.fg3, c.error, c.pending.fg, c.success, c.success][score];
}
