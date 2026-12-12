import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config.dart';
import '../core/theme/tokens.dart';
import '../data/backend.dart';
import 'ui.dart';

/// Sends `client.ping()` to the Appwrite project so you can check that the
/// app reaches the backend. Shown in Settings and on the "not configured" screen.
class AppwritePing extends ConsumerStatefulWidget {
  const AppwritePing({super.key, this.card = true});

  /// Wraps the control in a [PCard] with a title. Off for compact screens.
  final bool card;

  @override
  ConsumerState<AppwritePing> createState() => _AppwritePingState();
}

class _AppwritePingState extends ConsumerState<AppwritePing> {
  bool _busy = false;
  bool? _ok;
  String? _detail;

  Future<void> _ping() async {
    setState(() {
      _busy = true;
      _ok = null;
      _detail = null;
    });
    final watch = Stopwatch()..start();
    try {
      final res = await ref.read(clientProvider).ping();
      if (!mounted) return;
      setState(() {
        _ok = true;
        _detail = 'Connected in ${watch.elapsedMilliseconds} ms${res.isEmpty ? '' : ' · $res'}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ok = false;
        _detail = AppError.from(e).message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tone = _ok == null ? null : (_ok! ? c.completed : c.cancelled);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.card) ...[
          Text('Backend connection', style: T.titleSm.copyWith(color: c.fg1)),
          const SizedBox(height: 4),
        ],
        Text('${Env.projectName} · ${Uri.tryParse(Env.endpoint)?.host ?? Env.endpoint}', style: T.bodySm.copyWith(color: c.fg3), textAlign: widget.card ? TextAlign.start : TextAlign.center),
        const SizedBox(height: 12),
        Btn(_busy ? 'Pinging…' : 'Send a ping', kind: BtnKind.outline, icon: L.activity, height: 44, loading: _busy, onTap: _busy ? null : _ping),
        if (_ok != null) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: tone!.bg, borderRadius: BorderRadius.circular(R.md)),
              child: Row(
                children: [
                  Icon(_ok! ? L.circleCheck : L.circleAlert, size: 18, color: tone.fg),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_detail ?? '', style: T.bodySm.copyWith(color: tone.fg))),
                ],
              ),
            ),
          ),
        ],
      ],
    );
    return widget.card ? PCard(child: body) : body;
  }
}
