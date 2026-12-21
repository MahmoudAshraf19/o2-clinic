import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:flutter/material.dart';
import '../../../../common/widgets/common_button.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../appointments/presentation/screens/my_appointments_screen.dart';
import '../../../profile/presentation/controllers/dashboard_profile_controller.dart';
import '../../../profile/data/models/dashboard_profile_model.dart';
import '../../../profile/presentation/widgets/profile_detail_card.dart';
import '../../../profile/presentation/widgets/profile_header_section.dart';
import '../../../profile/presentation/widgets/profile_settings_card.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';

class DashboardProfileScreen extends StatelessWidget {
  const DashboardProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final DashboardProfileController controller =
        Get.find<DashboardProfileController>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Obx(() {
          final user = controller.currentUser;
          final size = MediaQuery.sizeOf(context);
          final isDesktop = size.width >= 900;
          final l10n = AppLocalizations.of(context)!;

          final details = ProfileInfoGroup(
            children: [
              ProfileDetailCard(
                icon: Icons.call_outlined,
                title: l10n.phoneNumber,
                value: _formatPhoneNumber(user.phone),
              ),
              ProfileDetailCard(
                icon: Icons.mail_outline_rounded,
                title: l10n.email,
                value: user.email,
              ),
              ProfileDetailCard(
                icon: Icons.person_outline_rounded,
                title: l10n.gender,
                value: _localizeGender(context, user.gender),
              ),
            ],
          );

          final actions = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProfileSettingsCard(onTap: controller.openSettings),
              const SizedBox(height: 16),
              CommonButton(
                onPressed: controller.logout,
                type: CommonButtonType.primary,
                elevation: 0,
                backgroundColor:
                    (controller.isGuest ? AppColors.primary : AppColors.error)
                        .withValues(alpha: 0.08),
                foregroundColor:
                    controller.isGuest ? AppColors.primary : AppColors.error,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                borderRadius: BorderRadius.circular(16),
                icon: controller.isGuest ? Icons.login : Icons.logout,
                text: controller.isGuest ? l10n.login : l10n.signOut,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (!controller.isGuest) ...[
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () => _showDeleteAccountDialog(context, controller),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppColors.error,
                  ),
                  label: Text(
                    l10n.deleteMyAccount,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ],
            ],
          );

          return Column(
            children: [
              if (isDesktop) _buildDesktopTopBar(context, user),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: controller.refresh,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isDesktop ? 24 : 16,
                            vertical: isDesktop ? 40 : 16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (controller.errorMessage.value.isNotEmpty) ...[
                                _ErrorBanner(text: controller.errorMessage.value),
                                const SizedBox(height: 16),
                              ],
                              if (controller.isLoading.value && user.uid.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 80),
                                  child: Center(child: CommonLoadingIndicator()),
                                )
                              else ...[
                                ProfileHeaderSection(
                                  user: user,
                                  isDesktop: isDesktop,
                                ),
                                SizedBox(height: isDesktop ? 28 : 20),
                                if (isDesktop)
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(flex: 3, child: details),
                                      const SizedBox(width: 24),
                                      Expanded(flex: 2, child: actions),
                                    ],
                                  )
                                else ...[
                                  details,
                                  const SizedBox(height: 16),
                                  actions,
                                ],
                                const SizedBox(height: 24),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildDesktopTopBar(BuildContext context, DashboardProfileModel user) {
    return Container(
      height: 76,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withValues(alpha: 0.92),
        border: Border(
          bottom: BorderSide(color: AppColors.borderOf(context)),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.colorFF21897E.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Row(
            children: [
              Text(
                AppLocalizations.of(context)!.o2Vitality,
                style: GoogleFonts.manrope(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryContainer,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              _navItem('Hub'),
              _navItem('Doctors'),
              _navItem('Bookings'),
              _navItem('Records'),
              const SizedBox(width: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  AppLocalizations.of(context)!.profile,
                  style: GoogleFonts.manrope(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              _TopAvatar(imageUrl: user.image),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          if (title == 'Bookings') {
            Get.to(() => const MyAppointmentsScreen());
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            title,
            style: GoogleFonts.manrope(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  String _formatPhoneNumber(String phone) {
    if (phone.isEmpty) return phone;

    const Map<String, String> countryFlags = {
      '+20': '🇪🇬',
      '+966': '🇸🇦',
      '+971': '🇦🇪',
      '+972': '🇮🇱',
      '+970': '🇵🇸',
      '+962': '🇯🇴',
      '+965': '🇰🇼',
      '+974': '🇶🇦',
      '+973': '🇧🇭',
      '+968': '🇴🇲',
      '+212': '🇲🇦',
      '+213': '🇩🇿',
      '+216': '🇹🇳',
    };

    for (final code in countryFlags.keys) {
      if (phone.startsWith(code)) {
        String localNumber = phone.substring(code.length);
        if (code == '+20' && localNumber.startsWith('1')) {
          localNumber = '0$localNumber';
        }
        return '${countryFlags[code]} $localNumber';
      }
    }
    return phone;
  }

  String _localizeGender(BuildContext context, String gender) {
    if (gender.toLowerCase() == 'male') {
      return AppLocalizations.of(context)!.male;
    } else if (gender.toLowerCase() == 'female') {
      return AppLocalizations.of(context)!.female;
    }
    return gender;
  }
}

class _TopAvatar extends StatelessWidget {
  final String imageUrl;

  const _TopAvatar({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final url = imageUrl.trim();
    Widget fallback() => Container(
      color: AppColors.primary.withValues(alpha: 0.10),
      alignment: Alignment.center,
      child: const Icon(Icons.person, color: AppColors.primary, size: 22),
    );

    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35), width: 2),
      ),
      child: ClipOval(
        child: url.isEmpty
            ? fallback()
            : CachedImageWidget(
                imageUrl: url,
                key: ValueKey(url),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback(),
              ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String text;

  const _ErrorBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.red),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.red,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void _showDeleteAccountDialog(
  BuildContext context,
  DashboardProfileController controller,
) {
  final l10n = AppLocalizations.of(context)!;
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Theme.of(context).cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      icon: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.10),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.warning_amber_rounded,
          color: AppColors.error,
          size: 28,
        ),
      ),
      title: Text(
        l10n.deleteAccountDialogTitle,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      content: Text(
        l10n.deleteAccountDialogDesc,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 14,
          height: 1.6,
          color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      actions: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: AppColors.borderOf(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.cancel,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  controller.deleteAccount();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.confirmDelete,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}