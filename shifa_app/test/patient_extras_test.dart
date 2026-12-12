import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shifa_app/models/cart_item.dart';
import 'package:shifa_app/models/medicine.dart';
import 'package:shifa_app/models/reminder.dart';
import 'package:shifa_app/screens/patient/checkout_screen.dart';
import 'package:shifa_app/screens/patient/delete_account_screen.dart';
import 'package:shifa_app/screens/patient/family_medication_organizer_screen.dart';
import 'package:shifa_app/screens/patient/favorites_screen.dart';
import 'package:shifa_app/screens/patient/guidelines_screen.dart';
import 'package:shifa_app/screens/patient/health_products_screen.dart';
import 'package:shifa_app/screens/patient/interaction_check_screen.dart';
import 'package:shifa_app/screens/patient/password_reset_screen.dart';
import 'package:shifa_app/screens/patient/pharmacy_directory_screen.dart';
import 'package:shifa_app/services/cart_store.dart';
import 'package:shifa_app/services/dose_reminder.dart';
import 'package:shifa_app/services/family_store.dart';
import 'package:shifa_app/services/favorites_store.dart';

import 'support/test_support.dart';

const _phone = Size(390, 780);

const _panadol = Medicine(
  id: '5',
  name: 'بنادول',
  genericName: 'Paracetamol',
  strength: '500 mg',
  category: 'مسكنات',
  requiresPrescription: false,
  offerCount: 0,
);

CartItem _item() => const CartItem(
  medicine: _panadol,
  unitPrice: 12,
  pharmacyName: 'صيدلية الأمل',
  pharmacyArea: 'نابلس',
  quantity: 2,
  pharmacyId: 1,
);

Future<void> _fill(WidgetTester tester, String label, String text) =>
    tester.enterText(find.widgetWithText(TextField, label), text);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _label(String generic, String text) => {
  'medicine': {'name': generic, 'searchedAs': generic},
  'sections': [
    {'key': 'interactions', 'title': {}, 'text': text, 'truncated': false},
  ],
};

void main() {
  setUp(signedOut);

  for (final (name, screen) in <(String, Widget)>[
    ('guidelines', const GuidelinesScreen()),
    ('health products', const HealthProductsScreen()),
    ('family organizer', const FamilyMedicationOrganizerScreen()),
    ('favorites', const FavoritesScreen()),
    ('interaction check', const InteractionCheckScreen()),
    ('password reset', const PasswordResetScreen()),
    ('delete account', const DeleteAccountScreen()),
  ]) {
    for (final language in ['ar', 'en']) {
      testWidgets('$name fits a phone ($language)', (tester) async {
        await pumpScreen(tester, screen, size: _phone, language: language);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the More sheet reaches the new pages on a short phone', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const GuidelinesScreen(),
      size: const Size(390, 640),
    );
    await tester.tap(find.text('المزيد'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('منتجات صحية وتجميلية'));
    expect(find.byType(HealthProductsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidelines give the ambulance number and the videos', (
    tester,
  ) async {
    await pumpScreen(tester, const GuidelinesScreen());
    await _tap(tester, find.text('متى تطلب المساعدة فورًا'));
    expect(find.textContaining('101'), findsOneWidget);
    expect(find.text('MedlinePlus'), findsNWidgets(5));
  });

  testWidgets('family organizer keeps what was entered', (tester) async {
    await pumpScreen(tester, const FamilyMedicationOrganizerScreen());
    await _tap(tester, find.text('إضافة أول فرد'));
    await _fill(tester, 'الاسم', 'سعيد');
    await _tap(tester, find.widgetWithText(FilledButton, 'إضافة'));
    await _tap(tester, find.byTooltip('إضافة موعد'));
    await _fill(tester, 'اسم الدواء', 'دواء الضغط');
    await _fill(tester, 'الموعد كما هو مكتوب', '08:00');
    await _fill(tester, 'المصدر (وصفة أو ملصق)', 'الوصفة');
    await _tap(tester, find.widgetWithText(FilledButton, 'إضافة'));
    await _tap(tester, find.text('تم أخذه الآن'));

    final saved = await FamilyStore.load('guest');
    expect(saved.single.name, 'سعيد');
    expect(saved.single.plans.single.time, '08:00');
    expect(saved.single.doses.single.medicineName, 'دواء الضغط');
    // Another account on the same device does not see it.
    expect(await FamilyStore.load('2'), isEmpty);
  });

  test('the cart survives a reload', () async {
    SharedPreferences.setMockInitialValues({});
    final cart = CartStore.instance;
    addTearDown(cart.reset);
    cart.reset();
    await cart.restore();
    cart.addOrIncrement(
      medicine: _panadol,
      offer: const PharmacyOffer(
        pharmacyId: 1,
        pharmacyName: 'صيدلية الأمل',
        area: 'نابلس',
        price: 12,
        available: true,
      ),
    );
    await Future<void>.delayed(Duration.zero);

    cart.reset(); // as if the page were reloaded
    await cart.restore();
    expect(cart.items.single.medicine.name, 'بنادول');
    expect(cart.items.single.unitPrice, 12);

    cart.clear();
    await Future<void>.delayed(Duration.zero);
    cart.reset();
    await cart.restore();
    expect(cart.items, isEmpty);
  });

  testWidgets('pharmacies can be searched by name and starred', (tester) async {
    FakeServer().on(
      'GET',
      '/pharmacies',
      json: [
        pharmacyJson(id: 1),
        {...pharmacyJson(id: 2), 'name': 'صيدلية النور'},
      ],
    );
    await pumpScreen(tester, const PharmacyDirectoryScreen());

    // Typed without the hamza.
    await _fill(tester, 'ابحث باسم الصيدلية', 'الامل');
    await tester.pumpAndSettle();
    expect(find.text('صيدلية الأمل'), findsOneWidget);
    expect(find.text('صيدلية النور'), findsNothing);

    await _fill(tester, 'ابحث باسم الصيدلية', '');
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('المفضلة').last);
    expect(FavoritesStore.instance.hasPharmacy(2), isTrue);
    addTearDown(() => FavoritesStore.instance.togglePharmacy(2));
    await _tap(tester, find.widgetWithText(FilterChip, 'المفضلة'));
    expect(find.text('صيدلية النور'), findsOneWidget);
    expect(find.text('صيدلية الأمل'), findsNothing);

    // No server data about services, so those filters cannot be picked.
    final chip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'مطاعيم'),
    );
    expect(chip.onSelected, isNull);
  });

  testWidgets('favorite medicines are listed and can be removed', (
    tester,
  ) async {
    await pumpScreen(tester, const FavoritesScreen());
    await FavoritesStore.instance.toggleMedicine(_panadol);
    await tester.pumpAndSettle();
    expect(find.text('بنادول'), findsOneWidget);

    await FavoritesStore.instance.restore();
    expect(FavoritesStore.instance.hasMedicine('5'), isTrue);

    await _tap(tester, find.byTooltip('إزالة من المفضلة'));
    expect(find.text('لا توجد أدوية مفضلة بعد.'), findsOneWidget);
  });

  testWidgets('checkout says how to pay', (tester) async {
    await signInAs('patient');
    FakeServer().on('GET', '/pharmacies/1', json: pharmacyJson());
    final cart = CartStore.preview([_item()]);
    await pumpScreen(tester, CheckoutScreen(items: cart.items, cart: cart));
    expect(find.text('الدفع نقدًا عند الاستلام'), findsOneWidget);
  });

  group('dose notifications', () {
    TodayDose dose(String time, {String status = 'pending'}) => TodayDose(
      scheduleId: time.hashCode,
      medicineName: 'دواء',
      time: time,
      status: status,
      overdue: false,
    );

    test('announce each due dose once', () async {
      SharedPreferences.setMockInitialValues({});
      await signInAs('patient');
      final shown = <String>[];
      final reminder = DoseReminder(
        supported: true,
        askPermission: () async => true,
        show: (_, body) => shown.add(body),
        todaysDoses: () async => [
          dose('08:00'),
          dose('09:30'), // not yet
          dose('06:00'), // long gone
          dose('08:10', status: 'taken'),
        ],
      );
      addTearDown(reminder.dispose);
      await reminder.setEnabled(true);
      shown.clear(); // whatever the real clock made due
      final now = DateTime(2030, 1, 1, 8, 15);
      await reminder.check(now);
      await reminder.check(now);
      expect(shown, ['دواء · 08:00']);
    });

    test('stay off when the browser refuses', () async {
      final reminder = DoseReminder(
        supported: true,
        askPermission: () async => false,
        todaysDoses: () async => const [],
      );
      addTearDown(reminder.dispose);
      expect(await reminder.setEnabled(true), isFalse);
      expect(reminder.enabled, isFalse);
    });
  });

  test('only whole words count as a mention', () {
    const text = 'Avoid with warfarin. Aspirinate is unrelated.';
    expect(sentencesNaming(text, 'warfarin'), ['Avoid with warfarin.']);
    expect(sentencesNaming(text, 'aspirin'), isEmpty);
  });

  testWidgets('interaction check points out a mention and never says safe', (
    tester,
  ) async {
    await signInAs('patient');
    final server = FakeServer()
      ..on('GET', '/medicines', json: [])
      ..on(
        'GET',
        '/assistant/search',
        builder: (request) =>
            request.url.queryParameters['name'] == 'ibuprofen'
            ? _label('ibuprofen', 'Bleeding risk with warfarin.')
            : _label('warfarin', 'See other anticoagulants.'),
      );
    await pumpScreen(tester, const InteractionCheckScreen());
    await _fill(tester, 'الدواء 1', 'ibuprofen');
    await _fill(tester, 'الدواء 2', 'warfarin');
    await _tap(tester, find.text('افحص'));

    expect(find.textContaining('نشرة ibuprofen تذكر warfarin'), findsOneWidget);
    expect(find.textContaining('الجزء المقصوص لم يُفحص'), findsNothing);
    expect(
      server.calls('GET', '/assistant/search').first.url.queryParameters['topic'],
      'interactions',
    );
  });

  testWidgets('a shortened label is reported as only partly checked', (
    tester,
  ) async {
    await signInAs('patient');
    final long = _label('x', 'Many drugs…');
    (long['sections'] as List).first['truncated'] = true;
    FakeServer()
      ..on('GET', '/medicines', json: [])
      ..on('GET', '/assistant/search', json: long);
    await pumpScreen(tester, const InteractionCheckScreen());
    await _fill(tester, 'الدواء 1', 'aaa');
    await _fill(tester, 'الدواء 2', 'bbb');
    await _tap(tester, find.text('افحص'));
    expect(find.textContaining('الجزء المقصوص لم يُفحص'), findsOneWidget);
  });

  testWidgets('a label that could not be fetched is reported as not checked', (
    tester,
  ) async {
    await signInAs('patient');
    FakeServer().on('GET', '/medicines', json: []);
    await pumpScreen(tester, const InteractionCheckScreen());
    await _fill(tester, 'الدواء 1', 'aaa');
    await _fill(tester, 'الدواء 2', 'bbb');
    await _tap(tester, find.text('افحص'));
    expect(find.textContaining('لم يُفحص هذا الدواء'), findsNWidgets(2));
    expect(find.textContaining('لا يعني أن الجمع آمن'), findsOneWidget);
  });

  testWidgets('password reset never claims to have changed anything', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const PasswordResetScreen(initialEmail: 'a@b.test'),
    );
    await _tap(tester, find.text('التالي'));
    await _fill(tester, 'رمز التحقق', '123456');
    await _fill(tester, 'كلمة المرور الجديدة', 'longpassword');
    await _fill(tester, 'تأكيد كلمة المرور', 'longpassword');
    await _tap(tester, find.text('تغيير كلمة المرور'));
    expect(find.textContaining('لم تتغير كلمة المرور'), findsOneWidget);
  });

  testWidgets('deleting needs confirmation and says nothing was deleted', (
    tester,
  ) async {
    await pumpScreen(tester, const DeleteAccountScreen());
    final button = find.widgetWithText(FilledButton, 'حذف حسابي');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await _tap(tester, find.byType(Checkbox));
    await _tap(tester, button);
    expect(find.textContaining('لم يُحذف حسابك'), findsOneWidget);
  });
}
