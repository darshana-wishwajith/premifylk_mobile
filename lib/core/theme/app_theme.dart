import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Material 3 theme with fixed brand colours (never `ColorScheme.fromSeed`).
ThemeData buildTheme(PremifyColors c) {
  final scheme = ColorScheme(
    brightness: c.isDark ? Brightness.dark : Brightness.light,
    primary: c.primary,
    onPrimary: c.onPrimary,
    primaryContainer: c.primaryContainer,
    onPrimaryContainer: c.onPrimaryContainer,
    secondary: c.fg1,
    onSecondary: c.surface,
    error: c.error,
    onError: c.onError,
    errorContainer: c.errorContainer,
    onErrorContainer: c.error,
    surface: c.surface,
    onSurface: c.fg1,
    onSurfaceVariant: c.fg2,
    surfaceContainerHighest: c.surface3,
    surfaceContainerHigh: c.surface2,
    surfaceContainer: c.surface2,
    surfaceContainerLow: c.surface,
    surfaceContainerLowest: c.surface,
    outline: c.borderStrong,
    outlineVariant: c.border,
    scrim: c.scrim,
    inverseSurface: Palette.neutral900,
    onInverseSurface: Palette.neutral50,
    inversePrimary: Palette.amber400,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: T.sans, scaffoldBackgroundColor: c.bg, splashFactory: InkRipple.splashFactory, extensions: [c]);
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.fg1, displayColor: c.fg1, fontFamily: T.sans),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.primary, selectionColor: c.primary.withValues(alpha: .3), selectionHandleColor: c.primary),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(backgroundColor: c.bg, surfaceTintColor: Colors.transparent, foregroundColor: c.fg1, elevation: 0, systemOverlayStyle: overlayFor(c)),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()}),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary, linearTrackColor: c.surface3),
  );
}

SystemUiOverlayStyle overlayFor(PremifyColors c, {bool darkContent = false}) {
  final darkIcons = darkContent || !c.isDark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: darkIcons ? Brightness.dark : Brightness.light,
    statusBarBrightness: darkIcons ? Brightness.light : Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: darkIcons ? Brightness.dark : Brightness.light,
  );
}
