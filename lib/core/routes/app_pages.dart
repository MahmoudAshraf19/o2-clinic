import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/navigation/bindings/navigation_binding.dart';
import '../../core/navigation/views/navigation_shell.dart';
import '../../features/doctors/presentation/screens/all_doctor_profile_page.dart';
import '../../features/doctors/presentation/screens/all_doctors_screen.dart';
import '../../features/auth/presentation/bindings/login_binding.dart';
import '../../features/auth/presentation/bindings/register_binding.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/doctors/presentation/bindings/doctor_profile_binding.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import '../../features/onboarding/presentation/bindings/onboarding_binding.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/services/data/models/fs_specialized_service_model.dart';
import '../../features/services/presentation/screens/department_doctor_screen.dart';
import '../../features/splash/presentation/bindings/splash_binding.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';

import '../../features/auth/presentation/bindings/doctor_login_binding.dart';
import '../../features/auth/presentation/screens/doctor_login_screen.dart';
import '../../features/doctor_dashboard/presentation/bindings/doctor_navigation_binding.dart';
import '../../features/doctor_dashboard/presentation/screens/doctor_navigation_shell.dart';
import '../../features/chat_support/presentation/screens/radiology_chat_screen.dart';
import '../motion/app_motion.dart';
import '../motion/app_transitions.dart';
import 'app_routes.dart';
import 'package:o2_clinic/common/widgets/common_empty_state.dart';

class AppPages {
  AppPages._();

  static final pages = <GetPage<dynamic>>[
    GetPage(
      name: '/',
      page: () => const SplashScreen(),
      binding: SplashBinding(),
    ),
    GetPage(
      name: AppRoutes.splash,
      page: () => const SplashScreen(),
      binding: SplashBinding(),
    ),
    GetPage(
      name: AppRoutes.onboarding,
      page: () => const OnboardingScreen(),
      binding: OnboardingBinding(),
      customTransition: O2FadeThroughTransition(),
      transitionDuration: AppMotion.normal,
    ),

    GetPage(
      name: AppRoutes.login,
      page: () => const LoginScreen(),
      binding: LoginBinding(),
      customTransition: O2FadeThroughTransition(),
      transitionDuration: AppMotion.normal,
    ),
    GetPage(
      name: AppRoutes.register,
      page: () => const RegisterScreen(),
      binding: RegisterBinding(),
      customTransition: O2SharedAxisTransition(axis: Axis.horizontal),
      transitionDuration: AppMotion.normal,
    ),
    GetPage(
      name: AppRoutes.mainNavigation,
      page: () => const NavigationShell(),
      binding: NavigationBinding(),
      customTransition: O2FadeThroughTransition(),
      transitionDuration: AppMotion.normal,
    ),
    GetPage(
      name: AppRoutes.doctors,
      page: () => const AllDoctorsScreen(),
      customTransition: O2FadeThroughTransition(),
      transitionDuration: AppMotion.normal,
    ),
    GetPage(
      name: AppRoutes.doctorProfile,
      page: () {
        final args = Get.arguments;
        DoctorModel? doctor;
        String? heroTag;
        if (args is DoctorModel) {
          doctor = args;
        } else if (args is Map) {
          doctor = args['doctor'] as DoctorModel?;
          heroTag = args['heroTag'] as String?;
        }
        if (doctor == null) {
          // Return a placeholder if no doctor data is passed
          return Scaffold(
            appBar: AppBar(title: const Text('Doctor Profile')),
            body: const CommonEmptyState(title: 'Doctor data not found'),
          );
        }
        return DoctorProfilePage(doctor: doctor, heroTag: heroTag);
      },
      binding: DoctorProfileBinding(),
      customTransition: O2HeroSurfaceTransition(),
      transitionDuration: AppMotion.hero,
    ),
    GetPage(
      name: AppRoutes.departmentDoctors,
      page: () {
        // Get the department data passed as argument
        final department = Get.arguments as SpecializedServiceModel?;
        if (department == null) {
          // Return a placeholder if no department data is passed
          return Scaffold(
            appBar: AppBar(title: const Text('Department Doctors')),
            body: const CommonEmptyState(title: 'Department data not found'),
          );
        }
        return DepartmentDoctorScreen(department: department);
      },
      customTransition: O2FadeScaleTransition(),
      transitionDuration: AppMotion.emphasized,
    ),
    GetPage(
      name: AppRoutes.allDoctors,
      page: () => const AllDoctorsScreen(),
      customTransition: O2FadeThroughTransition(),
      transitionDuration: AppMotion.normal,
    ),
    GetPage(
      name: AppRoutes.doctorLogin,
      page: () => const DoctorLoginScreen(),
      binding: DoctorLoginBinding(),
      customTransition: O2SharedAxisTransition(axis: Axis.horizontal),
      transitionDuration: AppMotion.normal,
    ),
    GetPage(
      name: AppRoutes.doctorNavigation,
      page: () => const DoctorNavigationShell(),
      binding: DoctorNavigationBinding(),
      customTransition: O2FadeThroughTransition(),
      transitionDuration: AppMotion.normal,
    ),
    GetPage(
      name: AppRoutes.radiologyChat,
      page: () => RadiologyChatScreen(
        bookingId: Get.arguments?['bookingId'] ?? '',
        serviceName: Get.arguments?['serviceName'] ?? '',
      ),
      customTransition: O2SharedAxisTransition(axis: Axis.vertical),
      transitionDuration: AppMotion.emphasized,
    ),
  ];
}
