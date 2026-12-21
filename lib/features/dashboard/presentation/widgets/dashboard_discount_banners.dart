import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:flutter/material.dart';

import '../../../../common/widgets/common_button.dart';
import '../../../../common/widgets/common_snackbar.dart';
import '../../data/models/banner_model.dart';
import '../../data/services/banner_service.dart';
import '../../../booking/presentation/screens/lab_tests_screen.dart';
import '../../../booking/presentation/screens/radiology_profile_screen.dart';
import '../../../booking/presentation/screens/radiology_services_screen.dart';
import '../../../booking/presentation/screens/cosmetic_booking_screen.dart';
import '../../../booking/presentation/screens/cosmetic_services_screen.dart';
import '../../../booking/presentation/controllers/cosmetic_booking_controller.dart';
import '../../../booking/presentation/controllers/radiology_booking_controller.dart';
import '../../../appointments/presentation/screens/my_appointments_screen.dart';
import '../../../chat_support/presentation/screens/support_chat_screen.dart';
import '../../../notifications/presentation/screens/notifications_screen.dart';
import '../../../profile/presentation/screens/settings_screen.dart';
import '../../../search/presentation/screens/global_search_screen.dart';
import '../../../booking/presentation/widgets/department_doctor_widget.dart';
import '../../../services/data/models/department_model.dart';
import '../../../services/presentation/screens/medical_devices_screen.dart';
import '../../../doctors/presentation/screens/all_doctors_screen.dart';
import '../../../services/data/models/radiology_category_model.dart';
import '../../../services/data/models/cosmetic_category_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/navigation/controllers/navigation_controller.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import '../../../discounts/presentation/controllers/welcome_discount_controller.dart';

class DiscountBannersSection extends StatelessWidget {
  const DiscountBannersSection({super.key});

  @override
  Widget build(BuildContext context) {
    final BannerService bannerService = BannerService();

    debugPrint('[Banners] DiscountBannersSection built.');
    debugPrint('[Banners] Listening for active banners stream...');

    return StreamBuilder<List<BannerModel>>(
      stream: bannerService.watchActiveBanners(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('[Banners] Stream error: ${snapshot.error}');

          return SizedBox(
            height: 170,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: _FallbackBannerCard(
                title: AppLocalizations.of(context)!.bannersUnavailable,
                subtitle: AppLocalizations.of(context)!.pleaseTryAgainLater,
                buttonText: AppLocalizations.of(context)!.retry,
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          debugPrint('[Banners] Stream is loading...');

          return const SizedBox(
            height: 170,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: _LoadingBannerCard(),
            ),
          );
        }

        final allBanners = snapshot.data ?? const <BannerModel>[];
        final welcomeBannerDoc = allBanners.firstWhereOrNull(
          (b) => b.id == 'welcome_discount_banner' || b.type == 'welcome_discount',
        );
        final banners = allBanners.where((b) => b.type == 'normal').toList();

        return Obx(() {
          final welcomeCtrl = Get.isRegistered<WelcomeDiscountController>()
              ? Get.find<WelcomeDiscountController>()
              : Get.put(WelcomeDiscountController(), permanent: true);
          final camp = welcomeCtrl.campaign.value;
          final isGuest = FirebaseAuth.instance.currentUser == null;
          final st = welcomeCtrl.status.value;
          final blockedOrUsed = const [
            'device_already_claimed',
            'revoked',
            'used',
            'expired',
            'verification_failed',
            'campaign_limit_reached',
          ].contains(st);
          final bannerActiveInAdmin = welcomeBannerDoc != null
              ? welcomeBannerDoc.isActive
              : (camp?['enabled'] == true);
          final userEligible = welcomeCtrl.hasAvailableBalance ||
              isGuest ||
              (!blockedOrUsed && welcomeCtrl.userClaim.value == null);
          final showWelcome = bannerActiveInAdmin &&
              camp != null &&
              camp['enabled'] == true &&
              userEligible;

          debugPrint(
            '[WelcomeBanner] show=$showWelcome | '
            'bannerActiveInAdmin=$bannerActiveInAdmin | '
            'campEnabled=${camp?['enabled']} | '
            'status=$st | eligible=$userEligible',
          );

          final totalCount = banners.length + (showWelcome ? 1 : 0);

          if (totalCount == 0) {
            return SizedBox(
              height: 170,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _FallbackBannerCard(
                  title: AppLocalizations.of(context)!.noActiveBanners,
                  subtitle: AppLocalizations.of(
                    context,
                  )!.newPromotionsWillAppearHere,
                  buttonText: AppLocalizations.of(context)!.refresh,
                ),
              ),
            );
          }

          if (totalCount == 1) {
            return SizedBox(
              height: 170,
              width: double.infinity,
              child: showWelcome
                  ? _WelcomeBannerCard(controller: welcomeCtrl)
                  : _BannerCard(banner: banners.first),
            );
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              return SizedBox(
                height: 170,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: totalCount,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    if (showWelcome && index == 0) {
                      return SizedBox(
                        width: constraints.maxWidth,
                        child: _WelcomeBannerCard(controller: welcomeCtrl),
                      );
                    }
                    final banner = banners[showWelcome ? index - 1 : index];
                    return SizedBox(
                      width: constraints.maxWidth,
                      child: _BannerCard(banner: banner),
                    );
                  },
                ),
              );
            },
          );
        });
      },
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.banner});

  final BannerModel banner;

  Future<void> _navigateToScreen(BuildContext context) async {
    final actionScreen = (banner.buttonAction['screen'] ?? '').trim();
    final actionRoute = (banner.buttonAction['route'] ?? '').trim();
    final key = actionScreen.isNotEmpty
        ? actionScreen
        : (actionRoute.isNotEmpty ? actionRoute : banner.type);

    // Bottom navigation bar tabs (keep inside bottom navigation shell)
    final navCtrl = Get.isRegistered<NavigationController>()
        ? Get.find<NavigationController>()
        : null;
    if (key == 'home_tab' || key == '/home') {
      navCtrl?.changeTab(0);
      return;
    }
    if (key == 'doctors_tab' ||
        key == 'doctor_booking' ||
        key == 'doctor' ||
        key == '/doctors' ||
        key == '/doctor-booking') {
      if (navCtrl != null) {
        navCtrl.changeTab(1);
      } else {
        Get.to(() => const AllDoctorsScreen());
      }
      return;
    }
    if (key == 'booking_tab' || key == '/booking') {
      navCtrl?.changeTab(2);
      return;
    }
    if (key == 'contact_us_tab' || key == '/contact-us') {
      navCtrl?.changeTab(3);
      return;
    }
    if (key == 'profile_tab' || key == '/profile') {
      navCtrl?.changeTab(4);
      return;
    }

    // Direct pushed screens
    switch (key) {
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
        if (Get.isRegistered<WelcomeDiscountController>()) {
          _showWelcomeDetailsSheet(
            context,
            Get.find<WelcomeDiscountController>(),
          );
        }
        return;
    }

    String? categoryDocId;
    bool isRadiology = false;
    bool isCosmetic = false;

    if (key == 'ct_scan_booking' || key == 'ct_scan' || key == '/ct-scan-booking') {
      categoryDocId = 'ct_scan';
      isRadiology = true;
    } else if (key == 'x_ray_booking' || key == 'x_ray' || key == '/x-ray-booking') {
      categoryDocId = 'x_ray';
      isRadiology = true;
    } else if (key == 'ultrasound_booking' || key == 'ultrasound' || key == '/ultrasound-booking') {
      categoryDocId = 'ultrasound';
      isRadiology = true;
    } else if (key == 'laser_booking' || key == 'laser' || key == '/laser-booking') {
      categoryDocId = 'laser';
      isCosmetic = true;
    } else if (key == 'skin_booking' || key == 'skin' || key == '/skin-booking') {
      categoryDocId = 'skin';
      isCosmetic = true;
    } else if (key == 'nutrition_booking' || key == 'nutrition' || key == '/nutrition-booking') {
      categoryDocId = 'nutrition';
      isCosmetic = true;
    }

    if (categoryDocId == null) return;

    Widget? targetScreen;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CommonLoadingIndicator()),
    );

    try {
      if (isRadiology) {
        final doc = await FirebaseFirestore.instance
            .collection('radiology_category')
            .doc(categoryDocId)
            .get(const GetOptions(source: Source.server));
        if (doc.exists && doc.data() != null) {
          final service = RadiologyCategoryModel.fromMap(doc.id, doc.data()!);
          targetScreen = RadiologyProfileScreen(service: service);
        }
      } else if (isCosmetic) {
        final doc = await FirebaseFirestore.instance
            .collection('cosmetic')
            .doc(categoryDocId)
            .get(const GetOptions(source: Source.server));
        if (doc.exists && doc.data() != null) {
          final service = CosmeticCategoryModel.fromMap(doc.id, doc.data()!);
          targetScreen = CosmeticBookingScreen(model: service);
        }
      }
    } catch (e) {
      debugPrint('[Banners] Navigation fetch error: $e');
    } finally {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    if (targetScreen != null) {
      if (isCosmetic) {
        Get.delete<CosmeticAppointmentBookingController>(
          tag: categoryDocId,
          force: true,
        );
      } else if (isRadiology) {
        Get.delete<RadiologyAppointmentBookingController>(
          tag: categoryDocId,
          force: true,
        );
      }
      Get.to(() => targetScreen!);
    } else {
      CommonSnackbar.showError(
        title: 'Error',
        message: 'Service not found or unavailable',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool useRemoteBackground =
        banner.withBackground && banner.imageUrl.trim().isNotEmpty;
    final langCode = Localizations.localeOf(context).languageCode;

    final localizedBadge = banner.getLocalizedBadge(langCode);
    final localizedTitle = banner.getLocalizedTitle(langCode);
    final localizedSubtitle = banner.getLocalizedSubtitle(langCode);
    final localizedButtonText = banner.getLocalizedButtonText(langCode);

    debugPrint(
      '[Banners] Building banner card -> id: ${banner.id}, '
      'useRemoteBackground: $useRemoteBackground',
    );

    return GestureDetector(
      onTap: () => _navigateToScreen(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: useRemoteBackground
                  ? CachedImageWidget(
                      imageUrl: banner.imageUrl,
                      fit: BoxFit.cover,
                      loadingBuilder: (_, __, ___) => Image.asset(
                        'assets/images/background_banner.png',
                        fit: BoxFit.cover,
                      ),
                      errorBuilder: (_, _, _) {
                        debugPrint(
                          '[Banners] Failed to load network image for banner id: ${banner.id}. '
                          'Using local asset fallback.',
                        );
                        return Image.asset(
                          'assets/images/background_banner.png',
                          fit: BoxFit.cover,
                        );
                      },
                    )
                  : Image.asset(
                      'assets/images/background_banner.png',
                      fit: BoxFit.cover,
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
                      if (localizedBadge.trim().isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            localizedBadge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        localizedTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      if (localizedSubtitle.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          localizedSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.white70,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (banner.hasButton)
                    _ModernBannerButton(
                      text: localizedButtonText.isNotEmpty
                          ? localizedButtonText
                          : AppLocalizations.of(context)!.bookNow,
                      onPressed: () => _navigateToScreen(context),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingBannerCard extends StatelessWidget {
  const _LoadingBannerCard();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Image.asset(
        'assets/images/background_banner.png',
        fit: BoxFit.cover,
      ),
    );
  }
}

class _FallbackBannerCard extends StatelessWidget {
  const _FallbackBannerCard({
    required this.title,
    required this.subtitle,
    required this.buttonText,
  });

  final String title;
  final String subtitle;
  final String buttonText;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/background_banner.png', fit: BoxFit.cover),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark ? AppColors.scaffoldDark : AppColors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark ? AppColors.scaffoldDark.withValues(alpha: 0.7) : AppColors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                CommonButton(
                  text: buttonText,
                  onPressed: () {},
                  type: CommonButtonType.primary,
                  size: CommonButtonSize.medium,
                  backgroundColor: Theme.of(context).brightness == Brightness.dark ? AppColors.scaffoldDark : AppColors.white,
                  foregroundColor: Theme.of(context).brightness == Brightness.dark ? AppColors.white : AppColors.colorFF00685F,
                  borderRadius: BorderRadius.circular(999),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernBannerButton extends StatelessWidget {
  const _ModernBannerButton({
    required this.text,
    required this.onPressed,
  });

  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 8, 7),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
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
                  color: AppColors.brandBlue.withValues(alpha: 0.10),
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

class _WelcomeBannerCard extends StatelessWidget {
  const _WelcomeBannerCard({required this.controller});

  final WelcomeDiscountController controller;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final camp = controller.campaign.value ?? {};
    final num amount = controller.hasAvailableBalance
        ? controller.remainingBalance
        : ((camp['amount'] as num?) ?? 0);
    final isPercent = camp['discount_type'] == 'percentage';
    final badgeText = isPercent
        ? '${amount.toInt()}%'
        : '${amount.toInt()} ₪';

    final titleMap = camp['title'];
    final descMap = camp['description'];
    final title = (titleMap is Map ? titleMap[lang] ?? titleMap['en'] : null)
            ?.toString() ??
        (lang == 'ar' ? 'هدية الترحيب' : 'Welcome Gift');
    final desc = (descMap is Map ? descMap[lang] ?? descMap['en'] : null)
            ?.toString() ??
        (lang == 'ar'
            ? 'احصل على خصم ترحيبي بقيمة $badgeText'
            : 'Get a welcome discount of $badgeText');

    final btnText = lang == 'ar'
        ? 'التفاصيل'
        : lang == 'he'
            ? 'פרטים'
            : 'Details';

    return GestureDetector(
      onTap: () => _showWelcomeDetailsSheet(context, controller),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/background_banner.png',
                fit: BoxFit.cover,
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badgeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        desc,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white70,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                  _ModernBannerButton(
                    text: btnText,
                    onPressed: () =>
                        _showWelcomeDetailsSheet(context, controller),
                  ),
                ],
              ),
            ),
          ],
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
