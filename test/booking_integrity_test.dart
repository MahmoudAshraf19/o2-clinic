import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:o2_clinic/common/utils/validators.dart';
import 'package:o2_clinic/core/theme/theme_controller.dart';
import 'package:o2_clinic/core/utils/name_utils.dart';
import 'package:o2_clinic/features/booking/data/models/booking_status.dart';
import 'package:o2_clinic/features/booking/data/models/fs_booking_model.dart';
import 'package:o2_clinic/features/booking/data/services/fs_bookings_firestore_service.dart';

void main() {
  group('BookingStatus canonical model', () {
    test('parses all canonical and legacy status strings', () {
      expect(BookingStatus.fromString('pending'), BookingStatus.pending);
      expect(BookingStatus.fromString('pending_price'), BookingStatus.pendingPrice);
      expect(BookingStatus.fromString('confirmed'), BookingStatus.upcoming);
      expect(BookingStatus.fromString('upcoming'), BookingStatus.upcoming);
      expect(BookingStatus.fromString('in_progress'), BookingStatus.inProgress);
      expect(BookingStatus.fromString('completed'), BookingStatus.completed);
      expect(BookingStatus.fromString('cancelled'), BookingStatus.cancelled);
      expect(BookingStatus.fromString('rejected'), BookingStatus.rejected);
      expect(BookingStatus.fromString('no_show'), BookingStatus.noShow);
      expect(
        BookingStatus.fromString('under_investigation'),
        BookingStatus.underInvestigation,
      );
    });

    test('enforces cancellation and rescheduling eligibility', () {
      expect(BookingStatus.upcoming.isCancellable, isTrue);
      expect(BookingStatus.pending.isCancellable, isTrue);
      expect(BookingStatus.completed.isCancellable, isFalse);
      expect(BookingStatus.inProgress.isCancellable, isFalse);
      expect(BookingStatus.cancelled.isCancellable, isFalse);
      expect(BookingStatus.rejected.isCancellable, isFalse);

      expect(BookingStatus.upcoming.isReschedulable, isTrue);
      expect(BookingStatus.completed.isReschedulable, isFalse);
      expect(BookingStatus.inProgress.isReschedulable, isFalse);
    });

    test('provides trilingual labels', () {
      for (final status in BookingStatus.values) {
        expect(status.labelEn.isNotEmpty, isTrue);
        expect(status.labelAr.isNotEmpty, isTrue);
        expect(status.labelHe.isNotEmpty, isTrue);
      }
    });
  });

  group('BookingCosmeticModel backward compatibility', () {
    test('parses canonical fields (cosmeticId, name_en, name_ar, name_he)', () {
      final model = BookingCosmeticModel.fromMap(
        map: {
          'cosmeticId': 'cos_laser_1',
          'name_en': 'Laser Hair Removal',
          'name_ar': 'إزالة الشعر بالليزر',
          'name_he': 'הסרת שיער בלייזר',
        },
      );
      expect(model.cosmeticId, 'cos_laser_1');
      expect(model.categoryId, 'cos_laser_1');
      expect(model.localizedName('en'), 'Laser Hair Removal');
      expect(model.localizedName('ar'), 'إزالة الشعر بالليزر');
      expect(model.localizedName('he'), 'הסרת שיער בלייזר');
    });

    test('parses legacy fields (categoryId, serviceName)', () {
      final model = BookingCosmeticModel.fromMap(
        map: {
          'categoryId': 'legacy_cat_2',
          'serviceName': 'Skin Peel',
        },
      );
      expect(model.categoryId, 'legacy_cat_2');
      expect(model.cosmeticId, 'legacy_cat_2');
      expect(model.localizedName('en'), 'Skin Peel');
    });
  });

  group('NameUtils', () {
    test('combines first and last name cleanly', () {
      expect(NameUtils.combine('Mahmoud', 'Ashraf'), 'Mahmoud Ashraf');
      expect(NameUtils.combine('  Mahmoud  ', '  '), 'Mahmoud');
      expect(
        NameUtils.combine('', '', fallbackFullName: 'Legacy User'),
        'Legacy User',
      );
    });

    test('splits legacy full name preserving multi-word surname', () {
      final parts = NameUtils.splitFullName('Mahmoud Ashraf El-Sayed');
      expect(parts.firstName, 'Mahmoud');
      expect(parts.lastName, 'Ashraf El-Sayed');
    });
  });

  group('Validators', () {
    test('accepts modern emails including + aliases and .clinic TLDs', () {
      expect(Validators.validateEmail('user+test@o2.clinic'), isNull);
      expect(Validators.validateEmail('patient@health.care'), isNull);
      expect(Validators.validateEmail('invalid-email'), isNotNull);
      expect(Validators.validateEmail(''), isNotNull);
    });

    test('validates phone numbers and passwords', () {
      expect(Validators.validatePhone('+972599999037'), isNull);
      expect(Validators.validatePhone('12345'), isNotNull);
      expect(Validators.validatePassword('123456'), isNull);
      expect(Validators.validatePassword('123'), isNotNull);
    });
  });

  group('ThemeController & Date Helpers', () {
    test('parses and serializes all ThemeModes', () {
      expect(ThemeController.parseThemeMode('dark'), ThemeMode.dark);
      expect(ThemeController.parseThemeMode('system'), ThemeMode.system);
      expect(ThemeController.parseThemeMode('light'), ThemeMode.light);
      expect(ThemeController.serializeThemeMode(ThemeMode.system), 'system');
    });

    test('formats booking date keys as YYYY-MM-DD', () {
      expect(
        BookingsFirestoreService.formatDate(DateTime(2026, 5, 3)),
        '2026-05-03',
      );
    });
  });
}
