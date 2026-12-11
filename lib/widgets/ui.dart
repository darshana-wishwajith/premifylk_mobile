// Shared component sheet: Button, TextField, StatusBadge, StockBadge, cards,
// sheets, dialogs and snackbars. Every screen builds from these so the same
// component always looks and behaves the same.
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/tokens.dart';
import '../core/validators.dart';
import '../data/models.dart';

typedef L = LucideIcons;

/// Scales to 0.97 while pressed (motion spec).
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = .97, this.semanticLabel, this.borderRadius});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final String? semanticLabel;
  final BorderRadius? borderRadius;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final w = AnimatedScale(scale: _down ? widget.scale : 1, duration: Motion.short, curve: Motion.standard, child: widget.child);
    if (widget.onTap == null) return w;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: w,
      ),
    );
  }
}

enum BtnKind { primary, tonal, outline, dark, text, danger, dangerText }

class Btn extends StatelessWidget {
  const Btn(
    this.label, {
    super.key,
    this.onTap,
    this.kind = BtnKind.primary,
    this.icon,
    this.trailing,
    this.height = 52,
    this.loading = false,
    this.expand = true,
    this.glow,
    this.radius = R.lg,
    this.padding = 20,
    this.textStyle,
  });
  final String label;
  final VoidCallback? onTap;
  final BtnKind kind;
  final IconData? icon, trailing;
  final double height;
  final bool loading, expand;
  final bool? glow;
  final double radius, padding;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = onTap != null || loading;
    final (bg, fg, border) = switch (kind) {
      BtnKind.primary => enabled ? (c.primary, c.onPrimary, null) : (c.surface3, c.fgDisabled, null),
      BtnKind.tonal => (c.primaryContainer, c.onPrimaryContainer, null),
      BtnKind.outline => (c.surface, enabled ? c.fg1 : c.fgDisabled, c.borderStrong),
      BtnKind.dark => (Palette.neutral900, Palette.neutral0, null),
      BtnKind.text => (Colors.transparent, c.fg1, null),
      BtnKind.danger => (c.error, c.onError, null),
      BtnKind.dangerText => (Colors.transparent, c.error, null),
    };
    final showGlow = (glow ?? (kind == BtnKind.primary && height >= 48)) && enabled;
    final style = textStyle ?? (height >= 52 ? T.cta : T.labelLg);
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg)), const SizedBox(width: 10)],
        if (!loading && icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            style: style.copyWith(color: fg),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), Icon(trailing, size: 18, color: fg)],
      ],
    );
    return Pressable(
      onTap: loading ? null : onTap,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: Motion.medium,
        height: height,
        padding: EdgeInsets.symmetric(horizontal: padding),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radius),
          border: border == null ? null : Border.all(color: border),
          boxShadow: showGlow ? Shadows.brand : null,
        ),
        alignment: expand ? Alignment.center : null,
        child: content,
      ),
    );
  }
}

/// 48dp round icon button (always has a screen-reader label).
class IconBtn extends StatelessWidget {
  const IconBtn(this.icon, {super.key, required this.label, this.onTap, this.color, this.size = 22, this.bg, this.shadow = false, this.dimension = 48, this.badge});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color, bg;
  final double size, dimension;
  final bool shadow;
  final String? badge;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: dimension,
        child: Material(
          color: bg ?? Colors.transparent,
          shape: const CircleBorder(),
          elevation: 0,
          shadowColor: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: shadow ? Shadows.s2 : null),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: size, color: onTap == null ? c.fgDisabled : (color ?? c.fg1)),
                  if (badge != null && badge!.isNotEmpty)
                    Positioned(
                      top: 8,
                      right: 6,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 18),
                        height: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          color: c.error,
                          borderRadius: BorderRadius.circular(R.full),
                          border: Border.all(color: c.bg, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          badge!,
                          style: T.labelSm.copyWith(color: c.onError, fontWeight: FontWeight.w600, height: 1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small text action in on-primary-container ("See all", "Forgot password?").
class LinkBtn extends StatelessWidget {
  const LinkBtn(this.label, {super.key, this.onTap, this.color, this.underline = false, this.height = 48, this.style});
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final bool underline;
  final double height;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.c.onPrimaryContainer;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(R.sm),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          child: Text(
            label,
            style: (style ?? T.labelLg).copyWith(color: fg, decoration: underline ? TextDecoration.underline : null, decorationColor: fg, fontWeight: underline ? FontWeight.w600 : null),
          ),
        ),
      ),
    );
  }
}

/// Top bar: 64dp, back button and title (title-md, or mono for order numbers).
class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    this.title,
    this.titleWidget,
    this.actions = const [],
    this.onBack,
    this.height = 64,
    this.showBack = true,
    this.bg,
    this.border = false,
    this.backIcon = L.arrowLeft,
    this.fg,
  });
  final String? title;
  final Widget? titleWidget;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final double height;
  final bool showBack, border;
  final Color? bg, fg;
  final IconData backIcon;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: bg,
        border: border ? Border(bottom: BorderSide(color: c.border)) : null,
      ),
      child: Row(
        children: [
          if (showBack) IconBtn(backIcon, label: backIcon == L.x ? 'Close' : 'Back', color: fg, onTap: onBack ?? () => Navigator.of(context).maybePop()),
          if (showBack) const SizedBox(width: 4) else const SizedBox(width: 12),
          Expanded(
            child:
                titleWidget ??
                Text(
                  title ?? '',
                  style: T.titleMd.copyWith(color: fg ?? c.fg1),
                  overflow: TextOverflow.ellipsis,
                ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Surface card: radius-xl, 1px border, no shadow (no borders on shadows).
class PCard extends StatelessWidget {
  const PCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.border = true, this.radius = R.xl, this.onTap, this.margin});
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets? margin;
  final Color? color;
  final bool border;
  final double radius;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // A Material surface, so ripples, switches and list tiles inside the card
    // paint on it (a plain decorated box would hide them).
    final box = Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: color ?? c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: border ? BorderSide(color: c.border) : BorderSide.none),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
    return onTap == null ? box : Pressable(onTap: onTap, scale: .98, child: box);
  }
}

/// Labelled text field (52dp, radius-lg, amber focus ring).
class PField extends StatefulWidget {
  const PField({
    super.key,
    this.label,
    this.controller,
    this.hint,
    this.obscure = false,
    this.keyboard,
    this.onChanged,
    this.error,
    this.helper,
    this.helperColor,
    this.autofill,
    this.maxLines = 1,
    this.prefix,
    this.suffix,
    this.height = 52,
    this.textInputAction,
    this.onSubmitted,
    this.formatters,
    this.autofocus = false,
    this.focusNode,
    this.labelTrailing,
  });
  final String? label, hint, error, helper;
  final Color? helperColor;
  final TextEditingController? controller;
  final bool obscure, autofocus;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofill;
  final int maxLines;
  final String? prefix;
  final Widget? suffix;
  final double height;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? formatters;
  final FocusNode? focusNode;
  final String? labelTrailing;

  @override
  State<PField> createState() => _PFieldState();
}

class _PFieldState extends State<PField> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hasErr = widget.error != null && widget.error!.isNotEmpty;
    final focused = _focus.hasFocus;
    final borderColor = hasErr
        ? c.error
        : focused
        ? c.primary
        : c.borderStrong;
    final borderWidth = hasErr || focused ? 2.0 : 1.0;
    final multiline = widget.maxLines > 1;
    final field = TextField(
      controller: widget.controller,
      focusNode: _focus,
      obscureText: widget.obscure,
      keyboardType: multiline ? TextInputType.multiline : widget.keyboard,
      onChanged: widget.onChanged,
      autofillHints: widget.autofill,
      maxLines: widget.maxLines,
      minLines: multiline ? widget.maxLines : 1,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      inputFormatters: widget.formatters,
      autofocus: widget.autofocus,
      style: T.bodyLg.copyWith(color: c.fg1),
      cursorColor: c.primary,
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        hintText: widget.hint,
        hintStyle: T.bodyLg.copyWith(color: c.fg3),
        contentPadding: EdgeInsets.symmetric(horizontal: widget.prefix == null ? 16 : 12, vertical: multiline ? 14 : 0),
      ),
    );
    final box = AnimatedContainer(
      duration: Motion.short,
      height: multiline ? null : widget.height,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(R.lg),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          if (widget.prefix != null)
            Container(
              height: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.surface2,
                border: Border(right: BorderSide(color: c.border)),
              ),
              child: Text(widget.prefix!, style: T.labelLg.copyWith(color: c.fg1)),
            ),
          Expanded(child: field),
          if (widget.suffix != null) widget.suffix!,
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) ...[
          Text.rich(
            TextSpan(
              text: widget.label,
              style: T.labelLg.copyWith(color: c.fg2),
              children: [
                if (widget.labelTrailing != null)
                  TextSpan(
                    text: ' ${widget.labelTrailing}',
                    style: TextStyle(color: c.fg3),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
        box,
        if (hasErr) ...[const SizedBox(height: 6), Text(widget.error!, style: T.bodySm.copyWith(color: c.error))],
        if (!hasErr && widget.helper != null) ...[const SizedBox(height: 6), Text(widget.helper!, style: T.bodySm.copyWith(color: widget.helperColor ?? c.fg2))],
      ],
    );
  }
}

/// Read-only field with a lock (account email).
class LockedField extends StatelessWidget {
  const LockedField({super.key, required this.label, required this.value, this.helper});
  final String label, value;
  final String? helper;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: T.labelLg.copyWith(color: c.fg2)),
        const SizedBox(height: 6),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.lg)),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  style: T.bodyLg.copyWith(color: c.fg2),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Semantics(
                label: 'Read only',
                child: Icon(L.lock, size: 18, color: c.fg2),
              ),
            ],
          ),
        ),
        if (helper != null) ...[const SizedBox(height: 6), Text(helper!, style: T.bodySm.copyWith(color: c.fg3))],
      ],
    );
  }
}

/// Eye toggle for password fields.
class EyeToggle extends StatelessWidget {
  const EyeToggle({super.key, required this.shown, required this.onTap});
  final bool shown;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IconBtn(shown ? L.eyeOff : L.eye, label: shown ? 'Hide password' : 'Show password', size: 20, color: context.c.fg2, onTap: onTap);
}

class StrengthMeter extends StatelessWidget {
  const StrengthMeter({super.key, required this.password, this.rule = 'At least 8 characters'});
  final String password, rule;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strength(password);
    final col = s.color(c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: AnimatedContainer(
                  duration: Motion.short,
                  height: 4,
                  decoration: BoxDecoration(color: i < s.score ? col : c.surface3, borderRadius: BorderRadius.circular(2)),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(rule, style: T.bodySm.copyWith(color: s.longEnough ? c.success : c.fg2)),
            ),
            Text(
              s.label,
              style: T.bodySm.copyWith(color: col, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ],
    );
  }
}

/// Pill with a dot and words — status is never colour alone.
class PBadge extends StatelessWidget {
  const PBadge(this.label, this.tone, {super.key, this.height = 24, this.style});
  final String label;
  final Tone tone;
  final double height;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: EdgeInsets.symmetric(horizontal: height >= 28 ? 12 : (height <= 22 ? 8 : 10)),
    decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(R.full)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: tone.fg, shape: BoxShape.circle),
        ),
        SizedBox(width: height <= 22 ? 5 : 6),
        Text(
          label,
          style:
              (style ??
                      (height >= 28
                          ? T.labelLg
                          : height <= 22
                          ? T.labelSm
                          : T.labelMd))
                  .copyWith(color: tone.fg),
        ),
      ],
    ),
  );
}

Tone statusTone(PremifyColors c, OrderStatus s) => switch (s) {
  OrderStatus.pending => c.pending,
  OrderStatus.verified => c.verified,
  OrderStatus.processing => c.processing,
  OrderStatus.completed => c.completed,
  OrderStatus.cancelled => c.cancelled,
  OrderStatus.refunded => c.refunded,
};

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key, this.height = 24});
  final OrderStatus status;
  final double height;
  @override
  Widget build(BuildContext context) => PBadge(status.label, statusTone(context.c, status), height: height);
}

(String, Tone) stockInfo(PremifyColors c, int stock) => stock <= 0
    ? ('Out of stock', c.cancelled)
    : stock <= 3
    ? ('Only $stock left', c.pending)
    : ('In stock', c.completed);

class StockBadge extends StatelessWidget {
  const StockBadge(this.stock, {super.key, this.height = 22});
  final int stock;
  final double height;
  @override
  Widget build(BuildContext context) {
    final (l, t) = stockInfo(context.c, stock);
    return PBadge(l, t, height: height);
  }
}

/// Round icon well used across empty states and success screens.
class Well extends StatelessWidget {
  const Well(this.icon, {super.key, this.size = 72, this.iconSize, this.bg, this.fg, this.shape = BoxShape.circle, this.radius});
  final IconData icon;
  final double size;
  final double? iconSize, radius;
  final Color? bg, fg;
  final BoxShape shape;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg ?? c.surface2, shape: shape, borderRadius: radius == null ? null : BorderRadius.circular(radius!)),
      alignment: Alignment.center,
      child: Icon(icon, size: iconSize ?? size * .44, color: fg ?? c.fg2),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body, this.action, this.onAction, this.big = false, this.outlineAction = false, this.padding});
  final IconData icon;
  final String title, body;
  final String? action;
  final VoidCallback? onAction;
  final bool big, outlineAction;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: padding ?? EdgeInsets.symmetric(horizontal: 32, vertical: big ? 80 : 56),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Well(icon, size: big ? 88 : 72),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: (big ? T.titleMd : T.titleSm).copyWith(color: c.fg1),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: T.bodyMd.copyWith(color: c.fg2),
          ),
          if (action != null) ...[
            SizedBox(height: big ? 24 : 20),
            Btn(action!, onTap: onAction, height: 48, expand: false, padding: 24, kind: outlineAction ? BtnKind.outline : BtnKind.primary, glow: false),
          ],
        ],
      ),
    );
  }
}

/// Error with a retry button: what happened, and what to do.
class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => EmptyState(icon: L.wifiOff, title: 'Couldn\'t load this', body: '$error', action: 'Retry', onAction: onRetry);
}

class Loading extends StatelessWidget {
  const Loading({super.key, this.padding = 64});
  final double padding;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(padding),
    child: Center(
      child: SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 3, color: context.c.primary)),
    ),
  );
}

enum BannerKind { error, info, pending, success }

class AlertBanner extends StatelessWidget {
  const AlertBanner(this.text, {super.key, this.kind = BannerKind.error, this.action, this.onAction, this.icon});
  final String text;
  final BannerKind kind;
  final String? action;
  final VoidCallback? onAction;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg, ic, textColor) = switch (kind) {
      BannerKind.error => (c.errorContainer, c.error, L.circleAlert, c.error),
      BannerKind.info => (c.infoContainer, c.info, L.check, c.fg1),
      BannerKind.pending => (c.pending.bg, c.pending.fg, L.mail, c.fg1),
      BannerKind.success => (c.successContainer, c.success, L.shieldCheck, c.fg1),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(12, action != null ? 4 : 12, action != null ? 4 : 12, action != null ? 4 : 12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(R.lg)),
        child: Row(
          crossAxisAlignment: action != null ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            Icon(icon ?? ic, size: 18, color: fg),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: (kind == BannerKind.success ? T.bodySm : T.bodyMd).copyWith(color: textColor)),
            ),
            if (action != null) LinkBtn(action!, onTap: onAction, color: fg, underline: true, height: 40),
          ],
        ),
      ),
    );
  }
}

/// Radio dot used by plan pickers and filter rows.
class RadioDot extends StatelessWidget {
  const RadioDot({super.key, required this.selected});
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnimatedContainer(
      duration: Motion.short,
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? c.primary : c.borderStrong, width: 2),
      ),
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: Motion.short,
        width: 10,
        height: 10,
        decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? c.primary : Colors.transparent),
      ),
    );
  }
}

class CheckRow extends StatelessWidget {
  const CheckRow({super.key, required this.checked, required this.onTap, required this.child});
  final bool checked;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      checked: checked,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(R.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              AnimatedContainer(
                duration: Motion.short,
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: checked ? c.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: checked ? c.primary : c.borderStrong, width: 2),
                ),
                child: checked ? Icon(L.check, size: 14, color: c.onPrimary) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DefaultTextStyle(
                  style: T.bodyMd.copyWith(color: c.fg2),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Filter / sort chip ("selChip" in the prototype).
class PChip extends StatelessWidget {
  const PChip(this.label, {super.key, required this.selected, required this.onTap, this.height = 36, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double height;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      selected: selected,
      button: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.short,
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? c.primaryContainer : c.surface,
            borderRadius: BorderRadius.circular(R.full),
            border: Border.all(color: selected ? Colors.transparent : c.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: selected ? c.onPrimaryContainer : c.fg2), const SizedBox(width: 8)],
              Text(label, style: T.labelLg.copyWith(color: selected ? c.onPrimaryContainer : c.fg1)),
            ],
          ),
        ),
      ),
    );
  }
}

class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.children, this.padding = const EdgeInsets.symmetric(horizontal: 16)});
  final List<Widget> children;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: padding,
    child: Row(
      children: [
        for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(width: 8), w],
      ],
    ),
  );
}

/// Segmented radio group (theme picker, priority, tabs).
class Segmented<V> extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.value, required this.onChanged, this.height = 48, this.labels, this.icons, this.onSurface = false});
  final List<V> options;
  final V value;
  final ValueChanged<V> onChanged;
  final double height;
  final Map<V, String>? labels;
  final Map<V, IconData>? icons;
  final bool onSurface;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: onSurface ? c.surface3 : c.surface2, borderRadius: BorderRadius.circular(R.lg)),
      child: Row(
        children: [
          for (final (i, o) in options.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                selected: o == value,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(o),
                  child: AnimatedContainer(
                    duration: Motion.short,
                    decoration: BoxDecoration(color: o == value ? c.surface : Colors.transparent, borderRadius: BorderRadius.circular(R.md), boxShadow: o == value ? Shadows.s1 : null),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icons?[o] != null) ...[Icon(icons![o], size: 16, color: o == value ? c.fg1 : c.fg2), const SizedBox(width: 6)],
                        Flexible(
                          child: Text(
                            labels?[o] ?? '$o',
                            overflow: TextOverflow.ellipsis,
                            style: T.labelLg.copyWith(color: o == value ? c.fg1 : c.fg2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Expanding FAQ rows inside one card.
class FaqList extends StatefulWidget {
  const FaqList({super.key, required this.items, this.initiallyOpen = 0});
  final List<Faq> items;
  final int initiallyOpen;
  @override
  State<FaqList> createState() => _FaqListState();
}

class _FaqListState extends State<FaqList> {
  late int open = widget.initiallyOpen;
  @override
  void didUpdateWidget(FaqList old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length) open = -1;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, f) in widget.items.indexed)
            Container(
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    expanded: open == i,
                    button: true,
                    child: InkWell(
                      onTap: () => setState(() => open = open == i ? -1 : i),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(f.question, style: T.titleSm.copyWith(color: c.fg1)),
                              ),
                              const SizedBox(width: 12),
                              AnimatedRotation(
                                turns: open == i ? .5 : 0,
                                duration: Motion.medium,
                                child: Icon(L.chevronDown, size: 20, color: c.fg2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: Motion.medium,
                    curve: Motion.standard,
                    child: open == i
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Text(f.answer, style: T.bodyMd.copyWith(color: c.fg2)),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Sticky bottom action bar (surface + top border + soft upward shadow).
class StickyBar extends StatelessWidget {
  const StickyBar({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 12)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
        boxShadow: Shadows.stickyBar,
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Spinner shown inside primary buttons and over avatars.
class Spinner extends StatelessWidget {
  const Spinner({super.key, this.size = 18, this.color, this.width = 2});
  final double size, width;
  final Color? color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CircularProgressIndicator(strokeWidth: width, color: color ?? context.c.primary),
  );
}

// ---------------------------------------------------------------- Snackbar, sheets, dialogs

void snack(BuildContext context, String text, {String? action, VoidCallback? onAction, double? bottom}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.neutral900,
      elevation: 0,
      margin: EdgeInsets.fromLTRB(16, 0, 16, bottom ?? 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md)),
      duration: const Duration(seconds: 4),
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      content: SizedBox(
        height: 40,
        child: Row(
          children: [
            Expanded(
              child: Text(text, style: T.bodyMd.copyWith(color: Palette.neutral50)),
            ),
            if (action != null)
              TextButton(
                onPressed: () {
                  m.hideCurrentSnackBar();
                  onAction?.call();
                },
                style: TextButton.styleFrom(foregroundColor: Palette.amber400, textStyle: T.labelLg, minimumSize: const Size(48, 40)),
                child: Text(action),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Bottom sheet: drag handle, optional title + close, max 88% height.
Future<V?> showPSheet<V>(BuildContext context, {String? title, required Widget Function(BuildContext) builder, bool scrollable = true}) {
  final c = context.c;
  return showModalBottomSheet<V>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.surface,
    barrierColor: c.scrim,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.xxl))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 4),
              width: 32,
              height: 4,
              decoration: BoxDecoration(color: ctx.c.borderStrong, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(left: 20, right: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title, style: T.titleMd.copyWith(color: ctx.c.fg1)),
                  ),
                  IconBtn(L.x, label: 'Close', size: 20, color: ctx.c.fg2, onTap: () => Navigator.pop(ctx)),
                ],
              ),
            ),
          Flexible(child: builder(ctx)),
        ],
      ),
    ),
  );
}

/// Centered dialog (wrong portal, log out, confirmations).
Future<bool> showPDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String body,
  required String okLabel,
  bool danger = false,
  Tone? tone,
  String cancelLabel = 'Cancel',
}) async {
  final r = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: context.c.scrim,
    transitionDuration: Motion.medium,
    transitionBuilder: (ctx, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(
        scale: Tween(begin: .9, end: 1.0).animate(CurvedAnimation(parent: a, curve: Motion.emphasized)),
        child: child,
      ),
    ),
    pageBuilder: (ctx, _, _) {
      final c = ctx.c;
      final t = tone ?? (danger ? Tone(c.error, c.errorContainer) : Tone(c.onPrimaryContainer, c.primaryContainer));
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Material(
            color: c.surface,
            borderRadius: BorderRadius.circular(R.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 312),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Well(icon, size: 48, iconSize: 22, bg: t.bg, fg: t.fg),
                    const SizedBox(height: 12),
                    Text(title, style: T.headlineSm.copyWith(fontSize: 22, color: c.fg1)),
                    const SizedBox(height: 12),
                    Text(body, style: T.bodyMd.copyWith(color: c.fg2)),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Btn(cancelLabel, kind: BtnKind.text, height: 44, expand: false, padding: 16, radius: R.full, onTap: () => Navigator.pop(ctx, false)),
                        const SizedBox(width: 8),
                        Btn(okLabel, kind: danger ? BtnKind.danger : BtnKind.primary, height: 44, expand: false, padding: 18, radius: R.full, glow: false, onTap: () => Navigator.pop(ctx, true)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  return r ?? false;
}

/// Row inside a menu card (Account, Settings, About).
class MenuRow extends StatelessWidget {
  const MenuRow({super.key, required this.icon, required this.label, this.onTap, this.badge, this.trailing, this.first = false, this.trailingIcon = L.chevronRight});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final String? badge;
  final Widget? trailing;
  final bool first;
  final IconData? trailingIcon;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: c.border)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: c.fg2),
            const SizedBox(width: 14),
            Expanded(
              child: Text(label, style: T.bodyLg.copyWith(color: c.fg1)),
            ),
            if (badge != null && badge!.isNotEmpty) ...[Text(badge!, style: T.labelMd.copyWith(color: c.fg2)), const SizedBox(width: 8)],
            ?trailing,
            if (trailingIcon != null && trailing == null) Icon(trailingIcon, size: 18, color: c.fg3),
          ],
        ),
      ),
    );
  }
}

/// Section header row with an optional "See all".
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction, this.style, this.padding = const EdgeInsets.only(left: 16, right: 4)});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final TextStyle? style;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: (style ?? T.titleMd).copyWith(color: c.fg1)),
          ),
          if (action != null) LinkBtn(action!, onTap: onAction, height: 40),
        ],
      ),
    );
  }
}

/// Five stars (filled up to [n]).
class Stars extends StatelessWidget {
  const Stars(this.n, {super.key, this.size = 12});
  final int n;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: '$n out of 5 stars',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 5; i++)
            Padding(
              padding: const EdgeInsets.only(right: 1),
              child: Icon(i < n ? Icons.star_rounded : Icons.star_outline_rounded, size: size + 2, color: c.primary),
            ),
        ],
      ),
    );
  }
}

/// Avatar with initials.
class Initials extends StatelessWidget {
  const Initials(this.text, {super.key, this.size = 32, this.bg, this.fg, this.style});
  final String text;
  final double size;
  final Color? bg, fg;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg ?? c.surface2, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(text, style: (style ?? T.labelMd).copyWith(color: fg ?? c.fg1)),
    );
  }
}

/// Dots indicator for carousels.
class Dots extends StatelessWidget {
  const Dots({super.key, required this.count, required this.index, this.active, this.inactive, this.activeWidth = 18, this.outline = false});
  final int count, index;
  final Color? active, inactive;
  final double activeWidth;
  final bool outline;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          AnimatedContainer(
            duration: Motion.medium,
            curve: Motion.standard,
            width: i == index ? activeWidth : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == index ? (active ?? c.primary) : (inactive ?? c.surface3),
              borderRadius: BorderRadius.circular(3),
              boxShadow: outline ? const [BoxShadow(color: Color(0x66FFFFFF), spreadRadius: 1)] : null,
            ),
          ),
        ],
      ],
    );
  }
}
