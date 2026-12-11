// Premify LK design system tokens, ported 1:1 from the design system's
// tokens/colors.css, typography.css and spacing.css. Never invent new values:
// add them here first.
import 'package:material_ui/material_ui.dart';

/// Raw palette (same names as the CSS custom properties).
abstract final class Palette {
  static const amber50 = Color(0xFFFFFBEB);
  static const amber100 = Color(0xFFFEF3C7);
  static const amber200 = Color(0xFFFDE68A);
  static const amber300 = Color(0xFFFCD34D);
  static const amber400 = Color(0xFFFBBF24);
  static const amber500 = Color(0xFFF59E0B);
  static const amber600 = Color(0xFFD97706);
  static const amber700 = Color(0xFFB45309);
  static const amber800 = Color(0xFF92400E);
  static const amber900 = Color(0xFF78350F);

  static const neutral0 = Color(0xFFFFFFFF);
  static const neutral50 = Color(0xFFFAFAFA);
  static const neutral100 = Color(0xFFF5F5F5);
  static const neutral200 = Color(0xFFE5E5E5);
  static const neutral300 = Color(0xFFD4D4D4);
  static const neutral400 = Color(0xFFA3A3A3);
  static const neutral500 = Color(0xFF737373);
  static const neutral600 = Color(0xFF525252);
  static const neutral700 = Color(0xFF404040);
  static const neutral800 = Color(0xFF262626);
  static const neutral900 = Color(0xFF171717);
  static const neutral950 = Color(0xFF0A0A0A);

  static const brandYellow = Color(0xFFFFE82A);
  static const brandOrange = Color(0xFFFF7E29);

  /// `--brand-gradient`: hero and success moments only.
  static const brandGradient = LinearGradient(colors: [brandYellow, amber400, brandOrange], stops: [0, .5, 1]);
}

/// One colour pair for a status (foreground text/dot, background pill).
@immutable
class Tone {
  const Tone(this.fg, this.bg);
  final Color fg;
  final Color bg;
  static Tone lerp(Tone a, Tone b, double t) => Tone(Color.lerp(a.fg, b.fg, t)!, Color.lerp(a.bg, b.bg, t)!);
}

/// Semantic colours. Light and dark sets mirror `:root` and
/// `[data-theme="dark"]` in colors.css.
@immutable
class PremifyColors extends ThemeExtension<PremifyColors> {
  const PremifyColors({
    required this.primary,
    required this.onPrimary,
    required this.primaryHover,
    required this.primaryPressed,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.fg1,
    required this.fg2,
    required this.fg3,
    required this.fgDisabled,
    required this.border,
    required this.borderStrong,
    required this.error,
    required this.onError,
    required this.errorContainer,
    required this.success,
    required this.successContainer,
    required this.info,
    required this.infoContainer,
    required this.pending,
    required this.verified,
    required this.processing,
    required this.completed,
    required this.cancelled,
    required this.refunded,
    required this.scrim,
    required this.isDark,
  });

  final Color primary, onPrimary, primaryHover, primaryPressed;
  final Color primaryContainer, onPrimaryContainer;
  final Color bg, surface, surface2, surface3;
  final Color fg1, fg2, fg3, fgDisabled;
  final Color border, borderStrong;
  final Color error, onError, errorContainer;
  final Color success, successContainer, info, infoContainer;
  final Tone pending, verified, processing, completed, cancelled, refunded;
  final Color scrim;
  final bool isDark;

  static const light = PremifyColors(
    primary: Palette.amber500,
    onPrimary: Color(0xFF171717),
    primaryHover: Palette.amber400,
    primaryPressed: Palette.amber600,
    primaryContainer: Palette.amber100,
    onPrimaryContainer: Palette.amber900,
    bg: Palette.neutral50,
    surface: Palette.neutral0,
    surface2: Palette.neutral100,
    surface3: Palette.neutral200,
    fg1: Palette.neutral900,
    fg2: Palette.neutral600,
    fg3: Palette.neutral500,
    fgDisabled: Palette.neutral400,
    border: Palette.neutral200,
    borderStrong: Palette.neutral300,
    error: Color(0xFFDC2626),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFEE2E2),
    success: Color(0xFF16A34A),
    successContainer: Color(0xFFDCFCE7),
    info: Color(0xFF2563EB),
    infoContainer: Color(0xFFDBEAFE),
    pending: Tone(Color(0xFFB45309), Color(0xFFFEF3C7)),
    verified: Tone(Color(0xFF1D4ED8), Color(0xFFDBEAFE)),
    processing: Tone(Color(0xFF6D28D9), Color(0xFFEDE9FE)),
    completed: Tone(Color(0xFF15803D), Color(0xFFDCFCE7)),
    cancelled: Tone(Color(0xFFB91C1C), Color(0xFFFEE2E2)),
    refunded: Tone(Color(0xFF404040), Color(0xFFE5E5E5)),
    scrim: Color(0x800A0A0A),
    isDark: false,
  );

  static const dark = PremifyColors(
    primary: Palette.amber500,
    onPrimary: Color(0xFF171717),
    primaryHover: Palette.amber400,
    primaryPressed: Palette.amber600,
    primaryContainer: Color(0xFF3A2A06),
    onPrimaryContainer: Palette.amber200,
    bg: Palette.neutral950,
    surface: Palette.neutral900,
    surface2: Palette.neutral800,
    surface3: Palette.neutral700,
    fg1: Palette.neutral50,
    fg2: Palette.neutral400,
    fg3: Palette.neutral500,
    fgDisabled: Palette.neutral600,
    border: Palette.neutral800,
    borderStrong: Palette.neutral700,
    error: Color(0xFFF87171),
    onError: Color(0xFF171717),
    errorContainer: Color(0xFF450A0A),
    success: Color(0xFF4ADE80),
    successContainer: Color(0xFF052E16),
    info: Color(0xFF60A5FA),
    infoContainer: Color(0xFF172554),
    pending: Tone(Color(0xFFFCD34D), Color(0xFF3A2A06)),
    verified: Tone(Color(0xFF93C5FD), Color(0xFF172554)),
    processing: Tone(Color(0xFFC4B5FD), Color(0xFF2E1065)),
    completed: Tone(Color(0xFF86EFAC), Color(0xFF052E16)),
    cancelled: Tone(Color(0xFFFCA5A5), Color(0xFF450A0A)),
    refunded: Tone(Color(0xFFD4D4D4), Color(0xFF262626)),
    scrim: Color(0x800A0A0A),
    isDark: true,
  );

  @override
  PremifyColors copyWith() => this;

  @override
  PremifyColors lerp(PremifyColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return PremifyColors(
      primary: c(primary, other.primary),
      onPrimary: c(onPrimary, other.onPrimary),
      primaryHover: c(primaryHover, other.primaryHover),
      primaryPressed: c(primaryPressed, other.primaryPressed),
      primaryContainer: c(primaryContainer, other.primaryContainer),
      onPrimaryContainer: c(onPrimaryContainer, other.onPrimaryContainer),
      bg: c(bg, other.bg),
      surface: c(surface, other.surface),
      surface2: c(surface2, other.surface2),
      surface3: c(surface3, other.surface3),
      fg1: c(fg1, other.fg1),
      fg2: c(fg2, other.fg2),
      fg3: c(fg3, other.fg3),
      fgDisabled: c(fgDisabled, other.fgDisabled),
      border: c(border, other.border),
      borderStrong: c(borderStrong, other.borderStrong),
      error: c(error, other.error),
      onError: c(onError, other.onError),
      errorContainer: c(errorContainer, other.errorContainer),
      success: c(success, other.success),
      successContainer: c(successContainer, other.successContainer),
      info: c(info, other.info),
      infoContainer: c(infoContainer, other.infoContainer),
      pending: Tone.lerp(pending, other.pending, t),
      verified: Tone.lerp(verified, other.verified, t),
      processing: Tone.lerp(processing, other.processing, t),
      completed: Tone.lerp(completed, other.completed, t),
      cancelled: Tone.lerp(cancelled, other.cancelled, t),
      refunded: Tone.lerp(refunded, other.refunded, t),
      scrim: c(scrim, other.scrim),
      isDark: t < .5 ? isDark : other.isDark,
    );
  }
}

/// Type scale from typography.css (M3 roles). Colour is applied at use.
abstract final class T {
  static const sans = 'Geist';
  static const mono = 'GeistMono';

  static TextStyle _s(double size, double line, FontWeight w, [String f = sans]) =>
      TextStyle(fontFamily: f, fontSize: size, height: line / size, fontWeight: w, leadingDistribution: TextLeadingDistribution.even);

  static final displayLg = _s(57, 64, FontWeight.w600);
  static final headlineMd = _s(28, 36, FontWeight.w600);
  static final headlineSm = _s(24, 32, FontWeight.w600);
  static final titleLg = _s(22, 28, FontWeight.w600);
  static final titleMd = _s(16, 24, FontWeight.w600);
  static final titleSm = _s(14, 20, FontWeight.w600);
  static final bodyLg = _s(16, 24, FontWeight.w400);
  static final bodyMd = _s(14, 20, FontWeight.w400);
  static final bodySm = _s(12, 16, FontWeight.w400);
  static final labelLg = _s(14, 20, FontWeight.w500);
  static final labelMd = _s(12, 16, FontWeight.w500);
  static final labelSm = _s(11, 16, FontWeight.w500);
  static final price = _s(18, 24, FontWeight.w600);

  /// Big numbers on product detail and the checkout transfer card.
  static final priceXl = _s(26, 32, FontWeight.w700).copyWith(letterSpacing: -0.26);
  static final priceMd = _s(16, 24, FontWeight.w700);

  /// Primary CTA label (600 15px).
  static final cta = _s(15, 20, FontWeight.w600);
  static final monoMd = _s(13, 16, FontWeight.w500, mono);
  static final monoLg = _s(16, 24, FontWeight.w500, mono);
}

/// 4dp spacing grid (`--space-*`).
abstract final class S {
  static const s1 = 4.0, s2 = 8.0, s3 = 12.0, s4 = 16.0, s5 = 20.0, s6 = 24.0, s8 = 32.0, s10 = 40.0, s12 = 48.0, s16 = 64.0;
  static const touch = 48.0;
  static const gutter = 16.0;
}

/// Corner radii (`--radius-*`).
abstract final class R {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 20.0, xxl = 28.0, full = 999.0;
}

/// Shadows (`--shadow-*` plus the amber glow under the main CTA).
abstract final class Shadows {
  static const s1 = [BoxShadow(color: Color(0x0F171717), offset: Offset(0, 1), blurRadius: 2), BoxShadow(color: Color(0x14171717), offset: Offset(0, 1), blurRadius: 3)];
  static const s2 = [BoxShadow(color: Color(0x14171717), offset: Offset(0, 2), blurRadius: 6), BoxShadow(color: Color(0x0F171717), offset: Offset(0, 4), blurRadius: 12)];
  static const s3 = [BoxShadow(color: Color(0x1F171717), offset: Offset(0, 8), blurRadius: 24)];
  static const brand = [BoxShadow(color: Color(0xB3F59E0B), offset: Offset(0, 8), blurRadius: 20, spreadRadius: -8)];
  static const stickyBar = [BoxShadow(color: Color(0x14171717), offset: Offset(0, -6), blurRadius: 20)];
}

/// Motion (`--dur-*`, `--ease-*`).
abstract final class Motion {
  static const short = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 250);
  static const long = Duration(milliseconds: 400);
  static const standard = Cubic(.2, 0, 0, 1);
  static const emphasized = Cubic(.3, 0, 0, 1);
}

extension PremifyContext on BuildContext {
  PremifyColors get c => Theme.of(this).extension<PremifyColors>()!;
}
