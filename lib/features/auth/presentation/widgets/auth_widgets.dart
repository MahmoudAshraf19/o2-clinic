import 'package:flutter/material.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';

/// اختيار نص حسب اللغة (ar / en / he).
String authT(BuildContext c, String ar, String en, String he) {
  final lang = Localizations.localeOf(c).languageCode;
  return lang == 'ar' ? ar : (lang == 'he' ? he : en);
}

// ============================================================================
// Backdrop: soft brand tint at the top (no blur)
// ============================================================================

class AuthBackdrop extends StatelessWidget {
  final Widget child;
  const AuthBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 320,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.brandBlue.withValues(alpha: isDark ? 0.20 : 0.09),
                  AppColors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

// ============================================================================
// Entry animation
// ============================================================================

class AuthEntry extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const AuthEntry({super.key, required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}

// ============================================================================
// Text field
// ============================================================================

class AuthTextField extends StatefulWidget {
  final TextEditingController controller;
  final String? label;
  final String? hint;
  final IconData? icon;
  final bool obscure;
  final Widget? suffix;
  final Widget? prefix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final bool readOnly;
  final int maxLines;
  final Iterable<String>? autofillHints;

  const AuthTextField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.icon,
    this.obscure = false,
    this.suffix,
    this.prefix,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.errorText,
    this.readOnly = false,
    this.maxLines = 1,
    this.autofillHints,
  });

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  late final FocusNode _focus = FocusNode()..addListener(_onFocus);

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final locked = widget.readOnly;
    final hasError = (widget.errorText ?? '').isNotEmpty;
    final focused = _focus.hasFocus && !locked;
    final muted = AppColors.textSecondaryOf(context);
    final multiline = widget.maxLines > 1 && !widget.obscure;

    final borderColor = hasError
        ? AppColors.red
        : (focused ? AppColors.brandBlue : AppColors.borderOf(context));
    final fill = locked
        ? (isDark
              ? AppColors.white.withValues(alpha: 0.03)
              : const Color(0xFFF1F4F4))
        : (isDark
              ? AppColors.white.withValues(alpha: 0.06)
              : AppColors.colorFFF8FAFA);

    const none = InputBorder.none;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              widget.label!,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
          ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: (focused || hasError) ? 1.6 : 1,
            ),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: AppColors.brandBlue.withValues(alpha: 0.12),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            crossAxisAlignment:
                multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              if (widget.prefix != null) widget.prefix!,
              if (widget.icon != null)
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: 14,
                    top: multiline ? 17 : 0,
                  ),
                  child: Icon(
                    widget.icon,
                    size: 20,
                    color: focused ? AppColors.brandBlue : muted,
                  ),
                ),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  obscureText: widget.obscure,
                  readOnly: locked,
                  enableInteractiveSelection: !locked,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  onSubmitted: widget.onSubmitted,
                  autofillHints: widget.autofillHints,
                  maxLines: widget.obscure ? 1 : widget.maxLines,
                  cursorColor: AppColors.brandBlue,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: locked ? muted : AppColors.textPrimaryOf(context),
                  ),
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    hintStyle: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: muted.withValues(alpha: 0.6),
                    ),
                    filled: false,
                    isDense: true,
                    border: none,
                    enabledBorder: none,
                    focusedBorder: none,
                    disabledBorder: none,
                    errorBorder: none,
                    focusedErrorBorder: none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 17,
                    ),
                  ),
                ),
              ),
              if (widget.suffix != null)
                widget.suffix!
              else if (locked)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 14),
                  child: Icon(Icons.lock_outline_rounded, size: 18, color: muted),
                ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          child: hasError
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(top: 6, start: 4),
                  child: Text(
                    widget.errorText!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.red,
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// زر إظهار/إخفاء كلمة المرور.
class AuthVisibilityToggle extends StatelessWidget {
  final bool visible;
  final VoidCallback onTap;
  const AuthVisibilityToggle({super.key, required this.visible, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      splashRadius: 20,
      onPressed: onTap,
      icon: Icon(
        visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        size: 21,
        color: AppColors.textSecondaryOf(context),
      ),
    );
  }
}

// ============================================================================
// Buttons
// ============================================================================

class AuthPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool showArrow;

  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.showArrow = true,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: enabled ? onPressed : null,
        child: Ink(
          height: 56,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: enabled || isLoading
                  ? const [AppColors.brandBlue, AppColors.primaryDark]
                  : [
                      AppColors.brandBlue.withValues(alpha: 0.45),
                      AppColors.primaryDark.withValues(alpha: 0.45),
                    ],
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.brandBlue.withValues(alpha: enabled ? 0.28 : 0),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Center(
            child: isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: AppColors.white,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (showArrow) ...[
                        const SizedBox(width: 8),
                        // يتعكس تلقائياً في RTL
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 19,
                          color: AppColors.white,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class AuthOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const AuthOutlineButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: Ink(
          height: 52,
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.white.withValues(alpha: 0.04)
                : AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderOf(context)),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.white : AppColors.brandBlue,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// Misc
// ============================================================================

class AuthDivider extends StatelessWidget {
  final String label;
  const AuthDivider({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Divider(color: AppColors.borderOf(context), height: 1),
    );
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
        ),
        line,
      ],
    );
  }
}

class AuthSectionTitle extends StatelessWidget {
  final String text;
  const AuthSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
            color: AppColors.primaryAccentOf(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Divider(color: AppColors.borderOf(context), height: 1)),
      ],
    );
  }
}

class AuthBanner extends StatelessWidget {
  final String text;
  final bool isError;
  final bool isInfo;
  const AuthBanner({
    super.key,
    required this.text,
    this.isError = false,
    this.isInfo = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isError
        ? AppColors.red
        : (isInfo ? AppColors.brandBlue : AppColors.green);
    final icon = isError
        ? Icons.error_outline_rounded
        : (isInfo ? Icons.lock_outline_rounded : Icons.check_circle_outline_rounded);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// مؤشر قوة كلمة المرور (يتحدث مع الكتابة).
class AuthPasswordStrength extends StatelessWidget {
  final TextEditingController controller;
  const AuthPasswordStrength({super.key, required this.controller});

  int _score(String p) {
    var s = 0;
    if (p.length >= 8) s++;
    if (RegExp(r'[a-z]').hasMatch(p) && RegExp(r'[A-Z]').hasMatch(p)) s++;
    if (RegExp(r'\d').hasMatch(p)) s++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) s++;
    return s;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final p = value.text;
        if (p.isEmpty) return const SizedBox.shrink();

        final score = _score(p);
        final level = score <= 1 ? 0 : (score == 2 ? 1 : 2);
        final colors = [AppColors.red, const Color(0xFFF59E0B), AppColors.green];
        final labels = [
          authT(context, 'ضعيفة', 'Weak', 'חלשה'),
          authT(context, 'متوسطة', 'Medium', 'בינונית'),
          authT(context, 'قوية', 'Strong', 'חזקה'),
        ];
        final color = colors[level];

        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: List.generate(4, (i) {
                    final active = i < (score == 0 ? 1 : score);
                    return Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 4,
                        margin: EdgeInsetsDirectional.only(end: i == 3 ? 0 : 5),
                        decoration: BoxDecoration(
                          color: active ? color : AppColors.borderOf(context),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                labels[level],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AuthSegmented<T> extends StatelessWidget {
  final List<({T value, String label})> options;
  final T selected;
  final ValueChanged<T> onChanged;

  const AuthSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 56,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.white.withValues(alpha: 0.06)
            : AppColors.colorFFF8FAFA,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: options.map((o) {
          final isSel = o.value == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(o.value),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSel ? AppColors.brandBlue : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  o.label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: isSel
                        ? AppColors.white
                        : AppColors.textSecondaryOf(context),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
