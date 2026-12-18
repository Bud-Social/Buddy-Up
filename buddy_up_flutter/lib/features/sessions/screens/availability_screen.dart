import 'package:flutter/material.dart';

import '../../../shared/navigation/main_header.dart';
import '../widgets/availability_editor.dart';

/// The trainer's own availability: weekly phases with activity, mode,
/// duration, optional date range and rates.
class AvailabilityScreen extends StatelessWidget {
  const AvailabilityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: MainAppBar(title: 'My Availability'),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: AvailabilityEditor(),
      ),
    );
  }
}
