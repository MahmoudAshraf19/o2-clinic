import 'package:firebase_auth/firebase_auth.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import '../../../../common/widgets/common_avatar.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../../core/routes/app_routes.dart';
import '../../../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/controllers/register_controller.dart';
import '../controllers/dashboard_profile_controller.dart';
import '../../data/models/dashboard_profile_model.dart';

class ProfileHeaderSection extends StatelessWidget {
  final DashboardProfileModel user;
  final bool isDesktop;

  const ProfileHeaderSection({
    super.key,
    required this.user,
    required this.isDesktop,
  });

  static const String _fallbackAsset = 'assets/icons/user.png';

  Future<void> _openEditProfile() async {
    if (user.uid.trim().isEmpty) {
      CommonSnackbar.showError(title: 'Error', message: 'User ID is missing.');
      return;
    }

    debugPrint('[PROFILE] Opening edit profile screen for uid=${user.uid}');

    if (Get.isRegistered<RegisterController>()) {
      Get.delete<RegisterController>();
    }

    final result = await Get.toNamed(
      AppRoutes.register,
      arguments: {
        'mode': 'edit',
        'uid': user.uid,
        'profile': {
          'uid': user.uid,
          'id': user.uid,
          'username': user.username,
          'name': user.name,
          'email': user.email,
          'gender': user.gender,
          'bio': user.bio,
          'image': user.image,
          'phone': {
            'country_code': user.phoneCountryCode,
            'number': user.phoneNumber,
            'full_phone': user.phoneFullNumber,
          },
          'lastVisit': {
            'type': user.lastVisitType ?? '',
            'date': user.lastVisitDate ?? '',
          },
          'status': user.status,
          'isBlocked': user.isBlocked,
          'address': user.address,
          'provider': user.provider,
        },
      },
    );

    if (result == true) {
      debugPrint('[PROFILE] Edit completed, refreshing profile...');
      if (Get.isRegistered<DashboardProfileController>()) {
        await Get.find<DashboardProfileController>().refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final double avatar = isDesktop ? 124 : 104;
    final double banner = isDesktop ? 140 : 112;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.borderOf(context)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: banner + avatar / 2,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Banner
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: banner,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.primary, AppColors.primaryDark],
                      ),
                    ),
                    child: Stack(
                      children: [
                        PositionedDirectional(
                          end: -30,
                          top: -40,
                          child: _Bubble(size: 150, alpha: 0.10),
                        ),
                        PositionedDirectional(
                          end: 70,
                          bottom: -50,
                          child: _Bubble(size: 110, alpha: 0.07),
                        ),
                        PositionedDirectional(
                          start: -20,
                          bottom: -30,
                          child: _Bubble(size: 90, alpha: 0.06),
                        ),
                      ],
                    ),
                  ),
                ),
                // Avatar
                PositionedDirectional(
                  start: isDesktop ? 32 : 20,
                  top: banner - avatar / 2,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: avatar,
                        height: avatar,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.cardColor,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.black26,
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: _ProfileAvatar(
                            imageUrl: user.image,
                            fallbackAsset: _fallbackAsset,
                          ),
                        ),
                      ),
                      if (user.uid.isNotEmpty &&
                          !(FirebaseAuth.instance.currentUser?.isAnonymous ??
                              true))
                        PositionedDirectional(
                          end: 0,
                          bottom: 2,
                          child: Material(
                            color: AppColors.primary,
                            shape: CircleBorder(
                              side: BorderSide(
                                color: theme.cardColor,
                                width: 3,
                              ),
                            ),
                            elevation: 2,
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: _openEditProfile,
                              child: const Padding(
                                padding: EdgeInsets.all(8),
                                child: Icon(
                                  Icons.edit_rounded,
                                  size: 16,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              isDesktop ? 32 : 20,
              14,
              isDesktop ? 32 : 20,
              22,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.manrope(
                          fontSize: isDesktop ? 30 : 24,
                          fontWeight: FontWeight.w800,
                          color:
                              theme.textTheme.bodyLarge?.color ??
                              AppColors.textPrimary,
                          height: 1.1,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                    if (user.uid.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.verified_rounded,
                        size: 22,
                        color: AppColors.primary,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(
                      alpha: isDark ? 0.18 : 0.08,
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '${AppLocalizations.of(context)!.id} ',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.white : AppColors.primary,
                          ),
                        ),
                        TextSpan(
                          text: user.id,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.white.withValues(alpha: 0.9)
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final double alpha;
  const _Bubble({required this.size, required this.alpha});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.white.withValues(alpha: alpha),
    ),
  );
}

class _ProfileAvatar extends StatelessWidget {
  final String imageUrl;
  final String fallbackAsset;

  const _ProfileAvatar({required this.imageUrl, required this.fallbackAsset});

  @override
  Widget build(BuildContext context) {
    return CommonAvatar(
      size: double.infinity,
      imageUrl: imageUrl.trim().isEmpty ? null : imageUrl.trim(),
      fallbackWidget: Container(
        color: Theme.of(context).cardColor,
        alignment: Alignment.center,
        child: Image.asset(fallbackAsset, fit: BoxFit.cover),
      ),
      backgroundColor: Theme.of(context).cardColor,
    );
  }
}