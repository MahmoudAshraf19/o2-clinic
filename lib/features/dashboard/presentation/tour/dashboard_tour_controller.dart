import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/navigation/controllers/navigation_controller.dart';
import '../controllers/dashboard_controller.dart';
import '../controllers/home_feed_controller.dart';
import 'dashboard_tour_overlay.dart';
import 'dashboard_tour_storage.dart';
import 'dashboard_tour_targets.dart';

/// Lifecycle-safe coordinator for the First-Launch Home Dashboard Tour.
///
/// Prevents duplicate overlays across widget rebuilds, tab switches,
/// and app lifecycle changes.
class DashboardTourController {
  DashboardTourController._();

  static final DashboardTourController instance = DashboardTourController._();

  OverlayEntry? _activeEntry;
  bool _starting = false;
  String? _checkedScopeThisRun;

  bool get isShowing => _activeEntry != null;

  /// Checks persistence and launches the tour once when the Home Dashboard
  /// is active, settled, and no blocking dialog (like ConsentGate) is open.
  Future<void> maybeStartTour(BuildContext context) async {
    if (_starting || _activeEntry != null) return;
    if (!context.mounted) return;

    // Must be on Home tab (index 0)
    if (Get.isRegistered<NavigationController>() &&
        Get.find<NavigationController>().currentIndex.value != 0) {
      return;
    }

    // Do not interrupt open dialogs (e.g. ConsentGateDialog)
    if (Get.isDialogOpen == true || Get.isBottomSheetOpen == true) {
      return;
    }

    final uid = DashboardTourStorage.currentUid();
    final scope = DashboardTourStorage.scopeKey(uid);
    if (_checkedScopeThisRun == scope) return;

    _starting = true;
    try {
      final completed = await DashboardTourStorage.hasCompleted(uid: uid);
      _checkedScopeThisRun = scope;
      if (completed || !context.mounted) return;

      // Wait until initial dashboard loading settles (bounded, non-blocking).
      await _waitForDashboardReady();
      if (!context.mounted) return;

      // Re-verify tab & dialog state after async awaits.
      if (Get.isRegistered<NavigationController>() &&
          Get.find<NavigationController>().currentIndex.value != 0) {
        return;
      }
      if (Get.isDialogOpen == true || Get.isBottomSheetOpen == true) {
        return;
      }

      await WidgetsBinding.instance.endOfFrame;
      if (!context.mounted) return;

      _showOverlay(context, uid: uid);
    } finally {
      _starting = false;
    }
  }

  /// Manually replays the tour (e.g. from Settings -> Replay App Tour).
  Future<void> replayTour([BuildContext? context]) async {
    dismissIfShowing();
    final uid = DashboardTourStorage.currentUid();
    await DashboardTourStorage.reset(uid: uid);
    _checkedScopeThisRun = null;

    if (Get.isRegistered<NavigationController>()) {
      Get.find<NavigationController>().changeTab(0);
    }

    // Allow Settings route pop transition and Home tab switch to settle.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    await WidgetsBinding.instance.endOfFrame;

    final targetCtx = (context != null && context.mounted)
        ? context
        : (DashboardTourTargets.overviewServicesKey.currentContext ??
            DashboardTourTargets.bookButtonKey.currentContext ??
            Get.overlayContext ??
            Get.context);
    if (targetCtx == null || !targetCtx.mounted) return;

    _showOverlay(targetCtx, uid: uid);
  }

  Future<void> _waitForDashboardReady() async {
    for (var i = 0; i < 15; i++) {
      final dashLoading = Get.isRegistered<DashboardController>() &&
          Get.find<DashboardController>().isLoading.value;
      final feedLoading = Get.isRegistered<HomeFeedController>() &&
          Get.find<HomeFeedController>().appointmentLoading.value;
      if (!dashLoading && !feedLoading) break;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  void _showOverlay(BuildContext context, {String? uid}) {
    if (_activeEntry != null) return;
    final steps = DashboardTourTargets.resolveActiveSteps(context);
    if (steps.isEmpty) return;

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayCtx) => DashboardTourOverlay(
        steps: steps,
        onFinish: () => _closeOverlay(entry, uid: uid),
        onSkip: () => _closeOverlay(entry, uid: uid),
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
  }

  Future<void> _closeOverlay(OverlayEntry entry, {String? uid}) async {
    if (_activeEntry == entry) {
      _activeEntry = null;
    }
    entry.remove();
    await DashboardTourStorage.markCompleted(uid: uid);
  }

  /// Cleans up any active overlay on dispose/logout.
  void dismissIfShowing() {
    _activeEntry?.remove();
    _activeEntry = null;
  }
}
