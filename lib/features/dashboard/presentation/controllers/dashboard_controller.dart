import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';

import '../../../../common/models/fs_doctor_model.dart';
import '../../../doctors/data/services/doctors_firestore_service.dart';
import '../../../services/data/models/fs_specialized_service_model.dart';
import '../../../services/data/services/fs_specialized_cache.dart';
import '../../data/models/dashboard_health_chip_model.dart';
import '../../data/models/dashboard_promo_model.dart';
import '../../data/models/dashboard_quick_action_model.dart';
import '../../data/models/dashboard_specialty_model.dart';
import '../../data/services/dashboard_service.dart';
import '../../../../core/localization/locale_controller.dart';

class DashboardController extends GetxController {
  DashboardController({
    required this.service,
    DoctorsFirestoreService? doctorsService,
  }) : _doctorsService = doctorsService ?? DoctorsFirestoreService();

  final DashboardService service;
  final DoctorsFirestoreService _doctorsService;

  final RxBool isLoading = true.obs;

  final RxList<DashboardPromoModel> promos = <DashboardPromoModel>[].obs;
  final RxList<DashboardQuickActionModel> quickActions =
      <DashboardQuickActionModel>[].obs;
  final List<DashboardQuickActionModel> _allQuickActions = [];
  Map<String, dynamic> _latestButtonsSettings = {};
  StreamSubscription? _buttonsSub;

  final RxList<DoctorModel> topDoctors = <DoctorModel>[].obs;
  final RxList<DoctorModel> upcomingDoctors = <DoctorModel>[].obs;
  final RxList<DashboardSpecialtyModel> specialties =
      <DashboardSpecialtyModel>[].obs;
  final RxList<DashboardHealthChipModel> healthChips =
      <DashboardHealthChipModel>[].obs;

  final RxList<SpecializedServiceModel> specializedServices =
      <SpecializedServiceModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    loadDashboard();
    _listenToButtonsSettings();

    // Listen for language changes to instantly update static UI translations
    final localeController = Get.find<LocaleController>();
    ever(localeController.rxLanguageCode, (_) {
      loadLocalStaticData();
    });
  }

  void _listenToButtonsSettings() {
    _buttonsSub = FirebaseFirestore.instance
        .collection('main_buttons_settings')
        .doc('buttons')
        .snapshots()
        .listen(
      (snapshot) {
        if (snapshot.exists && snapshot.data() != null) {
          _applyButtonsFilter(snapshot.data()!);
        } else {
          _applyButtonsFilter({});
        }
      },
      onError: (e) {
        // on error, keep default
      },
    );
  }

  void _applyButtonsFilter(Map<String, dynamic> settings) {
    _latestButtonsSettings = settings;
    if (_allQuickActions.isEmpty) return;

    if (settings.isEmpty) {
      quickActions.assignAll(_allQuickActions);
      return;
    }

    final filtered = _allQuickActions.where((item) {
      switch (item.id) {
        case 'location':
          return _getBool(settings, ['location_available', 'location']);
        case 'doctor':
          return _getBool(settings, ['search_available', 'doctor_available', 'doctor']);
        case 'radiology':
          return _getBool(settings, [
            'Book_xray_available',
            'book_xray_available',
            'radiology_available',
            'radiology'
          ]);
        case 'cosmetic':
          return _getBool(settings, [
            'cosmetic_available',
            'cosmetics_available',
            'cosmetic',
          ]);
        case 'lab':
          return _getBool(settings, ['lab_available', 'lab']);
        case 'medical_device':
          return _getBool(settings, [
            'medical_devices_available',
            'medical_device_available',
            'medical_device'
          ]);
        case 'appointments':
          return _getBool(settings, [
            'my_appointment_available',
            'my_appointments_available',
            'appointments_available',
            'appointments'
          ]);
        default:
          return true;
      }
    }).toList();

    quickActions.assignAll(filtered);
  }

  bool _getBool(Map<String, dynamic> settings, List<String> keys) {
    for (final key in keys) {
      if (settings.containsKey(key)) {
        final val = settings[key];
        if (val is bool) return val;
        if (val is String) return val.toLowerCase() == 'true';
        if (val is num) return val == 1;
      }
    }
    return true;
  }

  Future<void> loadLocalStaticData() async {
    final data = await service.getDashboardData();
    promos.assignAll(data.promos);
    _allQuickActions
      ..clear()
      ..addAll(data.quickActions);
    _applyButtonsFilter(_latestButtonsSettings);
    specialties.assignAll(data.specialties);
    healthChips.assignAll(data.healthChips);
  }

  @override
  void onClose() {
    _buttonsSub?.cancel();
    super.onClose();
  }

  Future<void> loadDashboard() async {
    isLoading.value = true;

    try {
      await loadLocalStaticData();

      final results = await Future.wait([
        _doctorsService.getTopRatedDoctors(),
        _doctorsService.getTheTopDoctors(),
        SpecializedCache.getData(),
      ]);

      topDoctors.assignAll(results[0] as List<DoctorModel>);
      upcomingDoctors.assignAll(results[1] as List<DoctorModel>);
      specializedServices.assignAll(results[2] as List<SpecializedServiceModel>);
    } catch (e) {
      topDoctors.clear();
      upcomingDoctors.clear();
      specializedServices.clear();
    } finally {
      isLoading.value = false;
    }
  }

  String getLocalizedSpecialty(String specialtyId, String langCode) {
    if (specialtyId.trim().isEmpty) return '';

    final normalizedTarget = specialtyId
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');

    for (final service in specializedServices) {
      final normalizedId = service.id
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]'), '');
      final normalizedEn = service.nameEn
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]'), '');

      if (normalizedId == normalizedTarget || normalizedEn == normalizedTarget) {
        return service.getLocalizedName(langCode);
      }
    }

    // Fuzzy token fallback (handles minor spelling drift like thoracic_sugery_endoscopy)
    final targetTokens = specialtyId
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 3)
        .toSet();
    if (targetTokens.isNotEmpty) {
      for (final service in specializedServices) {
        final cTokens = '${service.id} ${service.nameEn}'
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
            .trim()
            .split(RegExp(r'\s+'))
            .where((t) => t.length >= 3)
            .toSet();
        if (targetTokens.any((t) =>
            cTokens.contains(t) ||
            cTokens.any((c) => c.startsWith(t) || t.startsWith(c)))) {
          return service.getLocalizedName(langCode);
        }
      }
    }

    return specialtyId;
  }
}
