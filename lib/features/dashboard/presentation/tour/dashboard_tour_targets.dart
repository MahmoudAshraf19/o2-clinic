import 'package:flutter/material.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../core/theme/app_tokens.dart';

class DashboardTourStep {
  const DashboardTourStep({
    required this.id,
    required this.targetKey,
    required this.title,
    required this.description,
    this.borderRadius = AppRadius.lg,
    this.padding = const EdgeInsets.all(6),
    this.isCircle = false,
  });

  final String id;
  final GlobalKey targetKey;
  final String title;
  final String description;
  final double borderRadius;
  final EdgeInsets padding;
  final bool isCircle;
}

/// Per-instance [GlobalKey] bundle so overlapping [NavigationShell] routes
/// during transitions never share the same [GlobalKey].
class DashboardTourKeys {
  DashboardTourKeys();

  final GlobalKey overviewServicesKey = GlobalKey(
    debugLabel: 'tour_overview_services',
  );
  final GlobalKey bookButtonKey = GlobalKey(
    debugLabel: 'tour_book_button',
  );
  final GlobalKey nextAppointmentKey = GlobalKey(
    debugLabel: 'tour_next_appointment',
  );
  final GlobalKey notificationsKey = GlobalKey(
    debugLabel: 'tour_notifications',
  );
  final GlobalKey profileTabKey = GlobalKey(
    debugLabel: 'tour_profile_tab',
  );
  final GlobalKey searchBarKey = GlobalKey(
    debugLabel: 'tour_search_bar',
  );
}

/// Provides the active [DashboardTourKeys] to descendants of [NavigationShell].
class DashboardTourScope extends InheritedWidget {
  const DashboardTourScope({
    super.key,
    required this.keys,
    required super.child,
  });

  final DashboardTourKeys keys;

  static DashboardTourKeys? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<DashboardTourScope>()
        ?.keys;
  }

  @override
  bool updateShouldNotify(DashboardTourScope oldWidget) =>
      keys != oldWidget.keys;
}

/// Registry & step resolver for the Home Dashboard & Navigation tour targets.
class DashboardTourTargets {
  DashboardTourTargets._();

  static DashboardTourKeys? activeKeys;

  static GlobalKey get overviewServicesKey =>
      activeKeys?.overviewServicesKey ?? _fallbackKeys.overviewServicesKey;
  static GlobalKey get bookButtonKey =>
      activeKeys?.bookButtonKey ?? _fallbackKeys.bookButtonKey;
  static GlobalKey get nextAppointmentKey =>
      activeKeys?.nextAppointmentKey ?? _fallbackKeys.nextAppointmentKey;
  static GlobalKey get notificationsKey =>
      activeKeys?.notificationsKey ?? _fallbackKeys.notificationsKey;
  static GlobalKey get profileTabKey =>
      activeKeys?.profileTabKey ?? _fallbackKeys.profileTabKey;
  static GlobalKey get searchBarKey =>
      activeKeys?.searchBarKey ?? _fallbackKeys.searchBarKey;

  static final DashboardTourKeys _fallbackKeys = DashboardTourKeys();

  /// Resolves keys from [DashboardTourScope] if available, avoiding duplicate
  /// GlobalKey conflicts when multiple NavigationShell instances transition.
  static DashboardTourKeys of(BuildContext context) {
    return DashboardTourScope.maybeOf(context) ?? activeKeys ?? _fallbackKeys;
  }

  /// Builds the ordered tour steps, automatically skipping any target that is
  /// currently unmounted or has zero rendered size.
  static List<DashboardTourStep> resolveActiveSteps(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final keys = of(context);

    final candidates = <DashboardTourStep>[
      DashboardTourStep(
        id: 'overview',
        targetKey: keys.overviewServicesKey,
        title: l10n.tourOverviewTitle,
        description: l10n.tourOverviewDesc,
        borderRadius: AppRadius.xl,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      DashboardTourStep(
        id: 'book',
        targetKey: keys.bookButtonKey,
        title: l10n.tourBookTitle,
        description: l10n.tourBookDesc,
        isCircle: true,
        padding: const EdgeInsets.all(6),
      ),
      DashboardTourStep(
        id: 'bookings',
        targetKey: keys.nextAppointmentKey,
        title: l10n.tourMyBookingsTitle,
        description: l10n.tourMyBookingsDesc,
        borderRadius: AppRadius.xl,
        padding: const EdgeInsets.all(4),
      ),
      DashboardTourStep(
        id: 'notifications',
        targetKey: keys.notificationsKey,
        title: l10n.tourNotificationsTitle,
        description: l10n.tourNotificationsDesc,
        isCircle: true,
        padding: const EdgeInsets.all(6),
      ),
      DashboardTourStep(
        id: 'profile',
        targetKey: keys.profileTabKey,
        title: l10n.tourProfileTitle,
        description: l10n.tourProfileDesc,
        borderRadius: AppRadius.md,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      ),
      DashboardTourStep(
        id: 'search',
        targetKey: keys.searchBarKey,
        title: l10n.tourSearchTitle,
        description: l10n.tourSearchDesc,
        borderRadius: AppRadius.xl,
        padding: const EdgeInsets.all(4),
      ),
    ];

    return candidates.where((s) => isTargetVisible(s.targetKey)).toList();
  }

  static bool isTargetVisible(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null || !ctx.mounted) return false;
    final renderObject = ctx.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize || !renderObject.attached) {
      return false;
    }
    return renderObject.size.width > 0 && renderObject.size.height > 0;
  }

  static Rect? targetRect(GlobalKey key, EdgeInsets padding) {
    final ctx = key.currentContext;
    if (ctx == null || !ctx.mounted) return null;
    final box = ctx.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    final offset = box.localToGlobal(Offset.zero);
    return Rect.fromLTWH(
      offset.dx - padding.left,
      offset.dy - padding.top,
      box.size.width + padding.horizontal,
      box.size.height + padding.vertical,
    );
  }
}
