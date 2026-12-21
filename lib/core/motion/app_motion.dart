import 'dart:async';
import 'package:flutter/material.dart';

/// Centralized motion tokens, reduced-motion utilities, Hero tag scoping,
/// and subtle staggered entrance widgets for O2 Clinic.
class AppMotion {
  AppMotion._();

  // Durations
  static const Duration micro = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration emphasized = Duration(milliseconds: 320);
  static const Duration hero = Duration(milliseconds: 340);
  static const Duration slow = Duration(milliseconds: 400);
  static const Duration staggerStep = Duration(milliseconds: 28);

  // Curves (Material 3 inspired)
  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasizedCurve = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve emphasizedDecelerate = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);
  static const Curve gentle = Curves.easeInOutCubic;

  // Motion distances & scales
  static const double fadeScaleStart = 0.94;
  static const double fadeThroughScaleStart = 0.93;
  static const double heroSurfaceScaleStart = 0.97;
  static const double sharedAxisOffset = 22.0;
  static const double modalVerticalOffset = 28.0;

  /// Returns true when the OS or user accessibility settings request reduced motion.
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// Resolves [duration] to [Duration.zero] when reduced motion is active.
  static Duration resolveDuration(BuildContext context, Duration duration) {
    return reduceMotion(context) ? Duration.zero : duration;
  }
}

/// Collision-free, scope-aware Hero tag generators.
///
/// Because [NavigationShell] keeps all 5 tabs alive in an [IndexedStack],
/// the same entity (e.g. a doctor) can be mounted in multiple tabs at once.
/// Scoping tags by origin surface prevents duplicate Hero tag assertions while
/// keeping smooth Hero flights from every entry point.
class O2HeroTags {
  O2HeroTags._();

  static String doctorAvatar(String doctorId, {String scope = 'default'}) =>
      'o2_hero_doctor_avatar_${scope}_$doctorId';

  static String serviceTile(String serviceKey, {String scope = 'default'}) =>
      'o2_hero_service_tile_${scope}_$serviceKey';

  static String radiologyService(String serviceId, {String scope = 'default'}) =>
      'o2_hero_radiology_${scope}_$serviceId';

  static String cosmeticService(String serviceId, {String scope = 'default'}) =>
      'o2_hero_cosmetic_${scope}_$serviceId';

  static String medicalDevice(String deviceId, {String scope = 'default'}) =>
      'o2_hero_device_${scope}_$deviceId';

  static String bookingCard(String bookingId, {String scope = 'default'}) =>
      'o2_hero_booking_${scope}_$bookingId';

  static String chatAvatar(String chatId, {String scope = 'default'}) =>
      'o2_hero_chat_avatar_${scope}_$chatId';
}

/// Subtle, non-blocking staggered entrance animation for destination screen
/// content sections. Respects [AppMotion.reduceMotion].
class O2StaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration delayStep;
  final Duration duration;
  final double verticalOffset;

  const O2StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.delayStep = AppMotion.staggerStep,
    this.duration = AppMotion.normal,
    this.verticalOffset = 14.0,
  });

  @override
  State<O2StaggeredEntrance> createState() => _O2StaggeredEntranceState();
}

class _O2StaggeredEntranceState extends State<O2StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.emphasizedDecelerate,
    );
    _slide = Tween<Offset>(
      begin: Offset(0, widget.verticalOffset),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: AppMotion.emphasizedDecelerate,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (AppMotion.reduceMotion(context)) {
      _controller.value = 1.0;
      return;
    }

    // Cap total stagger delay at 140ms so deep sections never feel sluggish.
    final rawMs = widget.index * widget.delayStep.inMilliseconds;
    final cappedMs = rawMs.clamp(0, 140);
    if (cappedMs == 0) {
      _controller.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: cappedMs), () {
        if (mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduceMotion(context)) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: _slide.value,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Subtle micro-interaction wrapper that gives cards/buttons a gentle tactile
/// scale-down on press without interfering with GestureDetector/InkWell taps.
class O2PressableScale extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  final bool enabled;

  const O2PressableScale({
    super.key,
    required this.child,
    this.pressedScale = 0.975,
    this.enabled = true,
  });

  @override
  State<O2PressableScale> createState() => _O2PressableScaleState();
}

class _O2PressableScaleState extends State<O2PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || AppMotion.reduceMotion(context)) {
      return widget.child;
    }

    return Listener(
      onPointerDown: (_) {
        if (!_pressed) setState(() => _pressed = true);
      },
      onPointerUp: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      onPointerCancel: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: AppMotion.micro,
        curve: AppMotion.standard,
        child: widget.child,
      ),
    );
  }
}
