import 'package:flutter_test/flutter_test.dart';
import 'package:o2_clinic/features/booking/data/services/slot_capacity_watcher.dart';

void main() {
  group('SlotCapacityWatcher.buildSlotKey', () {
    test('builds canonical slot keys matching reservationEngine.js', () {
      expect(
        SlotCapacityWatcher.buildSlotKey(
          type: 'imaging',
          resourceId: 'xray_chest',
          dateKey: '2026-12-22',
          timeSlot: '10:00 AM',
        ),
        'imaging__main__xray_chest__2026-12-22__10_00_am',
      );

      expect(
        SlotCapacityWatcher.buildSlotKey(
          type: 'cosmetic',
          resourceId: 'laser_1',
          dateKey: '2026-12-22',
          timeSlot: '02:00 PM',
        ),
        'cosmetic__main__laser_1__2026-12-22__02_00_pm',
      );

      expect(
        SlotCapacityWatcher.buildSlotKey(
          type: 'direct',
          resourceId: 'pulmonary_function',
          dateKey: '2026-12-22',
          timeSlot: '07:00 PM',
        ),
        'direct__main__pulmonary_function__2026-12-22__07_00_pm',
      );

      expect(
        SlotCapacityWatcher.buildSlotKey(
          type: 'direct',
          resourceId: 'Sleep_study',
          dateKey: '2026-12-22',
          timeSlot: '09:00 AM',
        ),
        'direct__main__sleep_study__2026-12-22__09_00_am',
      );
    });
  });
}
