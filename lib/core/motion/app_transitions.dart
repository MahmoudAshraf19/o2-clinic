import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'app_motion.dart';

/// Semantic transition types for contextual navigation across O2 Clinic.
enum O2TransitionType {
  /// Subtle fade + gentle scale (0.93 -> 1.0) with outgoing fade-out.
  /// Ideal for top-level switches, lists, settings, and general screens.
  fadeThrough,

  /// Emphasized fade + subtle scale (0.94 -> 1.0).
  /// Ideal for detail screens, search, and card-triggered navigation.
  fadeScale,

  /// Directional RTL-aware subtle horizontal drift (22px) + fade.
  /// Ideal for sequential multi-step flows (Booking steps, Auth steps).
  sharedAxisHorizontal,

  /// Vertical subtle rise (28px) + fade.
  /// Ideal for modal/overlay pages, chat rooms, filters, and forms.
  sharedAxisVertical,

  /// Clean surface fade + minimal scale (0.97 -> 1.0) that lets Hero elements
  /// fly unobstructed without fighting a lateral slide.
  heroSurface,
}

/// Material 3 Fade-Through transition for GetX routes.
class O2FadeThroughTransition extends CustomTransition {
  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AppMotion.reduceMotion(context)) {
      return child;
    }

    final incomingFade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.18, 1.0, curve: AppMotion.emphasizedDecelerate),
      reverseCurve: const Interval(0.0, 0.7, curve: AppMotion.emphasizedAccelerate),
    );
    final incomingScale = Tween<double>(
      begin: AppMotion.fadeThroughScaleStart,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: animation,
        curve: AppMotion.emphasizedDecelerate,
      ),
    );

    final outgoingFade = Tween<double>(begin: 1.0, end: 0.92).animate(
      CurvedAnimation(
        parent: secondaryAnimation,
        curve: AppMotion.emphasizedAccelerate,
      ),
    );

    return FadeTransition(
      opacity: outgoingFade,
      child: FadeTransition(
        opacity: incomingFade,
        child: ScaleTransition(
          scale: incomingScale,
          child: child,
        ),
      ),
    );
  }
}

/// Emphasized Fade + Subtle Scale transition for card/detail/search destinations.
class O2FadeScaleTransition extends CustomTransition {
  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AppMotion.reduceMotion(context)) {
      return child;
    }

    final fade = CurvedAnimation(
      parent: animation,
      curve: AppMotion.emphasizedDecelerate,
      reverseCurve: AppMotion.emphasizedAccelerate,
    );
    final scale = Tween<double>(
      begin: AppMotion.fadeScaleStart,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: animation,
        curve: curve ?? AppMotion.emphasizedCurve,
      ),
    );

    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(
        scale: scale,
        alignment: alignment ?? Alignment.center,
        child: child,
      ),
    );
  }
}

/// Clean backdrop transition optimized for routes with active [Hero] flights.
class O2HeroSurfaceTransition extends CustomTransition {
  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AppMotion.reduceMotion(context)) {
      return child;
    }

    final fade = CurvedAnimation(
      parent: animation,
      curve: AppMotion.emphasizedDecelerate,
      reverseCurve: AppMotion.emphasizedAccelerate,
    );
    final scale = Tween<double>(
      begin: AppMotion.heroSurfaceScaleStart,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: animation,
        curve: AppMotion.emphasizedDecelerate,
      ),
    );

    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(
        scale: scale,
        child: child,
      ),
    );
  }
}

/// Contextual Shared-Axis transition (RTL-aware horizontal or vertical).
class O2SharedAxisTransition extends CustomTransition {
  final Axis axis;

  O2SharedAxisTransition({this.axis = Axis.horizontal});

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AppMotion.reduceMotion(context)) {
      return child;
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final dirSign = axis == Axis.horizontal ? (isRtl ? -1.0 : 1.0) : 1.0;
    final distance = axis == Axis.horizontal
        ? AppMotion.sharedAxisOffset
        : AppMotion.modalVerticalOffset;

    final incomingFade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.15, 1.0, curve: AppMotion.emphasizedDecelerate),
      reverseCurve: const Interval(0.0, 0.75, curve: AppMotion.emphasizedAccelerate),
    );

    final incomingOffset = Tween<Offset>(
      begin: axis == Axis.horizontal
          ? Offset(distance * dirSign, 0)
          : Offset(0, distance),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: animation,
        curve: curve ?? AppMotion.emphasizedCurve,
      ),
    );

    final outgoingOffset = Tween<Offset>(
      begin: Offset.zero,
      end: axis == Axis.horizontal
          ? Offset(-distance * 0.45 * dirSign, 0)
          : Offset(0, -distance * 0.35),
    ).animate(
      CurvedAnimation(
        parent: secondaryAnimation,
        curve: AppMotion.emphasizedCurve,
      ),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      builder: (context, childWidget) {
        return Transform.translate(
          offset: outgoingOffset.value + incomingOffset.value,
          child: FadeTransition(
            opacity: incomingFade,
            child: childWidget,
          ),
        );
      },
      child: child,
    );
  }
}

/// Centralized navigation & transition helper for GetX + Flutter routes.
class O2Nav {
  O2Nav._();

  static CustomTransition customTransitionFor(O2TransitionType type) {
    switch (type) {
      case O2TransitionType.fadeThrough:
        return O2FadeThroughTransition();
      case O2TransitionType.fadeScale:
        return O2FadeScaleTransition();
      case O2TransitionType.sharedAxisHorizontal:
        return O2SharedAxisTransition(axis: Axis.horizontal);
      case O2TransitionType.sharedAxisVertical:
        return O2SharedAxisTransition(axis: Axis.vertical);
      case O2TransitionType.heroSurface:
        return O2HeroSurfaceTransition();
    }
  }

  static Duration defaultDurationFor(O2TransitionType type) {
    switch (type) {
      case O2TransitionType.fadeThrough:
        return AppMotion.normal;
      case O2TransitionType.fadeScale:
        return AppMotion.emphasized;
      case O2TransitionType.sharedAxisHorizontal:
        return AppMotion.normal;
      case O2TransitionType.sharedAxisVertical:
        return AppMotion.emphasized;
      case O2TransitionType.heroSurface:
        return AppMotion.hero;
    }
  }

  static GetPageRoute<T> buildRoute<T>({
    required Widget Function() page,
    O2TransitionType type = O2TransitionType.fadeScale,
    dynamic arguments,
    Bindings? binding,
    Duration? duration,
    bool fullscreenDialog = false,
    String? routeName,
  }) {
    final resolvedDuration = Get.context != null
        ? AppMotion.resolveDuration(
            Get.context!,
            duration ?? defaultDurationFor(type),
          )
        : (duration ?? defaultDurationFor(type));

    return GetPageRoute<T>(
      page: page,
      settings: RouteSettings(
        name: routeName ?? '/o2_${page.runtimeType}',
        arguments: arguments,
      ),
      binding: binding,
      customTransition: customTransitionFor(type),
      transitionDuration: resolvedDuration,
      curve: AppMotion.emphasizedCurve,
      fullscreenDialog: fullscreenDialog,
      popGesture: !fullscreenDialog,
      opaque: true,
    );
  }

  /// Navigate to [page] using a contextual modern transition.
  static Future<T?>? to<T>(
    Widget Function() page, {
    O2TransitionType type = O2TransitionType.fadeScale,
    dynamic arguments,
    Bindings? binding,
    Duration? duration,
    bool fullscreenDialog = false,
    String? routeName,
  }) {
    final navState = Get.key.currentState;
    if (navState == null) {
      return Get.to<T>(
        page,
        arguments: arguments,
        binding: binding,
        transition: Transition.fadeIn,
        duration: duration ?? defaultDurationFor(type),
        fullscreenDialog: fullscreenDialog,
      );
    }
    return navState.push<T>(
      buildRoute<T>(
        page: page,
        type: type,
        arguments: arguments,
        binding: binding,
        duration: duration,
        fullscreenDialog: fullscreenDialog,
        routeName: routeName,
      ),
    );
  }

  /// Replace current route with [page] using a contextual modern transition.
  static Future<T?>? off<T>(
    Widget Function() page, {
    O2TransitionType type = O2TransitionType.fadeThrough,
    dynamic arguments,
    Bindings? binding,
    Duration? duration,
    String? routeName,
  }) {
    final navState = Get.key.currentState;
    if (navState == null) {
      return Get.off<T>(
        page,
        arguments: arguments,
        binding: binding,
        transition: Transition.fadeIn,
        duration: duration ?? defaultDurationFor(type),
      );
    }
    return navState.pushReplacement<T, dynamic>(
      buildRoute<T>(
        page: page,
        type: type,
        arguments: arguments,
        binding: binding,
        duration: duration,
        routeName: routeName,
      ),
    );
  }

  /// Clear stack and push [page] using a contextual modern transition.
  static Future<T?>? offAll<T>(
    Widget Function() page, {
    O2TransitionType type = O2TransitionType.fadeThrough,
    dynamic arguments,
    Bindings? binding,
    Duration? duration,
    String? routeName,
  }) {
    final navState = Get.key.currentState;
    if (navState == null) {
      return Get.offAll<T>(
        page,
        arguments: arguments,
        binding: binding,
        transition: Transition.fadeIn,
        duration: duration ?? defaultDurationFor(type),
      );
    }
    return navState.pushAndRemoveUntil<T>(
      buildRoute<T>(
        page: page,
        type: type,
        arguments: arguments,
        binding: binding,
        duration: duration,
        routeName: routeName,
      ),
      (route) => false,
    );
  }
}
