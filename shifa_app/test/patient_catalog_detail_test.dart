import 'package:flutter_test/flutter_test.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/screens/patient/medicine_detail_screen.dart';
import 'package:shifa_app/screens/patient/notifications_screen.dart';

import 'support/test_support.dart';

void main() {
  testWidgets('medicine details show catalog facts and live pharmacy offers', (
    tester,
  ) async {
    FakeServer().on(
      'GET',
      '/medicines/5/offers',
      json: [
        {
          'pharmacyId': 1,
          'pharmacyName': 'Hope Pharmacy',
          'area': 'Ramallah',
          'price': 12.5,
          'available': true,
        },
      ],
    );

    await pumpScreen(
      tester,
      const MedicineDetailScreen(
        medicine: Medicine(
          id: '5',
          name: 'Test medicine',
          genericName: 'Active ingredient',
          strength: '500 mg',
          category: 'Pain relief',
          requiresPrescription: true,
          offerCount: 1,
        ),
      ),
      language: 'en',
    );

    expect(find.text('Test medicine'), findsOneWidget);
    expect(find.text('Active ingredient'), findsWidgets);
    expect(find.text('500 mg'), findsOneWidget);
    expect(find.text('Prescription required'), findsOneWidget);
    expect(find.text('Hope Pharmacy'), findsOneWidget);
    expect(find.text('12.50 ₪'), findsOneWidget);
  });

  testWidgets('notifications use the existing patient alerts endpoint', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer();
    server.on(
      'GET',
      '/alerts',
      json: [
        {
          'type': 'low_supply',
          'severity': 'warning',
          'scheduleId': 2,
          'medicineName': 'Daily medicine',
          'daysLeft': 1,
          'dosesRemaining': 2,
          'time': null,
        },
      ],
    );

    await pumpScreen(tester, const NotificationsScreen(), language: 'en');

    expect(server.calls('GET', '/alerts'), hasLength(1));
    expect(find.textContaining('Daily medicine'), findsOneWidget);
    expect(find.text('Reminders'), findsWidgets);
  });
}
