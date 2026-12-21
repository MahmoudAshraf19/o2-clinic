import 'package:flutter/material.dart';
import 'package:o2_clinic/features/booking/presentation/screens/booking_screen.dart';

/// Location/Live GPS tracking was removed per privacy & Play Console policy.
/// Redirects to the Clinic Booking & Services screen.
class OurLocationScreen extends StatelessWidget {
  const OurLocationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const BookingScreen(showBackButton: true);
  }
}
