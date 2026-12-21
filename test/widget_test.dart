import 'package:flutter_test/flutter_test.dart';
import 'package:o2_clinic/features/booking/data/models/booking_status.dart';

void main() {
  test('O2 Clinic smoke test — canonical booking statuses load', () {
    expect(BookingStatus.values.length, greaterThanOrEqualTo(9));
    expect(BookingStatus.fromString('upcoming').value, 'upcoming');
  });
}
