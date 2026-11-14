import 'dart:async';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../services/data/models/department_model.dart';
import '../../../services/data/services/fs_specialized_cache.dart';
import '../../../services/data/services/fs_services_firestore_service.dart';
import '../../data/models/booking_service_model.dart';
import '../../data/services/booking_service.dart';
import '../screens/radiology_services_screen.dart';
import '../widgets/department_doctor_widget.dart'; 
import '../screens/cosmetic_services_screen.dart';
import '../../../services/data/models/cosmetic_category_model.dart';
import '../screens/cosmetic_booking_screen.dart';
import '../../../services/presentation/screens/medical_devices_screen.dart';

class BookingController extends GetxController {
  final services = <BookingServiceModel>[].obs;
  final selectedIndex = (-1).obs;

  final isLoading = false.obs;
  StreamSubscription? _servicesSub;

  @override
  void onInit() {
    super.onInit();
    _startListening();
  }

  void _startListening() {
    isLoading.value = true;
    _servicesSub = ServicesFirestoreService().streamServices().listen(
      (list) {
        final availableServices = list
            .where((s) => s.available)
            .map((e) => BookingServiceModel(
                  id: e.id,
                  titleEn: e.titleEn,
                  titleAr: e.titleAr,
                  titleHe: e.titleHe,
                  descriptionEn: e.descriptionEn,
                  descriptionAr: e.descriptionAr,
                  descriptionHe: e.descriptionHe,
                  category: BookingService.mapCategory(e.id),
                  image: e.image,
                  price: e.price,
                  available: e.available,
                ))
            .toList();

        services.assignAll(availableServices);
        isLoading.value = false;
      },
      onError: (e) {
        loadServices(forceRefresh: false);
      },
    );
  }

  Future<void> loadServices({bool forceRefresh = true}) async {
    try {
      if (services.isEmpty) isLoading.value = true;
      if (forceRefresh) BookingService.clearCache();
      final data = await BookingService.getServices(forceRefresh: forceRefresh);
      services.assignAll(data.where((s) => s.available).toList());
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _servicesSub?.cancel();
    super.onClose();
  }

  void selectService(int index) {
    selectedIndex.value = index;
    _handleService(services[index]);
  }

  Future<void> _handleService(BookingServiceModel service) async {
    final type = _getServiceType(service);

    if (type == 'medical_device') {
      Get.to(
        () => const MedicalDevicesScreen(),
        transition: Transition.rightToLeftWithFade,
        duration: const Duration(milliseconds: 350),
      );
      return;
    }

    if (type == 'radiology') {
      Get.to(() => const RadiologyServicesScreen());
      return;
    }

    if (type == 'specialized') {
      await SpecializedCache.getData(); // warmup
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
        transition: Transition.rightToLeftWithFade,
        duration: const Duration(milliseconds: 350),
      );
      return;
    }

    if (type == 'direct') {
      isLoading.value = true;
      Map<String, dynamic> formattedAvailMap = {};
      try {
        // As requested by the user, both use Sleep_study_services document
        final doc = await FirebaseFirestore.instance
            .collection('service_day')
            .doc('Sleep_study_services')
            .get();
        final availMap =
            doc.data()?['availability_day'] as Map<String, dynamic>? ?? {};

        availMap.forEach((day, value) {
          if (value is Map) {
            final from = value['form'] ?? value['from'] ?? 9;
            final to = value['to'] ?? 21;
            final h1 = from.toString().padLeft(2, '0');
            final h2 = to.toString().padLeft(2, '0');
            formattedAvailMap[day.toString().toLowerCase()] = "$h1:00-$h2:00";
          }
        });
      } catch (e) {
        /* ignore */
      }
      isLoading.value = false;

      // Map to CosmeticCategoryModel so we can reuse CosmeticBookingPage
      final directModel = CosmeticCategoryModel(
        id: service.id,
        order: 0,
        nameMap: {
          'en': service.titleEn,
          'ar': service.titleAr,
          'he': service.titleHe,
        },
        descMap: {
          'en': service.descriptionEn,
          'ar': service.descriptionAr,
          'he': service.descriptionHe,
        },
        availabilityDay: formattedAvailMap,
        image: service.image,
        isActive: true,
        price: service.price, // Mapped correctly
      );

      Get.to(
        () => CosmeticBookingScreen(model: directModel),
        transition: Transition.rightToLeftWithFade,
        duration: const Duration(milliseconds: 350),
      );
      return;
    }

    // cosmetic
    Get.to(
      () => const CosmeticServicesScreen(),
      transition: Transition.rightToLeftWithFade,
      duration: const Duration(milliseconds: 350),
    );
  }

  String _getServiceType(BookingServiceModel service) {
    final id = service.id.toLowerCase();
    final title = service.titleEn.toLowerCase();
    final category = service.category.toLowerCase();

    if (id == 'medical_device' ||
        title.contains('medical device') ||
        category.contains('device')) {
      return 'medical_device';
    } else if (title.contains('radiology') || category.contains('diagnostics')) {
      return 'radiology';
    } else if (title.contains('cosmetic') || category.contains('aesthetics')) {
      return 'cosmetic';
    } else if (service.id == 'Sleep_study' ||
        service.id == 'pulmonary_function') {
      return 'direct';
    } else {
      return 'specialized';
    }
  }
}
