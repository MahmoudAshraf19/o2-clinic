import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../common/widgets/common_loading_indicator.dart';
import '../../../../../common/widgets/common_snackbar.dart';
import '../../../../../core/navigation/controllers/navigation_controller.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_tokens.dart';
import '../../../../../core/widgets/cached_image_widget.dart';
import '../../../../../core/widgets/o2_shimmer.dart';
import '../../../../appointments/presentation/screens/my_appointments_screen.dart';
import '../../../../booking/presentation/controllers/cosmetic_booking_controller.dart';
import '../../../../booking/presentation/controllers/radiology_booking_controller.dart';
import '../../../../booking/presentation/screens/cosmetic_booking_screen.dart';
import '../../../../booking/presentation/screens/cosmetic_services_screen.dart';
import '../../../../booking/presentation/screens/lab_tests_screen.dart';
import '../../../../booking/presentation/screens/radiology_profile_screen.dart';
import '../../../../booking/presentation/screens/radiology_services_screen.dart';
import '../../../../chat_support/presentation/screens/support_chat_screen.dart';
import '../../../../discounts/presentation/controllers/welcome_discount_controller.dart';
import '../../../../doctors/presentation/screens/all_doctors_screen.dart';
import '../../../../notifications/presentation/screens/notifications_screen.dart';
import '../../../../profile/presentation/screens/settings_screen.dart';
import '../../../../search/presentation/screens/global_search_screen.dart';
import '../../../../services/data/models/cosmetic_category_model.dart';
import '../../../../services/data/models/radiology_category_model.dart';
import '../../../../booking/presentation/widgets/department_doctor_widget.dart';
import '../../../../services/data/models/department_model.dart';
import '../../../../services/presentation/screens/medical_devices_screen.dart';
import '../../../data/models/banner_model.dart';
import '../../controllers/home_feed_controller.dart';

String? _resolveBannerTarget(BannerModel banner) {
  if (banner.type == 'welcome_discount' ||
      banner.id == 'welcome_discount_banner') {
    return 'welcome_discount_details';
  }
  final screen = (banner.buttonAction['screen'] ?? '').trim();
  if (screen.isNotEmpty) return screen;
  final route = (banner.buttonAction['route'] ?? '').trim();
  if (route.isNotEmpty) return route;
  for (final value in banner.buttonAction.values) {
    if (value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

bool _canOpen(BannerModel banner) =>
    _resolveBannerTarget(banner) != null ||
    (banner.url?.trim().isNotEmpty ?? false);

Future<void> _openBanner(BuildContext context, BannerModel banner) async {
  final key = _resolveBannerTarget(banner);

  if (key == null) {
    final url = Uri.tryParse(banner.url?.trim() ?? '');
    if (url == null || !url.hasScheme) return;
    var opened = false;
    try {
      opened = await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[Home] launch error: $e');
    }
    if (!opened && context.mounted) _showUnavailable(context);
    return;
  }

  // Bottom navigation bar tabs (stay inside bottom navigation shell)
  final navCtrl = Get.isRegistered<NavigationController>()
      ? Get.find<NavigationController>()
      : null;

  switch (key) {
    case 'home_tab':
    case '/home':
      navCtrl?.changeTab(0);
      return;
    case 'doctors_tab':
    case 'doctor_booking':
    case 'doctor':
    case '/doctors':
    case '/doctor-booking':
      if (navCtrl != null) {
        navCtrl.changeTab(1);
      } else {
        Get.to(() => const AllDoctorsScreen());
      }
      return;
    case 'booking_tab':
    case '/booking':
      navCtrl?.changeTab(2);
      return;
    case 'contact_us_tab':
    case '/contact-us':
      navCtrl?.changeTab(3);
      return;
    case 'profile_tab':
    case '/profile':
      navCtrl?.changeTab(4);
      return;
    case 'specialized_clinics':
    case '/specialized-clinics':
      Get.to(
        () => DepartmentDoctorScreen(
          department: DepartmentModel(
            id: 'specialized_root',
            name: 'Specialized Clinics',
            subtitle: 'All specialties',
            icon: 'medical_services',
            description: '',
            doctors: const [],
          ),
          serviceType: 'specialized',
        ),
      );
      return;
    case 'radiology_services':
    case '/radiology-services':
      Get.to(() => const RadiologyServicesScreen());
      return;
    case 'cosmetic_services':
    case '/cosmetic-services':
      Get.to(() => const CosmeticServicesScreen());
      return;
    case 'medical_devices':
    case '/medical-devices':
      Get.to(() => const MedicalDevicesScreen());
      return;
    case 'lab_booking':
    case 'lab':
    case '/lab-booking':
      Get.to(() => const LabTestsScreen());
      return;
    case 'my_appointments':
    case '/my-appointments':
      Get.to(() => MyAppointmentsScreen());
      return;
    case 'notifications':
    case '/notifications':
      Get.to(() => const NotificationsScreen());
      return;
    case 'support_chat':
    case '/support-chat':
      Get.to(() => const SupportChatScreen());
      return;
    case 'global_search':
    case '/search':
      Get.to(() => const GlobalSearchScreen());
      return;
    case 'settings':
    case '/settings':
      Get.to(() => const SettingsScreen());
      return;
    case 'welcome_discount_details':
    case '/discounts/welcome':
      final welcomeCtrl = Get.isRegistered<WelcomeDiscountController>()
          ? Get.find<WelcomeDiscountController>()
          : Get.put(WelcomeDiscountController(), permanent: true);
      _showWelcomeDetailsSheet(context, welcomeCtrl);
      return;
  }

  String? docId;
  bool isRadiology = false;
  bool isCosmetic = false;

  if (key == 'ct_scan' || key == 'ct_scan_booking' || key == '/ct-scan-booking') {
    docId = 'ct_scan';
    isRadiology = true;
  } else if (key == 'x_ray' || key == 'x_ray_booking' || key == '/x-ray-booking') {
    docId = 'x_ray';
    isRadiology = true;
  } else if (key == 'ultrasound' || key == 'ultrasound_booking' || key == '/ultrasound-booking') {
    docId = 'ultrasound';
    isRadiology = true;
  } else if (key == 'laser' || key == 'laser_booking' || key == '/laser-booking') {
    docId = 'laser';
    isCosmetic = true;
  } else if (key == 'skin' || key == 'skin_booking' || key == '/skin-booking') {
    docId = 'skin';
    isCosmetic = true;
  } else if (key == 'nutrition' || key == 'nutrition_booking' || key == '/nutrition-booking') {
    docId = 'nutrition';
    isCosmetic = true;
  }

  if (docId == null) return;

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CommonLoadingIndicator()),
  );
  final navigator = Navigator.of(context, rootNavigator: true);

  Widget? screen;
  try {
    final doc = await FirebaseFirestore.instance
        .collection(isRadiology ? 'radiology_category' : 'cosmetic')
        .doc(docId)
        .get(const GetOptions(source: Source.server));
    final data = doc.data();
    if (data != null) {
      if (isRadiology) {
        Get.delete<RadiologyAppointmentBookingController>(
          tag: docId,
          force: true,
        );
        screen = RadiologyProfileScreen(
          service: RadiologyCategoryModel.fromMap(doc.id, data),
        );
      } else if (isCosmetic) {
        Get.delete<CosmeticAppointmentBookingController>(
          tag: docId,
          force: true,
        );
        screen = CosmeticBookingScreen(
          model: CosmeticCategoryModel.fromMap(doc.id, data),
        );
      }
    }
  } catch (e) {
    debugPrint('[Home] banner target error: $e');
  }
  navigator.pop();

  if (screen != null) {
    final destination = screen;
    Get.to(() => destination);
  } else if (context.mounted) {
    _showUnavailable(context);
  }
}

void _showUnavailable(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  CommonSnackbar.showError(
    title: l10n.errorTitle,
    message: l10n.serviceNotFound,
  );
}

/// Promotional offers. Hidden when there are none.
class HomeOffers extends StatelessWidget {
  const HomeOffers({super.key});

  @override
  Widget build(BuildContext context) {
    final feed = Get.find<HomeFeedController>();
    final welcomeCtrl = Get.isRegistered<WelcomeDiscountController>()
        ? Get.find<WelcomeDiscountController>()
        : Get.put(WelcomeDiscountController(), permanent: true);

    return Obx(() {
      if (feed.bannersLoading.value) {
        return const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, AppSpacing.xl),
          child: O2ShimmerBox(height: 176),
        );
      }

      final camp = welcomeCtrl.campaign.value;
      final st = welcomeCtrl.status.value;
      final blockedOrUsed = const [
        'unsupported_platform',
        'device_already_claimed',
        'revoked',
        'used',
        'expired',
        'verification_failed',
        'campaign_limit_reached',
      ].contains(st);
      final explicitlyDisabled = camp != null && camp['enabled'] == false;
      final userAlreadySpent = blockedOrUsed ||
          (welcomeCtrl.userClaim.value != null &&
              !welcomeCtrl.hasAvailableBalance);

      final visibleOffers = feed.offers.where((b) {
        final isWelcome =
            b.type == 'welcome_discount' || b.id == 'welcome_discount_banner';
        if (isWelcome) {
          return !explicitlyDisabled && !userAlreadySpent;
        }
        return true;
      }).toList();

      return _Carousel(banners: visibleOffers);
    });
  }
}

/// External links. Hidden when there are none.
class HomeLinks extends StatelessWidget {
  const HomeLinks({super.key});

  @override
  Widget build(BuildContext context) {
    final feed = Get.find<HomeFeedController>();

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Obx(() => _Carousel(banners: feed.links.toList())),
    );
  }
}

class _Carousel extends StatefulWidget {
  const _Carousel({required this.banners});

  final List<BannerModel> banners;

  @override
  State<_Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<_Carousel> {
  final PageController _pages = PageController(viewportFraction: 0.9);
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banners = widget.banners;
    if (banners.isEmpty) return const SizedBox.shrink();

    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      1.6,
    );
    final height = 180 * textScale;
    final current = _page.clamp(0, banners.length - 1);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        children: [
          SizedBox(
            height: height,
            child: banners.length == 1
                ? Padding(
                    padding: AppSpacing.screenPadding,
                    child: _BannerCard(banner: banners.first),
                  )
                : PageView.builder(
                    controller: _pages,
                    itemCount: banners.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: _BannerCard(banner: banners[i]),
                    ),
                  ),
          ),
          if (banners.length > 1) ...[
            const SizedBox(height: AppSpacing.sm),
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < banners.length; i++)
                    AnimatedContainer(
                      duration: AppDurations.normal,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == current ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.pillAll,
                        color: i == current
                            ? AppColors.primaryAccentOf(context)
                            : AppColors.borderOf(context),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.banner});

  static const _fallbackAsset = 'assets/images/background_banner.png';

  final BannerModel banner;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final badge = banner.getLocalizedBadge(lang).trim();
    final title = banner.getLocalizedTitle(lang).trim();
    final subtitle = banner.getLocalizedSubtitle(lang).trim();
    final button = banner.getLocalizedButtonText(lang).trim();
    final canOpen = _canOpen(banner);

    Widget fallback() => Image.asset(
      _fallbackAsset,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.brandBlue),
    );

    return Material(
      color: AppColors.brandBlue,
      borderRadius: AppRadius.xlAll,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (banner.withBackground && banner.imageUrl.trim().isNotEmpty)
            CachedImageWidget(
              imageUrl: banner.imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback(),
            )
          else
            fallback(),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: [
                  AppColors.primaryDark.withValues(alpha: 0.85),
                  AppColors.primaryDark.withValues(alpha: 0.15),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (badge.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.18),
                          borderRadius: AppRadius.pillAll,
                        ),
                        child: Text(
                          badge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.softCyan,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    if (title.isNotEmpty)
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.colorCCFFFFFF,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
                if (banner.hasButton)
                  _ModernHomeBannerButton(
                    text: button.isNotEmpty
                        ? button
                        : AppLocalizations.of(context)!.bookNow,
                    onTap: () => _openBanner(context, banner),
                  ),
              ],
            ),
          ),
          if (canOpen && !banner.hasButton)
            Material(
              type: MaterialType.transparency,
              child: Semantics(
                button: true,
                child: InkWell(onTap: () => _openBanner(context, banner)),
              ),
            ),
        ],
      ),
    );
  }
}

class _ModernHomeBannerButton extends StatelessWidget {
  const _ModernHomeBannerButton({
    required this.text,
    required this.onTap,
  });

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.pillAll,
        child: Ink(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 8, 7),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: AppRadius.pillAll,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                maxLines: 1,
                style: const TextStyle(
                  color: AppColors.brandBlue,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: AppColors.brandBlue.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 13,
                  color: AppColors.brandBlue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _showWelcomeDetailsSheet(
  BuildContext context,
  WelcomeDiscountController controller,
) {
  final lang = Localizations.localeOf(context).languageCode;
  final camp = controller.campaign.value ?? {};
  final num amount = controller.hasAvailableBalance
      ? controller.remainingBalance
      : ((camp['amount'] as num?) ?? 0);
  final isPercent = camp['discount_type'] == 'percentage';
  final amountStr = isPercent ? '${amount.toInt()}%' : '${amount.toInt()} ₪';
  final isCarryOver = camp['consumption_mode'] != 'single_use';

  final services = (camp['applicable_services'] as List?)
          ?.map((e) => e.toString())
          .toList() ??
      const <String>[];

  String serviceLabel(String id) {
    switch (id) {
      case 'clinical':
        return lang == 'ar'
            ? 'العيادات التخصصية'
            : lang == 'he'
                ? 'מרפאות מומחים'
                : 'Specialized Clinics';
      case 'online_consultation':
        return lang == 'ar'
            ? 'الاستشارات الأونلاين'
            : lang == 'he'
                ? 'ייעוץ מקוון'
                : 'Online Consultations';
      case 'cosmetic':
        return lang == 'ar'
            ? 'العلاجات التجميلية'
            : lang == 'he'
                ? 'טיפולים קוסמטיים'
                : 'Cosmetic Services';
      case 'imaging':
        return lang == 'ar'
            ? 'الأشعة والتصوير'
            : lang == 'he'
                ? 'רדיולוגיה והדמיה'
                : 'Radiology & Imaging';
      case 'pulmonary_function':
        return lang == 'ar'
            ? 'وظائف الرئة'
            : lang == 'he'
                ? 'תפקודי ריאות'
                : 'Pulmonary Function';
      case 'sleep_study':
        return lang == 'ar'
            ? 'دراسة النوم'
            : lang == 'he'
                ? 'מעבדת שינה'
                : 'Sleep Study';
      default:
        return id;
    }
  }

  final headline = controller.localizedTitle(context);
  final bodyText = lang == 'ar'
      ? (isCarryOver
            ? 'ليك خصم ترحيبي بقيمة $amountStr (يستمر الرصيد المتبقي للحجوزات التالية) على الأقسام التالية:'
            : 'ليك خصم ترحيبي على أول كشف بقيمة $amountStr على الأقسام التالية:')
      : lang == 'he'
          ? 'יש לך הנחת הצטרפות בסך $amountStr על המחלקות הבאות:'
          : (isCarryOver
                ? 'You have a welcome discount of $amountStr (remaining balance carries over) on:'
                : 'You have a welcome discount of $amountStr on your first booking for:');

  final bookText = lang == 'ar'
      ? 'احجز'
      : lang == 'he'
          ? 'הזמן'
          : 'Book Now';
  final cancelText = lang == 'ar'
      ? 'إلغاء'
      : lang == 'he'
          ? 'ביטול'
          : 'Cancel';

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetCtx) {
      final accent = AppColors.primaryAccentOf(sheetCtx);
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderOf(sheetCtx),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.card_giftcard_rounded, color: accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      headline,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(sheetCtx),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      amountStr,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                bodyText,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondaryOf(sheetCtx),
                ),
              ),
              if (services.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: services.map((s) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 15,
                            color: accent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            serviceLabel(s),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimaryOf(sheetCtx),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: BorderSide(color: AppColors.borderOf(sheetCtx)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        cancelText,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimaryOf(sheetCtx),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        if (Get.isRegistered<NavigationController>()) {
                          Get.find<NavigationController>().changeTab(2);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: AppColors.brandBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        bookText,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
