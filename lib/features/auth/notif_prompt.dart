import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../widgets/ui.dart';

/// CU-12 Notification pre-prompt, shown once after the first sign-in.
/// Push needs Firebase Cloud Messaging and a notifications store (backend
/// note in the guide); until then "Turn on" records the choice.
Future<void> showNotifPrompt(BuildContext context) {
  return showPSheet(
    context,
    builder: (ctx) {
      final c = ctx.c;
      const reasons = [(L.check, 'Your payment is verified'), (L.package, 'Your subscription is delivered'), (L.clock, 'A plan is about to end')];
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Stack(
                children: [
                  Well(L.bell, size: 88, iconSize: 40, bg: c.primaryContainer, fg: c.onPrimaryContainer),
                  Positioned(
                    top: 14,
                    right: 16,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: c.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.surface, width: 3),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "Know the moment it's ready",
              textAlign: TextAlign.center,
              style: T.titleLg.copyWith(color: c.fg1),
            ),
            const SizedBox(height: 4),
            Text(
              'Turn on notifications so we can tell you when:',
              textAlign: TextAlign.center,
              style: T.bodyMd.copyWith(color: c.fg2),
            ),
            const SizedBox(height: 16),
            for (final (icon, t) in reasons)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Well(icon, size: 32, iconSize: 16, fg: c.fg1),
                    const SizedBox(width: 12),
                    Text(t, style: T.bodyMd.copyWith(color: c.fg1)),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Btn(
              'Turn on notifications',
              onTap: () {
                Navigator.pop(ctx);
                snack(context, 'Notifications turned on');
              },
            ),
            const SizedBox(height: 4),
            Btn(
              'Not now',
              kind: BtnKind.text,
              height: 48,
              textStyle: T.labelLg.copyWith(color: c.fg2),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      );
    },
  );
}
