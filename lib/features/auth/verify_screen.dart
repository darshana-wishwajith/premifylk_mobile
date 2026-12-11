import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/backend.dart';
import '../../widgets/ui.dart';
import '../system/message_screen.dart';

/// Opens from the Appwrite verification email (App Link to /verify).
class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({super.key, this.userId, this.secret});
  final String? userId, secret;
  @override
  ConsumerState<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends ConsumerState<VerifyScreen> {
  bool? _ok;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    if (widget.userId == null || widget.secret == null) return setState(() => _ok = false);
    try {
      await ref.read(authRepoProvider).confirmVerification(widget.userId!, widget.secret!);
      if (mounted) setState(() => _ok = true);
    } catch (_) {
      if (mounted) setState(() => _ok = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ok == null) return Scaffold(backgroundColor: Theme.of(context).scaffoldBackgroundColor, body: const Loading());
    return MessageScreen(kind: _ok! ? 'verify-ok' : 'verify-exp');
  }
}
