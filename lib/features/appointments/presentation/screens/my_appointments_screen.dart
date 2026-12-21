import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../common/widgets/common_text_field.dart';
import '../../../../common/widgets/common_button.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../booking/data/models/fs_booking_model.dart';
import '../controllers/appointments_controller.dart';
import '../widgets/appointment_card.dart';
import '../widgets/appointment_skeleton.dart';
import '../widgets/appointments_filters_panel.dart';
import '../controllers/appointments_states.dart';
import '../widgets/booking_details_sheet.dart';
import '../widgets/booking_helper.dart';
import '../widgets/next_appointment_card.dart';

class MyAppointmentsScreen extends StatefulWidget {
  const MyAppointmentsScreen({super.key});

  @override
  State<MyAppointmentsScreen> createState() => _MyAppointmentsScreenState();
}

class _MyAppointmentsScreenState extends State<MyAppointmentsScreen> {
  late final AppointmentsController _controller;
  Worker? _openWorker;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(AppointmentsController());

    // Deep link support: opens the details sheet for `showBookingId`.
    _openWorker = ever<BookingModel?>(_controller.bookingToOpen, (booking) {
      if (booking == null) return;
      _controller.bookingToOpen.value = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) BookingDetailsSheet.show(context, booking);
      });
    });
  }

  @override
  void dispose() {
    _openWorker?.dispose();
    super.dispose();
  }

  void _openDetails(BookingModel booking) =>
      BookingDetailsSheet.show(context, booking);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: _controller.user == null
            ? const _StateLayout(child: AppointmentsLoginRequired())
            : Obx(_buildContent),
      ),
    );
  }

  Widget _buildContent() {
    if (_controller.error.value != null && _controller.bookings.isEmpty) {
      return _StateLayout(
        child: AppointmentsErrorState(onRetry: _controller.refreshBookings),
      );
    }

    if (_controller.isLoading.value) {
      return const _StateLayout(
        expandChild: true,
        child: AppointmentsLoadingView(),
      );
    }

    final filtered = _controller.filteredBookings;
    final next = _controller.nextAppointment;
    final hasFilters = _controller.hasActiveFilters;
    final paginated =
        filtered.take(_controller.displayCount.value).toList();
    final items = _buildItems(paginated);
    final canLoadMore = filtered.length > paginated.length;

    return _StateLayout(
      expandChild: true,
      child: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: Theme.of(context).cardColor,
        onRefresh: _controller.refreshBookings,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (next != null && !hasFilters) ...[
                      BkReveal(
                        child: NextAppointmentCard(
                          booking: next,
                          onViewDetails: () => _openDetails(next),
                        ),
                      ),
                      const SizedBox(height: 22),
                    ],
                    _buildSearchRow(context),
                    AppointmentAdvancedFilters(controller: _controller),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: AppointmentStatusChips(controller: _controller),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 14),
                child: _buildSectionTitle(context, filtered.length),
              ),
            ),
            if (items.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
                  child: AppointmentsEmptyState(
                    hasActiveFilters: hasFilters,
                    onClearFilters: _controller.clearFilters,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final item = items[index];
                    if (item is _GroupHeader) {
                      return Padding(
                        padding: EdgeInsets.only(
                          top: index == 0 ? 0 : 10,
                          bottom: 12,
                        ),
                        child: _GroupLabel(label: item.label(context)),
                      );
                    }
                    final booking = item as BookingModel;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AppointmentCard(
                        key: ValueKey(booking.id),
                        booking: booking,
                        onTap: () => _openDetails(booking),
                      ),
                    );
                  }, childCount: items.length),
                ),
              ),
            if (canLoadMore)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 40),
                  child: CommonButton(
                    onPressed: _controller.loadMore,
                    text: bkTr(context, 'عرض المزيد', 'Show more', 'הצג עוד'),
                    type: CommonButtonType.outline,
                    borderColor: AppColors.borderOf(context),
                    foregroundColor: AppColors.primaryAccentOf(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Flattens bookings into list items. When no status filter is applied the
  /// list is split into "Upcoming" and "Past" groups.
  List<Object> _buildItems(List<BookingModel> filtered) {
    if (_controller.statusFilter.value != AppointmentStatusFilter.all) {
      return List<Object>.from(filtered);
    }

    final upcoming = filtered.where(_controller.isUpcoming).toList();
    final past = filtered.where((b) => !_controller.isUpcoming(b)).toList();

    return <Object>[
      if (upcoming.isNotEmpty) ...[
        const _GroupHeader(isUpcoming: true),
        ...upcoming,
      ],
      if (past.isNotEmpty) ...[
        const _GroupHeader(isUpcoming: false),
        ...past,
      ],
    ];
  }

  Widget _buildSearchRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: CommonTextField(
              controller: _controller.searchController,
              hint: AppLocalizations.of(context)!.searchDoctorServiceClinic,
              prefixIcon: Icons.search_rounded,
              type: CommonTextFieldType.search,
              showBorder: false,
              filled: false,
            ),
          ),
        ),
        const SizedBox(width: 12),
        AppointmentFilterButton(controller: _controller),
      ],
    );
  }

  Widget _buildSectionTitle(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context)!;
    final status = _controller.statusFilter.value;
    final title = status == AppointmentStatusFilter.all
        ? l10n.allAppointmentsFilter
        : AppointmentFilterLabels.status(context, status);
    final accent = AppColors.primaryAccentOf(context);

    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Private building blocks
// -----------------------------------------------------------------------------

/// Header + centered state (login required / error / loading).
class _StateLayout extends StatelessWidget {
  final Widget child;
  final bool expandChild;

  const _StateLayout({required this.child, this.expandChild = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        BkHeader(
          title: AppLocalizations.of(context)!.myAppointments,
          icon: Icons.event_note_rounded,
        ),
        Expanded(
          child: expandChild
              ? child
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: child,
                ),
        ),
      ],
    );
  }
}

class _GroupHeader {
  final bool isUpcoming;
  const _GroupHeader({required this.isUpcoming});

  String label(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return isUpcoming
        ? l10n.upcomingAppointmentsFilter
        : l10n.pastAppointmentsFilter;
  }
}

class _GroupLabel extends StatelessWidget {
  final String label;
  const _GroupLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textSecondaryOf(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Divider(height: 1, color: AppColors.borderOf(context)),
        ),
      ],
    );
  }
}