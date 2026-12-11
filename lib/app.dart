import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/tokens.dart';
import 'router.dart';
import 'state/app_state.dart';

class PremifyApp extends ConsumerStatefulWidget {
  const PremifyApp({super.key});
  @override
  ConsumerState<PremifyApp> createState() => _PremifyAppState();
}

class _PremifyAppState extends ConsumerState<PremifyApp> {
  StreamSubscription<Uri>? _links;

  @override
  void initState() {
    super.initState();
    // Email links (verification) open inside the app when App Links are set up.
    _links = AppLinks().uriLinkStream.listen((uri) {
      if (uri.path.startsWith('/verify')) ref.read(routerProvider).go(Uri(path: '/verify', queryParameters: uri.queryParameters).toString());
    });
  }

  @override
  void dispose() {
    _links?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Premify LK',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(PremifyColors.light),
      darkTheme: buildTheme(PremifyColors.dark),
      themeMode: mode,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        final c = context.c;
        return AnnotatedRegion<SystemUiOverlayStyle>(value: overlayFor(c), child: child ?? const SizedBox());
      },
    );
  }
}
