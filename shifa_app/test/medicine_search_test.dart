import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shifa_app/app/app_router.dart';
import 'package:shifa_app/l10n/app_locale.dart';
import 'package:shifa_app/services/api_client.dart';
import 'package:shifa_app/screens/patient/medicines_screen.dart';
import 'package:shifa_app/widgets/async_states.dart';

import 'support/test_support.dart';

const _searchViewports = <String, Size>{
  'phone': Size(390, 1200),
  'tablet': Size(768, 1200),
  'desktop': Size(1440, 1200),
};

void main() {
  testWidgets('submits supported search text and displays catalog facts', (
    tester,
  ) async {
    final server = FakeServer()
      ..on(
        'GET',
        '/medicines',
        json: [
          {
            'id': 5,
            'name': 'Pain relief',
            'genericName': 'Paracetamol',
            'strength': '500 mg',
            'category': 'Analgesic',
            'requiresPrescription': true,
            'offerCount': 2,
          },
        ],
      );

    await pumpScreen(tester, const MedicinesScreen(), language: 'en');
    expect(find.byTooltip('Clear search'), findsNothing);
    expect(find.text('Paracetamol'), findsOneWidget);
    expect(find.text('Strength: 500 mg'), findsOneWidget);
    expect(find.text('Analgesic'), findsOneWidget);
    expect(find.text('Prescription required'), findsOneWidget);
    expect(find.text('2 offers'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'para');
    await tester.pump();
    expect(find.byTooltip('Clear search'), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(server.requests.last.url.queryParameters['search'], 'para');
  });

  testWidgets('clears a no-match search back to the catalog empty state', (
    tester,
  ) async {
    final server = FakeServer()..on('GET', '/medicines', json: []);
    await pumpScreen(
      tester,
      const MedicinesScreen(query: 'unknown medicine'),
      language: 'en',
    );

    expect(find.text('No medicines match your search.'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    await tester.pumpAndSettle();

    expect(
      find.text('There are no medicines to show right now.'),
      findsOneWidget,
    );
    expect(server.calls('GET', '/medicines'), hasLength(2));
  });

  testWidgets('clear control appears with text and restores the full catalog', (
    tester,
  ) async {
    final server = FakeServer()..on('GET', '/medicines', json: []);
    await pumpScreen(tester, const MedicinesScreen(), language: 'en');

    expect(find.byTooltip('Clear search'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'para');
    await tester.pump();
    expect(find.byTooltip('Clear search'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '',
    );
    expect(find.byTooltip('Clear search'), findsNothing);
    expect(
      find.text('There are no medicines to show right now.'),
      findsOneWidget,
    );
    expect(server.calls('GET', '/medicines'), hasLength(2));
    expect(server.requests.last.url.queryParameters, isEmpty);
  });

  testWidgets('localizes API errors in English and retries successfully', (
    tester,
  ) async {
    final server = FakeServer()
      ..on('GET', '/medicines', json: {'error': 'unavailable'}, status: 503);

    await pumpScreen(
      tester,
      const MedicinesScreen(query: 'para'),
      language: 'en',
    );

    expect(find.text('Server error (503).'), findsOneWidget);
    expect(find.text('خطأ من الخادم (503).'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);

    server.on(
      'GET',
      '/medicines',
      json: [
        {
          'id': 5,
          'name': 'Pain relief',
          'genericName': 'Paracetamol',
          'strength': '500 mg',
          'category': 'Analgesic',
          'requiresPrescription': false,
          'offerCount': 1,
        },
      ],
    );
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Paracetamol'), findsOneWidget);
    expect(server.calls('GET', '/medicines'), hasLength(2));
  });

  testWidgets('localizes API errors in Arabic', (tester) async {
    FakeServer().on(
      'GET',
      '/medicines',
      json: {'error': 'unavailable'},
      status: 503,
    );

    await pumpScreen(
      tester,
      const MedicinesScreen(query: 'دواء'),
      language: 'ar',
    );

    expect(find.text('خطأ من الخادم (503).'), findsOneWidget);
    expect(find.text('Server error (503).'), findsNothing);
  });

  for (final viewport in _searchViewports.entries) {
    for (final language in ['ar', 'en']) {
      testWidgets(
        'search layout is visible without overflow on ${viewport.key} in $language',
        (tester) async {
          FakeServer().on(
            'GET',
            '/medicines',
            json: [
              {
                'id': 5,
                'name': 'Pain relief',
                'genericName': 'Paracetamol',
                'strength': '500 mg',
                'category': 'Analgesic',
                'requiresPrescription': false,
                'offerCount': 2,
              },
            ],
          );
          await pumpScreen(
            tester,
            const MedicinesScreen(query: 'para'),
            size: viewport.value,
            language: language,
          );

          final textDirection = Directionality.of(
            tester.element(find.byType(TextField).first),
          );
          expect(
            textDirection,
            language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(find.text('Pain relief'), findsOneWidget);
          expect(find.text('Paracetamol'), findsOneWidget);
          expect(
            find.byTooltip(language == 'ar' ? 'مسح البحث' : 'Clear search'),
            findsOneWidget,
          );
          expect(
            find.byTooltip(language == 'ar' ? 'بحث' : 'Search'),
            findsOneWidget,
          );

          final searchButton = find.byTooltip(
            language == 'ar' ? 'بحث' : 'Search',
          );
          final clearButton = find.byTooltip(
            language == 'ar' ? 'مسح البحث' : 'Clear search',
          );
          expect(tester.getSize(searchButton).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(searchButton).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(clearButton).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(clearButton).height, greaterThanOrEqualTo(48));
          final searchX = tester.getCenter(searchButton).dx;
          final clearX = tester.getCenter(clearButton).dx;
          expect(
            language == 'ar' ? clearX < searchX : clearX > searchX,
            isTrue,
          );

          final titleCenter = tester.getCenter(find.text('Pain relief'));
          final detailsCenter = tester.getCenter(
            find.text(language == 'ar' ? 'تفاصيل الدواء' : 'View details'),
          );
          if (viewport.value.width < 520) {
            expect(detailsCenter.dy, greaterThan(titleCenter.dy));
          } else {
            expect(
              language == 'ar'
                  ? detailsCenter.dx < titleCenter.dx
                  : detailsCenter.dx > titleCenter.dx,
              isTrue,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('shows a loading state while medicine search is pending', (
    tester,
  ) async {
    final responseGate = Completer<void>();
    ApiClient.httpClient = MockClient((_) async {
      await responseGate.future;
      return http.Response(jsonEncode([]), 200);
    });
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await AppLocale.instance.setLanguage('en');

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: AppLocale.instance,
        builder: (context, _) => LocaleScope(
          notifier: AppLocale.instance,
          child: MaterialApp(
            locale: AppLocale.instance.locale,
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            onGenerateRoute: AppRouter.onGenerateRoute,
            home: const MedicinesScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(LoadingBlock), findsOneWidget);

    responseGate.complete();
    await tester.pumpAndSettle();
    expect(
      find.text('There are no medicines to show right now.'),
      findsOneWidget,
    );
  });

  testWidgets('result details action navigates to the medicine detail screen', (
    tester,
  ) async {
    FakeServer()
      ..on(
        'GET',
        '/medicines',
        json: [
          {
            'id': 5,
            'name': 'Pain relief',
            'genericName': 'Paracetamol',
            'strength': '500 mg',
            'category': 'Analgesic',
            'requiresPrescription': false,
            'offerCount': 1,
          },
        ],
      )
      ..on(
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

    await pumpScreen(tester, const MedicinesScreen(), language: 'en');
    await tester.tap(find.text('View details'));
    await tester.pumpAndSettle();

    expect(find.text('Pharmacies and prices'), findsOneWidget);
    expect(find.text('Hope Pharmacy'), findsOneWidget);
  });
}
