import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shifa_app/l10n/app_locale.dart';
import 'package:shifa_app/screens/pharmacy_admin/dashboard_screen.dart';
import 'package:shifa_app/screens/pharmacy_admin/pharmacy_order_screen.dart';
import 'package:shifa_app/screens/platform_admin/overview_screen.dart';
import 'package:shifa_app/services/admin_api.dart';
import 'package:shifa_app/services/api_client.dart';
import 'package:shifa_app/widgets/admin_widgets.dart';
import 'package:shifa_app/widgets/async_states.dart';

import 'support/test_support.dart';

Uint8List _minimalPdfBytes() {
  final output = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];

  void addObject(int id, String body) {
    offsets.add(utf8.encode(output.toString()).length);
    output
      ..write('$id 0 obj\n')
      ..write(body)
      ..write('\nendobj\n');
  }

  addObject(1, '<< /Type /Catalog /Pages 2 0 R >>');
  addObject(2, '<< /Type /Pages /Kids [3 0 R] /Count 1 >>');
  addObject(
    3,
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 200] '
    '/Resources << >> /Contents 4 0 R >>',
  );
  addObject(4, '<< /Length 0 >>\nstream\n\nendstream');
  final xrefOffset = utf8.encode(output.toString()).length;
  output
    ..write('xref\n0 5\n0000000000 65535 f \n')
    ..writeAll(
      offsets.map(
        (offset) => '${offset.toString().padLeft(10, '0')} 00000 n \n',
      ),
    )
    ..write('trailer\n<< /Root 1 0 R /Size 5 >>\n')
    ..write('startxref\n$xrefOffset\n%%EOF');
  return Uint8List.fromList(utf8.encode(output.toString()));
}

class _TrackedPdfDocument extends PdfDocument {
  _TrackedPdfDocument()
    : super(
        sourceName: 'test.pdf',
        id: 'test-document-${_nextId++}',
        pagesCount: 1,
      );

  static int _nextId = 0;
  int closeCalls = 0;
  @override
  Future<PdfPage> getPage(
    int pageNumber, {
    bool autoCloseAndroid = false,
  }) async => throw UnimplementedError(
    'The injected test viewer does not render pages.',
  );

  @override
  Future<void> close() async {
    if (!isClosed) {
      isClosed = true;
      closeCalls++;
    }
  }

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => identityHashCode(this);
}

void _mockPdfOrder(
  FakeServer server, {
  Uint8List? fileBytes,
  int fileStatus = 200,
  Object? fileError,
}) {
  server
    ..on(
      'GET',
      '/pharmacy-admin/orders/7',
      json: orderJson(
        status: 'awaiting_prescription',
        needsPrescription: true,
        prescriptions: [
          {
            'id': 1,
            'originalName': 'rx.pdf',
            'mimeType': 'application/pdf',
            'status': 'pending',
          },
        ],
      ),
    )
    ..on(
      'GET',
      '/prescriptions/1/file',
      bytes: fileBytes,
      status: fileStatus,
      json: fileError,
    );
}

Map<String, dynamic> _summary({bool platform = false}) => {
  'range': {'from': '2026-10-01', 'to': '2026-10-30'},
  'orders': {
    'total': 7,
    'byStatus': {
      'completed': 2,
      'cancelled': 1,
      'rejected': 1,
      'pending': 2,
      'awaiting_prescription': 1,
    },
  },
  'revenue': 65.0,
  'itemsRevenue': 60.0,
  'deliveryFees': 5.0,
  'averageOrderValue': 32.5,
  'cancellationRate': 0.286,
  'completedByFulfillment': {
    'pickup': {'orders': 1, 'revenue': 50.0},
    'delivery': {'orders': 1, 'revenue': 15.0},
  },
  'ratings': {'count': 2, 'average': 4.0},
  'prescriptionsReviewed': {'approved': 1, 'rejected': 1},
  if (platform)
    'platform': {
      'users': {
        'total': 5,
        'new': 2,
        'byRole': {'patient': 3, 'pharmacy_admin': 1, 'platform_admin': 1},
      },
      'pharmacies': {'total': 3, 'withCompletedOrders': 2},
      'medicinesInCatalog': 3,
      'donations': {
        'submitted': 2,
        'byStatus': {
          'pending_review': 1,
          'under_review': 0,
          'preliminarily_accepted': 1,
          'rejected': 0,
        },
      },
    },
};

Map<String, dynamic> _donation({String status = 'pending_review'}) => {
  'id': 4,
  'donorName': 'سارة',
  'medicineName': 'باراسيتامول',
  'strength': '500 ملغ',
  'form': 'أقراص',
  'quantity': '2 علب',
  'expiryDate': '2027-05-01',
  'storageConditions': 'مكان جاف',
  'notes': null,
  'approximateArea': 'رام الله',
  'hasPhoto': false,
  'status': status,
  'reviewNote': null,
  'createdAt': '2026-10-30T10:00:00.000Z',
};

/// Everything the pharmacy dashboard asks for when it opens.
FakeServer _pharmacyServer() => FakeServer()
  ..on('GET', '/pharmacy-admin/pharmacy', json: pharmacyJson())
  ..on('GET', '/pharmacy-admin/inventory/forecast', json: {'windowDays': 30, 'recentDays': 7, 'items': []})
  ..on(
    'GET',
    '/pharmacy-admin/alerts',
    json: {
      'summary': {'pendingOrders': 2, 'prescriptionsToReview': 1},
      'alerts': [
        {
          'medicineId': 1,
          'name': 'باراسيتامول',
          'type': 'low_stock',
          'severity': 'warning',
          'quantity': 3,
          'lowStockThreshold': 5,
          'expiryDate': null,
        },
        {
          'medicineId': 2,
          'name': 'أموكسيسيلين',
          'type': 'expired',
          'severity': 'urgent',
          'quantity': 10,
          'lowStockThreshold': 5,
          'expiryDate': '2026-10-27',
          'daysLeft': -3,
        },
      ],
    },
  )
  ..on('GET', '/pharmacy-admin/reports/summary', json: _summary())
  ..on(
    'GET',
    '/pharmacy-admin/reports/sales-by-day',
    json: [
      {'date': '2026-10-29', 'orders': 1, 'completed': 1, 'revenue': 20.0},
      {'date': '2026-10-30', 'orders': 3, 'completed': 1, 'revenue': 45.0},
    ],
  )
  ..on(
    'GET',
    '/pharmacy-admin/reports/top-medicines',
    json: [
      {
        'medicineId': 1,
        'name': 'باراسيتامول',
        'strength': '500 ملغ',
        'units': 4,
        'revenue': 40.0,
        'orders': 2,
      },
    ],
  );

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(ListTile, label));
  await tester.pumpAndSettle();
}

Future<void> _pumpWithoutSettling(
  WidgetTester tester,
  Widget screen, {
  String language = 'en',
  Size size = const Size(1100, 1200),
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await AppLocale.instance.setLanguage(language);
  addTearDown(() => AppLocale.instance.setLanguage('ar'));
  await tester.pumpWidget(
    ListenableBuilder(
      listenable: AppLocale.instance,
      builder: (context, _) => LocaleScope(
        notifier: AppLocale.instance,
        child: MaterialApp(
          locale: AppLocale.instance.locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: screen,
        ),
      ),
    ),
  );
  await tester.pump();
}

http.Response _jsonResponse(Object? value, {int status = 200}) => http.Response(
  jsonEncode(value),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

Widget _fakePdfViewer(BuildContext context, PdfControllerPinch controller) =>
    const SizedBox(key: Key('prescription-pdf-viewer'));

class _PdfOpenSignals {
  final loaderStarted = Completer<void>();
  final documentLoaded = Completer<void>();
  final viewerBuilt = Completer<void>();
}

void _signal(Completer<void> signal) {
  if (!signal.isCompleted) signal.complete();
}

Future<void> _pumpUntilPdfStage(
  WidgetTester tester,
  bool Function() reached,
  String stage,
) async {
  const maxPumps = 30;
  for (var pump = 0; pump < maxPumps && !reached(); pump++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(
    reached(),
    isTrue,
    reason: 'Timed out waiting for PDF stage: $stage ($maxPumps pumps).',
  );
}

Future<void> _pumpUntilPdfSignal(
  WidgetTester tester,
  Completer<void> signal,
  String stage,
) => _pumpUntilPdfStage(tester, () => signal.isCompleted, stage);

/// Hosts a dashboard section the way the dashboard does: inside a scrolling page.
Widget _hosted(Widget section) =>
    Scaffold(body: SingleChildScrollView(child: section));

void main() {
  group('pharmacy dashboard', () {
    testWidgets('only a pharmacy manager can open it', (tester) async {
      await signInAs('patient');
      FakeServer();
      await pumpScreen(tester, const PharmacistDashboardScreen());
      expect(
        find.text('هذه الصفحة غير متاحة لنوع حسابك الحالي.'),
        findsOneWidget,
      );
    });

    testWidgets('a signed-out visitor is asked to sign in', (tester) async {
      signedOut();
      FakeServer();
      await pumpScreen(tester, const PharmacistDashboardScreen());
      expect(find.text('سجّل الدخول للمتابعة'), findsOneWidget);
    });

    testWidgets(
      'the overview shows what needs attention and the stock alerts',
      (tester) async {
        await signInAs('pharmacy_admin');
        _pharmacyServer();
        await pumpScreen(tester, const PharmacistDashboardScreen());

        expect(find.text('صيدلية الأمل'), findsOneWidget);
        expect(find.text('طلبات بانتظار قرارك'), findsOneWidget);
        expect(find.text('2'), findsWidgets);
        expect(find.text('وصفات للمراجعة'), findsOneWidget);
        expect(find.text('65.00 ₪'), findsOneWidget);
        expect(find.text('باراسيتامول قليل: بقي 3.'), findsOneWidget);
        expect(
          find.text('أموكسيسيلين منتهي الصلاحية منذ 3 يوم.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('the pharmacy shell adapts across viewport sizes and locales', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      for (final language in ['ar', 'en']) {
        for (final size in [
          const Size(390, 900),
          const Size(768, 1024),
          const Size(1440, 1000),
        ]) {
          _pharmacyServer();
          await pumpScreen(
            tester,
            const PharmacistDashboardScreen(),
            size: size,
            language: language,
          );

          expect(
            Directionality.of(
              tester.element(find.byType(PharmacistDashboardScreen)),
            ),
            language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
          if (size.width < 760) {
            expect(find.byType(NavigationBar), findsOneWidget);
          } else if (size.width < 900) {
            expect(find.byType(NavigationRail), findsOneWidget);
          } else {
            expect(find.byType(NavigationBar), findsNothing);
            expect(find.byType(NavigationRail), findsNothing);
          }
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('alerts remain available when the report summary fails', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      _pharmacyServer().on(
        'GET',
        '/pharmacy-admin/reports/summary',
        status: 503,
        json: {'error': 'reports temporarily unavailable'},
      );
      await pumpScreen(
        tester,
        const PharmacistDashboardScreen(),
        language: 'en',
      );

      expect(find.text('Stock alerts'), findsOneWidget);
      expect(find.text('Orders waiting for you'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('report summary remains available when alerts fail', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      _pharmacyServer().on(
        'GET',
        '/pharmacy-admin/alerts',
        status: 503,
        json: {'error': 'alerts temporarily unavailable'},
      );
      await pumpScreen(
        tester,
        const PharmacistDashboardScreen(),
        language: 'en',
      );

      expect(find.text('Revenue, last 30 days'), findsOneWidget);
      expect(find.text('65.00 ₪'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('orders: lists pending orders, then confirms one', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on(
          'GET',
          '/pharmacy-admin/orders',
          json: [
            {
              'id': 7,
              'status': 'pending',
              'fulfillment': 'pickup',
              'total': 30.0,
              'createdAt': '2026-10-30T10:00:00.000Z',
              'customerName': 'سارة',
              'itemCount': 2,
              'pendingPrescriptions': 0,
            },
          ],
        )
        ..on(
          'GET',
          '/pharmacy-admin/orders/7',
          json: orderJson(
            status: 'pending',
            nextStatuses: ['confirmed', 'rejected'],
          ),
        )
        ..on(
          'PATCH',
          '/pharmacy-admin/orders/7/status',
          json: orderJson(
            status: 'confirmed',
            nextStatuses: ['preparing', 'rejected'],
          ),
        );
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'الطلبات');

      expect(
        server
            .calls('GET', '/pharmacy-admin/orders')
            .single
            .url
            .queryParameters,
        {'status': 'pending'},
      );
      expect(find.textContaining('طلب رقم 7 · سارة'), findsOneWidget);
      await tester.tap(find.textContaining('طلب رقم 7 · سارة'));
      await tester.pumpAndSettle();

      // The order page offers exactly the steps the server allows.
      expect(find.text('تأكيد الطلب'), findsOneWidget);
      expect(find.text('رفض الطلب'), findsOneWidget);
      expect(find.text('بدء التجهيز'), findsNothing);

      await tester.tap(find.text('تأكيد الطلب'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(
          server.calls('PATCH', '/pharmacy-admin/orders/7/status').single,
        ),
        {'status': 'confirmed'},
      );
    });

    testWidgets('orders: rejecting needs a confirmation', (tester) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on(
          'GET',
          '/pharmacy-admin/orders',
          json: [
            {
              'id': 7,
              'status': 'pending',
              'fulfillment': 'pickup',
              'total': 30.0,
              'createdAt': '2026-10-30T10:00:00.000Z',
              'customerName': 'سارة',
              'itemCount': 1,
              'pendingPrescriptions': 0,
            },
          ],
        )
        ..on(
          'GET',
          '/pharmacy-admin/orders/7',
          json: orderJson(
            status: 'pending',
            nextStatuses: ['confirmed', 'rejected'],
          ),
        )
        ..on(
          'PATCH',
          '/pharmacy-admin/orders/7/status',
          json: orderJson(status: 'rejected'),
        );
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'الطلبات');
      await tester.tap(find.textContaining('طلب رقم 7'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'رفض الطلب'));
      await tester.pumpAndSettle();
      expect(server.calls('PATCH', '/pharmacy-admin/orders/7/status'), isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'رفض الطلب'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(
          server.calls('PATCH', '/pharmacy-admin/orders/7/status').single,
        ),
        {'status': 'rejected'},
      );
    });

    testWidgets(
      'orders: approves a prescription, and rejecting one needs a reason',
      (tester) async {
        await signInAs('pharmacy_admin');
        final server = _pharmacyServer()
          ..on(
            'GET',
            '/pharmacy-admin/orders',
            json: [
              {
                'id': 7,
                'status': 'awaiting_prescription',
                'fulfillment': 'pickup',
                'total': 30.0,
                'createdAt': '2026-10-30T10:00:00.000Z',
                'customerName': 'سارة',
                'itemCount': 1,
                'pendingPrescriptions': 1,
              },
            ],
          )
          ..on(
            'GET',
            '/pharmacy-admin/orders/7',
            json: orderJson(
              status: 'awaiting_prescription',
              needsPrescription: true,
              prescriptions: [prescriptionJson()],
              nextStatuses: ['rejected'],
            ),
          )
          ..on(
            'POST',
            '/pharmacy-admin/orders/7/prescriptions/1/review',
            json: orderJson(status: 'pending'),
          )
          ..on(
            'GET',
            '/prescriptions/1/file',
            bytes: base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR4nGNgYAAAAAMAASsJTYQAAAAASUVORK5CYII=',
            ),
          );
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'الطلبات');
        await tester.tap(find.widgetWithText(ChoiceChip, 'الكل'));
        await tester.pumpAndSettle();
        expect(find.text('وصفة بانتظار المراجعة'), findsOneWidget);
        await tester.tap(find.textContaining('طلب رقم 7'));
        await tester.pumpAndSettle();

        // Opening an existing image prescription still downloads and displays the image.
        await tester.tap(find.byIcon(Icons.visibility_outlined));
        await tester.pumpAndSettle();
        expect(find.byType(Image), findsOneWidget);
        expect(
          server
              .calls('GET', '/prescriptions/1/file')
              .single
              .headers['Authorization'],
          'Bearer test-token',
        );
        expect(
          server.calls(
            'POST',
            '/pharmacy-admin/orders/7/prescriptions/1/review',
          ),
          isEmpty,
        );
        await tester.tap(find.byKey(const Key('prescription-viewer-close')));
        await tester.pumpAndSettle();

        // A rejection must say why.
        await tester.tap(find.widgetWithText(OutlinedButton, 'رفض').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('رفض الوصفة'));
        await tester.pumpAndSettle();
        expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
        expect(
          server.calls(
            'POST',
            '/pharmacy-admin/orders/7/prescriptions/1/review',
          ),
          isEmpty,
        );
        await tester.enterText(find.byType(TextField).last, 'الصورة غير واضحة');
        await tester.tap(find.text('رفض الوصفة'));
        await tester.pumpAndSettle();
        expect(
          server.jsonOf(
            server
                .calls(
                  'POST',
                  '/pharmacy-admin/orders/7/prescriptions/1/review',
                )
                .single,
          ),
          {'decision': 'rejected', 'note': 'الصورة غير واضحة'},
        );

        await tester.tap(find.text('موافقة'));
        await tester.pumpAndSettle();
        expect(
          server.jsonOf(
            server
                .calls(
                  'POST',
                  '/pharmacy-admin/orders/7/prescriptions/1/review',
                )
                .last,
          ),
          {'decision': 'approved'},
        );
      },
    );

    testWidgets('PDF prescription opens from authenticated file bytes', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = FakeServer();
      _mockPdfOrder(server, fileBytes: _minimalPdfBytes());
      final document = _TrackedPdfDocument();
      Uint8List? openedBytes;
      final signals = _PdfOpenSignals();

      await pumpScreen(
        tester,
        PharmacyOrderScreen(
          orderId: 7,
          pdfDocumentLoader: (bytes) {
            _signal(signals.loaderStarted);
            openedBytes = bytes;
            return Future<PdfDocument>.value(document)
                .whenComplete(() => _signal(signals.documentLoaded));
          },
          pdfViewerBuilder: (context, controller) {
            _signal(signals.viewerBuilt);
            return _fakePdfViewer(context, controller);
          },
        ),
      );
      await tester.tap(find.byIcon(Icons.picture_as_pdf_outlined));
      await tester.pump();

      await _pumpUntilPdfStage(
        tester,
        () => server.calls('GET', '/prescriptions/1/file').isNotEmpty,
        'authenticated prescription download request recorded',
      );
      expect(
        server
            .calls('GET', '/prescriptions/1/file')
            .single
            .headers['Authorization'],
        'Bearer test-token',
      );
      await _pumpUntilPdfSignal(
        tester,
        signals.loaderStarted,
        'document loader started',
      );
      expect(openedBytes, isNotNull);
      expect(String.fromCharCodes(openedBytes!.take(5)), '%PDF-');
      await _pumpUntilPdfSignal(
        tester,
        signals.documentLoaded,
        'document loader completed successfully',
      );
      await _pumpUntilPdfSignal(
        tester,
        signals.viewerBuilt,
        'fake viewer builder invoked',
      );
      await tester.pump();
      expect(find.byKey(const Key('prescription-pdf-viewer')), findsOneWidget);
      expect(
        server.calls('POST', '/pharmacy-admin/orders/7/prescriptions/1/review'),
        isEmpty,
      );

      await tester.tap(find.byKey(const Key('prescription-viewer-close')));
      await tester.pump();
      await _pumpUntilPdfStage(
        tester,
        () => document.closeCalls == 1,
        'document closed after viewer dialog dismissal',
      );
      expect(document.closeCalls, 1);
    });

    testWidgets('late PDF document closes if its dialog was dismissed', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = FakeServer();
      _mockPdfOrder(server, fileBytes: _minimalPdfBytes());
      final pendingDocument = Completer<PdfDocument>();
      var loaderCalled = false;

      await pumpScreen(
        tester,
        PharmacyOrderScreen(
          orderId: 7,
          pdfDocumentLoader: (_) {
            loaderCalled = true;
            return pendingDocument.future;
          },
          pdfViewerBuilder: _fakePdfViewer,
        ),
      );
      await tester.tap(find.byIcon(Icons.picture_as_pdf_outlined));
      for (var i = 0; i < 10 && !loaderCalled; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(loaderCalled, isTrue);

      await tester.tap(find.byKey(const Key('prescription-viewer-close')));
      await tester.pump();
      await _pumpUntilPdfStage(
        tester,
        () => find
            .byKey(const Key('prescription-viewer-close'))
            .evaluate()
            .isEmpty,
        'viewer dialog dismissed before late document completion',
      );
      final document = _TrackedPdfDocument();
      pendingDocument.complete(document);
      await tester.pump();
      await _pumpUntilPdfStage(
        tester,
        () => document.closeCalls == 1,
        'late document closed after dialog disposal',
      );

      expect(document.closeCalls, 1);
      expect(tester.takeException(), isNull);
      expect(
        server.calls('POST', '/pharmacy-admin/orders/7/prescriptions/1/review'),
        isEmpty,
      );
    });

    testWidgets('a PDF can be reopened after its prior document is closed', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = FakeServer();
      _mockPdfOrder(server, fileBytes: _minimalPdfBytes());
      final documents = [_TrackedPdfDocument(), _TrackedPdfDocument()];
      final signals = [_PdfOpenSignals(), _PdfOpenSignals()];
      var opened = 0;
      var activeOpen = 0;

      await pumpScreen(
        tester,
        PharmacyOrderScreen(
          orderId: 7,
          pdfDocumentLoader: (_) {
            final currentSignals = signals[activeOpen];
            _signal(currentSignals.loaderStarted);
            final document = documents[opened++];
            return Future<PdfDocument>.value(document)
                .whenComplete(() => _signal(currentSignals.documentLoaded));
          },
          pdfViewerBuilder: (context, controller) {
            _signal(signals[activeOpen].viewerBuilt);
            return _fakePdfViewer(context, controller);
          },
        ),
      );

      for (var index = 0; index < documents.length; index++) {
        activeOpen = index;
        final document = documents[index];
        await tester.tap(find.byIcon(Icons.picture_as_pdf_outlined));
        await tester.pump();
        await _pumpUntilPdfStage(
          tester,
          () => server.calls('GET', '/prescriptions/1/file').length > index,
          'download request recorded for reopen ${index + 1}',
        );
        await _pumpUntilPdfSignal(
          tester,
          signals[index].loaderStarted,
          'document loader started for reopen ${index + 1}',
        );
        await _pumpUntilPdfSignal(
          tester,
          signals[index].documentLoaded,
          'document loader completed for reopen ${index + 1}',
        );
        await _pumpUntilPdfSignal(
          tester,
          signals[index].viewerBuilt,
          'fake viewer builder invoked for reopen ${index + 1}',
        );
        await tester.pump();
        expect(
          find.byKey(const Key('prescription-pdf-viewer')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('prescription-viewer-close')));
        await tester.pump();
        await _pumpUntilPdfStage(
          tester,
          () => document.closeCalls == 1,
          'document closed after reopen ${index + 1} dialog dismissal',
        );
        expect(document.closeCalls, 1);
      }

      expect(server.calls('GET', '/prescriptions/1/file'), hasLength(2));
      expect(
        server.calls('POST', '/pharmacy-admin/orders/7/prescriptions/1/review'),
        isEmpty,
      );
    });

    testWidgets('invalid PDF bytes show a useful message', (tester) async {
      await signInAs('pharmacy_admin');
      final server = FakeServer();
      _mockPdfOrder(server, fileBytes: Uint8List.fromList([0, 1, 2]));

      await pumpScreen(tester, const PharmacyOrderScreen(orderId: 7));
      await tester.tap(find.byIcon(Icons.picture_as_pdf_outlined));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('prescription-file-error-message')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('prescription-pdf-viewer')), findsNothing);
      expect(
        server.calls('POST', '/pharmacy-admin/orders/7/prescriptions/1/review'),
        isEmpty,
      );
    });

    testWidgets('prescription download errors are shown', (tester) async {
      await signInAs('pharmacy_admin');
      final server = FakeServer();
      _mockPdfOrder(
        server,
        fileStatus: 503,
        fileError: {'error': 'File temporarily unavailable'},
      );

      await pumpScreen(tester, const PharmacyOrderScreen(orderId: 7));
      await tester.tap(find.byIcon(Icons.picture_as_pdf_outlined));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('prescription-file-error-message')),
        findsOneWidget,
      );
      expect(
        server.calls('POST', '/pharmacy-admin/orders/7/prescriptions/1/review'),
        isEmpty,
      );
    });

    testWidgets(
      'stock: lists medicines, switches availability and saves a new quantity',
      (tester) async {
        await signInAs('pharmacy_admin');
        final server = _pharmacyServer()
          ..on(
            'GET',
            '/pharmacy-admin/inventory',
            json: [
              {
                'medicineId': 1,
                'name': 'باراسيتامول',
                'genericName': 'Paracetamol',
                'strength': '500 ملغ',
                'price': 8.5,
                'available': true,
                'quantity': 3,
                'lowStockThreshold': 5,
                'expiryDate': '2027-01-01',
              },
              {
                'medicineId': 2,
                'name': 'فيتامين C',
                'genericName': 'Vitamin C',
                'strength': '1000 ملغ',
                'price': 14.0,
                'available': true,
                'quantity': null,
                'lowStockThreshold': 5,
                'expiryDate': null,
              },
            ],
          )
          ..on('PUT', '/pharmacy-admin/inventory/1', json: {})
          ..on('PUT', '/pharmacy-admin/inventory/2', json: {});
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'المخزون');

        expect(find.text('باراسيتامول · 500 ملغ'), findsOneWidget);
        expect(find.text('8.50 ₪'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.text('غير محسوبة'), findsOneWidget);
        expect(find.text('2027-01-01'), findsOneWidget);

        // The switch only changes availability; the other values stay as they are on the server.
        await tester.tap(find.byType(Switch).first);
        await tester.pumpAndSettle();
        expect(
          server.jsonOf(
            server.calls('PUT', '/pharmacy-admin/inventory/1').single,
          ),
          {'price': 8.5, 'available': false},
        );

        // Editing sends the quantity and the expiry date.
        await tester.tap(find.byTooltip('تعديل').first);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'الكمية (اختياري)'),
          '40',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'السعر (₪)'),
          '9',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
        await tester.pumpAndSettle();
        final sent = server.jsonOf(
          server.calls('PUT', '/pharmacy-admin/inventory/1').last,
        );
        expect(sent['price'], 9.0);
        expect(sent['quantity'], 40);
        expect(sent['expiryDate'], '2027-01-01');
        expect(sent['available'], true);
      },
    );

    testWidgets(
      'stock: the forecast warns before a medicine runs out and opens it to restock',
      (tester) async {
        await signInAs('pharmacy_admin');
        _pharmacyServer()
          ..on('GET', '/pharmacy-admin/inventory', json: [
            {
              'medicineId': 1,
              'name': 'باراسيتامول',
              'genericName': 'Paracetamol',
              'strength': '500 ملغ',
              'price': 8.5,
              'available': true,
              'quantity': 4,
              'lowStockThreshold': 5,
              'expiryDate': null,
            },
          ])
          ..on('GET', '/pharmacy-admin/inventory/forecast', json: {
            'windowDays': 30,
            'recentDays': 7,
            'items': [
              {
                'medicineId': 1, 'name': 'باراسيتامول', 'strength': '500 ملغ', 'quantity': 4, 'sold7': 7, 'sold30': 15,
                'dailyRate': 0.75, 'daysLeft': 5, 'runOutDate': '2026-12-29', 'trend': 'rising', 'suggestedReorder': 19, 'level': 'critical',
              },
              {
                'medicineId': 2, 'name': 'فيتامين C', 'strength': null, 'quantity': 90, 'sold7': 1, 'sold30': 2,
                'dailyRate': 0.1, 'daysLeft': 900, 'runOutDate': '2029-06-01', 'trend': 'steady', 'suggestedReorder': 0, 'level': 'ok',
              },
            ],
          });
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'المخزون');

        expect(find.text('توقّع نفاد المخزون'), findsOneWidget);
        expect(find.text('ينفد خلال 5 يوم'), findsOneWidget);
        expect(find.text('الطلب يزداد'), findsOneWidget);
        expect(find.textContaining('اطلب حوالي 19'), findsOneWidget);
        expect(find.textContaining('فيتامين C'), findsNothing);
        await tester.tap(find.text('تحديث الكمية'));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(TextFormField, 'الكمية (اختياري)'), findsOneWidget);
      },
    );

    testWidgets(
      'stock: the forecast says when nothing is running out',
      (tester) async {
        await signInAs('pharmacy_admin');
        _pharmacyServer().on('GET', '/pharmacy-admin/inventory', json: []);
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'المخزون');
        expect(find.text('لا يُتوقع نفاد أي دواء خلال أسبوعين.'), findsOneWidget);
      },
    );

    testWidgets(
      'stock: clearing the quantity tells the server to stop counting',
      (tester) async {
        await signInAs('pharmacy_admin');
        final server = _pharmacyServer()
          ..on(
            'GET',
            '/pharmacy-admin/inventory',
            json: [
              {
                'medicineId': 1,
                'name': 'باراسيتامول',
                'genericName': 'Paracetamol',
                'strength': '500 ملغ',
                'price': 8.5,
                'available': true,
                'quantity': 3,
                'lowStockThreshold': 5,
                'expiryDate': null,
              },
            ],
          )
          ..on('PUT', '/pharmacy-admin/inventory/1', json: {});
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'المخزون');
        await tester.tap(find.byTooltip('تعديل').first);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'الكمية (اختياري)'),
          '',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
        await tester.pumpAndSettle();
        final sent = server.jsonOf(
          server.calls('PUT', '/pharmacy-admin/inventory/1').single,
        );
        expect(sent.containsKey('quantity'), isTrue);
        expect(sent['quantity'], isNull);
      },
    );

    testWidgets('stock: removes a medicine after asking', (tester) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on(
          'GET',
          '/pharmacy-admin/inventory',
          json: [
            {
              'medicineId': 1,
              'name': 'باراسيتامول',
              'genericName': 'Paracetamol',
              'strength': '500 ملغ',
              'price': 8.5,
              'available': true,
              'quantity': null,
              'lowStockThreshold': 5,
              'expiryDate': null,
            },
          ],
        )
        ..on('DELETE', '/pharmacy-admin/inventory/1', status: 204);
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'المخزون');
      await tester.tap(find.byTooltip('إزالة').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'إزالة'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/pharmacy-admin/inventory/1').length, 1);
    });

    testWidgets('stock: adding a medicine needs a choice from the catalog', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on('GET', '/pharmacy-admin/inventory', json: []);
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'المخزون');
      expect(find.text('مخزون الصيدلية فارغ.'), findsOneWidget);

      await tester.tap(find.text('إضافة دواء').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'السعر (₪)'),
        '12',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
      await tester.pumpAndSettle();
      expect(
        find.text('اختر دواءً من الكتالوج أو أضف دواءً جديدًا.'),
        findsOneWidget,
      );
      expect(server.requests.where((r) => r.method == 'PUT'), isEmpty);
    });

    testWidgets('profile: saves details, opening hours and delivery zones', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on('PUT', '/pharmacy-admin/pharmacy', json: pharmacyJson())
        ..on('PUT', '/pharmacy-admin/hours', json: pharmacyJson())
        ..on('PUT', '/pharmacy-admin/delivery-zones', json: pharmacyJson());
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'الصيدلية');

      await tester.enterText(
        find.widgetWithText(TextFormField, 'اسم الصيدلية'),
        'صيدلية الأمل الجديدة',
      );
      await tester.ensureVisible(find.text('حفظ المعلومات'));
      await tester.tap(find.text('حفظ المعلومات'));
      await tester.pumpAndSettle();
      final details = server.jsonOf(
        server.calls('PUT', '/pharmacy-admin/pharmacy').single,
      );
      expect(details['name'], 'صيدلية الأمل الجديدة');
      expect(details['latitude'], 31.9);
      expect(details['deliveryAvailable'], true);

      await tester.ensureVisible(find.text('حفظ ساعات العمل'));
      await tester.tap(find.text('حفظ ساعات العمل'));
      await tester.pumpAndSettle();
      final hours = server.requests.firstWhere(
        (r) => r.method == 'PUT' && r.url.path.endsWith('/hours'),
      );
      expect(hours.body, contains('"day":0'));
      expect(
        hours.body,
        contains('"closed":true'),
      ); // Friday is closed in the sample

      // A delivery zone with no name is refused.
      await tester.ensureVisible(find.text('إضافة منطقة'));
      await tester.tap(find.text('إضافة منطقة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ المناطق'));
      await tester.pumpAndSettle();
      expect(find.textContaining('لكل منطقة اسم غير مكرر'), findsOneWidget);
      expect(server.calls('PUT', '/pharmacy-admin/delivery-zones'), isEmpty);
    });

    testWidgets(
      'reports: shows the key figures, the chart and the best sellers',
      (tester) async {
        await signInAs('pharmacy_admin');
        final server = _pharmacyServer();
        await pumpScreen(tester, const PharmacistDashboardScreen());
        await _openTab(tester, 'التقارير');

        expect(find.text('الإيراد (الطلبات المكتملة)'), findsOneWidget);
        expect(find.text('32.50 ₪'), findsOneWidget);
        expect(find.text('28.6%'), findsOneWidget);
        expect(find.textContaining('4.0 (2)'), findsOneWidget);
        expect(find.text('باراسيتامول · 500 ملغ'), findsOneWidget);
        expect(find.text('أعلى يوم: 45.00 ₪'), findsOneWidget);

        final first = server
            .calls('GET', '/pharmacy-admin/reports/summary')
            .last
            .url
            .queryParameters;
        await tester.tap(find.widgetWithText(ChoiceChip, 'آخر 7 يومًا'));
        await tester.pumpAndSettle();
        final week = server
            .calls('GET', '/pharmacy-admin/reports/summary')
            .last
            .url
            .queryParameters;
        expect(week['to'], first['to']);
        expect(week['from'] == first['from'], isFalse);
      },
    );

    testWidgets('reports keep loading sections visible independently', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final summaryResponse = Completer<http.Response>();
      ApiClient.httpClient = MockClient((request) async {
        if (request.url.path.endsWith('/reports/summary')) {
          return summaryResponse.future;
        }
        if (request.url.path.endsWith('/reports/sales-by-day') ||
            request.url.path.endsWith('/reports/top-medicines')) {
          return _jsonResponse([]);
        }
        return _jsonResponse({'error': 'Unexpected report route'}, status: 404);
      });

      await _pumpWithoutSettling(tester, _hosted(const ReportsView(platform: false)));
      expect(find.text('Pharmacy reports'), findsOneWidget);
      expect(find.byType(LoadingBlock), findsWidgets);

      summaryResponse.complete(_jsonResponse(_summary()));
      await tester.pumpAndSettle();
      expect(find.text('Revenue breakdown'), findsOneWidget);
      expect(find.text('Daily revenue'), findsOneWidget);
    });

    testWidgets('reports show an error and retry failed summary requests', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = FakeServer()
        ..on(
          'GET',
          '/pharmacy-admin/reports/summary',
          status: 503,
          json: {'error': 'report summary unavailable'},
        )
        ..on('GET', '/pharmacy-admin/reports/sales-by-day', json: [])
        ..on('GET', '/pharmacy-admin/reports/top-medicines', json: []);
      await pumpScreen(
        tester,
        _hosted(const ReportsView(platform: false)),
        language: 'en',
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Best-selling medicines'), findsOneWidget);

      server.on('GET', '/pharmacy-admin/reports/summary', json: _summary());
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Revenue breakdown'), findsOneWidget);
    });

    testWidgets(
      'reports show empty states when the selected period has no sales',
      (tester) async {
        await signInAs('pharmacy_admin');
        final emptySummary = _summary()
          ..['orders'] = {'total': 0, 'byStatus': <String, int>{}}
          ..['revenue'] = 0
          ..['itemsRevenue'] = 0
          ..['deliveryFees'] = 0
          ..['averageOrderValue'] = 0
          ..['cancellationRate'] = 0;
        FakeServer()
          ..on('GET', '/pharmacy-admin/reports/summary', json: emptySummary)
          ..on('GET', '/pharmacy-admin/reports/sales-by-day', json: [])
          ..on('GET', '/pharmacy-admin/reports/top-medicines', json: []);
        await pumpScreen(
          tester,
          _hosted(const ReportsView(platform: false)),
          language: 'en',
        );

        expect(
          find.text('No completed medicine sales in this period.'),
          findsOneWidget,
        );
        expect(find.text('No revenue in this period.'), findsOneWidget);
        expect(find.text('No orders in this period.'), findsOneWidget);
      },
    );

    testWidgets(
      'pharmacy CSV export requests the existing scoped report route',
      (tester) async {
        await signInAs('pharmacy_admin');
        final server = FakeServer()
          ..on(
            'GET',
            '/pharmacy-admin/reports/top-medicines',
            bytes: Uint8List.fromList(utf8.encode('medicineId,name\\n')),
          );
        final bytes = await PharmacyAdminApi.topMedicinesCsv((
          from: '2026-11-01',
          to: '2026-11-07',
        ));

        expect(utf8.decode(bytes), 'medicineId,name\\n');
        expect(
          server
              .calls('GET', '/pharmacy-admin/reports/top-medicines')
              .single
              .url
              .queryParameters,
          {
            'from': '2026-11-01',
            'to': '2026-11-07',
            'limit': '10',
            'format': 'csv',
          },
        );
      },
    );

    testWidgets('donations: starts a review and rejecting needs a reason', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = _pharmacyServer()
        ..on('GET', '/donation-review', json: [_donation()])
        ..on(
          'PATCH',
          '/donation-review/4',
          json: _donation(status: 'under_review'),
        );
      await pumpScreen(tester, const PharmacistDashboardScreen());
      await _openTab(tester, 'التبرعات');

      expect(
        server.calls('GET', '/donation-review').single.url.queryParameters,
        {'status': 'pending_review'},
      );
      expect(find.text('باراسيتامول'), findsOneWidget);
      await tester.tap(find.text('بدء المراجعة'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(server.calls('PATCH', '/donation-review/4').single),
        {'status': 'under_review'},
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'رفض'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('رفض التبرع'));
      await tester.pumpAndSettle();
      expect(find.text('هذا الحقل مطلوب.'), findsOneWidget);
      expect(server.calls('PATCH', '/donation-review/4').length, 1);
    });

    testWidgets('donations show loading while the queue request is pending', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final response = Completer<http.Response>();
      ApiClient.httpClient = MockClient((request) {
        if (request.url.path.endsWith('/donation-review')) {
          return response.future;
        }
        return Future.value(
          _jsonResponse({'error': 'Unexpected donation route'}, status: 404),
        );
      });

      await _pumpWithoutSettling(tester, _hosted(const DonationReviewView()));
      expect(find.text('Donation review'), findsOneWidget);
      expect(find.byType(LoadingBlock), findsOneWidget);

      response.complete(_jsonResponse([]));
      await tester.pumpAndSettle();
      expect(find.text('No donations in this list.'), findsOneWidget);
    });

    testWidgets('donation queue errors can be retried into the empty state', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final server = FakeServer()
        ..on(
          'GET',
          '/donation-review',
          status: 503,
          json: {'error': 'donations temporarily unavailable'},
        );
      await pumpScreen(tester, _hosted(const DonationReviewView()), language: 'en');
      expect(find.text('Retry'), findsOneWidget);

      server.on('GET', '/donation-review', json: []);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No donations in this list.'), findsOneWidget);
    });

    testWidgets('donation actions disable while a review request is pending', (
      tester,
    ) async {
      await signInAs('pharmacy_admin');
      final patchResponse = Completer<http.Response>();
      var status = 'pending_review';
      var patchCount = 0;
      ApiClient.httpClient = MockClient((request) async {
        if (request.url.path.endsWith('/donation-review') &&
            request.method == 'GET') {
          return _jsonResponse([_donation(status: status)]);
        }
        if (request.url.path.endsWith('/donation-review/4') &&
            request.method == 'PATCH') {
          patchCount++;
          return patchResponse.future;
        }
        return _jsonResponse({
          'error': 'Unexpected donation route',
        }, status: 404);
      });
      await pumpScreen(tester, _hosted(const DonationReviewView()), language: 'en');

      await tester.tap(find.text('Start review'));
      await tester.pump();
      expect(patchCount, 1);
      expect(find.text('Saving review…'), findsOneWidget);
      final action = find.ancestor(
        of: find.text('Start review'),
        matching: find.byType(FilledButton),
      );
      expect(tester.widget<FilledButton>(action).onPressed, isNull);
      await tester.tap(find.text('Start review'), warnIfMissed: false);
      await tester.pump();
      expect(patchCount, 1);

      status = 'under_review';
      patchResponse.complete(_jsonResponse(_donation(status: status)));
      await tester.pumpAndSettle();
      expect(find.text('Donation review started.'), findsOneWidget);
      expect(find.text('Accept preliminarily'), findsOneWidget);
    });

    testWidgets(
      'reports and donations support both directions and all widths',
      (tester) async {
        await signInAs('pharmacy_admin');
        for (final language in ['ar', 'en']) {
          for (final size in [
            const Size(390, 900),
            const Size(768, 1024),
            const Size(1440, 1000),
          ]) {
            _pharmacyServer();
            await pumpScreen(
              tester,
              _hosted(const ReportsView(platform: false)),
              size: size,
              language: language,
            );
            expect(
              Directionality.of(tester.element(find.byType(ReportsView))),
              language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
            );
            expect(tester.takeException(), isNull);

            FakeServer().on('GET', '/donation-review', json: []);
            await pumpScreen(
              tester,
              _hosted(const DonationReviewView()),
              size: size,
              language: language,
            );
            expect(
              Directionality.of(
                tester.element(find.byType(DonationReviewView)),
              ),
              language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
            );
            expect(tester.takeException(), isNull);
          }
        }
      },
    );
  });

  group('platform dashboard', () {
    FakeServer platformServer() => FakeServer()
      ..on(
        'GET',
        '/platform-admin/stats',
        json: {
          'users': 5,
          'pharmacies': 3,
          'medicines': 3,
          'availableOffers': 7,
          'orders': 12,
          'donationsToReview': 2,
          'ratings': 4,
        },
      )
      ..on(
        'GET',
        '/platform-admin/users',
        json: [
          {
            'id': 1,
            'name': 'Test User',
            'email': 'user@example.test',
            'role': 'platform_admin',
          },
          {
            'id': 2,
            'name': 'سارة',
            'email': 'sara@example.test',
            'role': 'patient',
          },
        ],
      )
      ..on(
        'GET',
        '/platform-admin/pharmacies',
        json: [
          {
            'id': 1,
            'name': 'صيدلية الأمل',
            'area': 'رام الله',
            'adminUserId': 3,
            'adminName': 'أحمد',
            'adminEmail': 'ahmad@example.test',
          },
          {
            'id': 2,
            'name': 'صيدلية الندى',
            'area': 'نابلس',
            'adminUserId': null,
            'adminName': null,
            'adminEmail': null,
          },
        ],
      );

    testWidgets('only a system administrator can open it', (tester) async {
      await signInAs('pharmacy_admin');
      FakeServer();
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      expect(
        find.text('هذه الصفحة غير متاحة لنوع حسابك الحالي.'),
        findsOneWidget,
      );
    });

    testWidgets('the overview shows the platform numbers', (tester) async {
      await signInAs('platform_admin');
      platformServer();
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      expect(find.text('نظرة عامة على المنصة'), findsOneWidget);
      expect(find.text('12'), findsOneWidget); // orders
      expect(find.text('7'), findsOneWidget); // available offers
      expect(find.text('تبرعات للمراجعة'), findsOneWidget);
    });

    testWidgets(
      'users: assigns pharmacy manager roles through pharmacy assignment only',
      (tester) async {
        await signInAs('platform_admin'); // this is the user with id 1
        final server = platformServer()
          ..on(
            'PATCH',
            '/platform-admin/users/2/role',
            json: {'id': 2, 'role': 'platform_admin'},
          );
        await pumpScreen(tester, const PlatformAdminOverviewScreen());
        await _openTab(tester, 'المستخدمون');

        expect(find.text('سارة'), findsOneWidget);
        final dropdowns = tester
            .widgetList<DropdownButton<String>>(
              find.byType(DropdownButton<String>),
            )
            .toList();
        expect(
          dropdowns.first.onChanged,
          isNull,
          reason: 'my own role is locked',
        );
        expect(dropdowns.last.onChanged, isNotNull);

        await tester.tap(find.byType(DropdownButton<String>).last);
        await tester.pumpAndSettle();
        expect(
          find.text('مدير صيدلية'),
          findsNothing,
          reason: 'patients must be assigned from the Pharmacies tab',
        );
        await tester.tap(find.text('مدير النظام').last);
        await tester.pumpAndSettle();
        expect(server.calls('PATCH', '/platform-admin/users/2/role'), isEmpty);
        await tester.tap(find.widgetWithText(FilledButton, 'تغيير'));
        await tester.pumpAndSettle();
        expect(
          server.jsonOf(
            server.calls('PATCH', '/platform-admin/users/2/role').single,
          ),
          {'role': 'platform_admin'},
        );
      },
    );

    testWidgets(
      'users: shows a clearable empty state when search has no matches',
      (tester) async {
        await signInAs('platform_admin');
        platformServer();
        await pumpScreen(
          tester,
          const PlatformAdminOverviewScreen(),
          language: 'en',
        );
        await _openTab(tester, 'Users');
        await tester.enterText(find.byType(TextField), 'missing-user');
        await tester.pumpAndSettle();

        expect(find.text('No matching users.'), findsOneWidget);
        await tester.tap(find.text('Clear search'));
        await tester.pumpAndSettle();
        expect(find.text('Test User'), findsOneWidget);
      },
    );

    testWidgets(
      'pharmacies: offers creation when the platform has no pharmacies',
      (tester) async {
        await signInAs('platform_admin');
        final server = platformServer()
          ..on('GET', '/platform-admin/pharmacies', json: [])
          ..on(
            'POST',
            '/platform-admin/pharmacies',
            status: 201,
            json: {'id': 3},
          );
        await pumpScreen(
          tester,
          const PlatformAdminOverviewScreen(),
          language: 'en',
        );
        await _openTab(tester, 'Pharmacies');

        expect(find.text('No pharmacies have been added yet.'), findsOneWidget);
        await tester.tap(find.text('Create pharmacy').last);
        await tester.pumpAndSettle();
        expect(find.text('New pharmacy'), findsOneWidget);
        expect(server.calls('POST', '/platform-admin/pharmacies'), isEmpty);
      },
    );

    testWidgets('users: the search box filters the list', (tester) async {
      await signInAs('platform_admin');
      platformServer();
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'المستخدمون');
      await tester.enterText(find.byType(TextField), 'sara');
      await tester.pump();
      expect(find.text('سارة'), findsOneWidget);
      expect(find.text('Test User'), findsNothing);
    });

    testWidgets('pharmacies: shows the manager of each and assigns one', (
      tester,
    ) async {
      await signInAs('platform_admin');
      final server = platformServer()
        ..on(
          'PUT',
          '/platform-admin/pharmacies/2/admin',
          json: {'pharmacyId': 2, 'adminUserId': 2},
        );
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'الصيدليات');

      expect(find.text('المدير: أحمد (ahmad@example.test)'), findsOneWidget);
      expect(find.text('بلا مدير'), findsOneWidget);

      await tester.tap(find.text('تعيين مدير'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سارة'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(
          server.calls('PUT', '/platform-admin/pharmacies/2/admin').single,
        ),
        {'userId': 2},
      );
    });

    testWidgets('pharmacies: removal asks for confirmation and calls the API', (
      tester,
    ) async {
      await signInAs('platform_admin');
      final server = platformServer()
        ..on('DELETE', '/platform-admin/pharmacies/1/admin', status: 204);
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'الصيدليات');

      await tester.tap(find.byTooltip('إزالة المدير'));
      await tester.pumpAndSettle();
      expect(
        find.text('ستصبح الصيدلية بلا مدير، وسيعود حساب المدير إلى مريض.'),
        findsOneWidget,
      );
      expect(
        server.calls('DELETE', '/platform-admin/pharmacies/1/admin'),
        isEmpty,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'إزالة'));
      await tester.pumpAndSettle();
      expect(
        server.calls('DELETE', '/platform-admin/pharmacies/1/admin').length,
        1,
      );
    });

    testWidgets('pharmacies: creates a new pharmacy', (tester) async {
      await signInAs('platform_admin');
      final server = platformServer()
        ..on(
          'POST',
          '/platform-admin/pharmacies',
          status: 201,
          json: {'id': 3},
        );
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'الصيدليات');
      await tester.tap(find.text('صيدلية جديدة'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('إنشاء'));
      await tester.pumpAndSettle();
      expect(
        find.text('أدخل الاسم والمنطقة واختر مديرًا من حسابات المرضى.'),
        findsOneWidget,
      );
      expect(server.calls('POST', '/platform-admin/pharmacies'), isEmpty);

      await tester.enterText(
        find.widgetWithText(TextField, 'اسم الصيدلية'),
        'صيدلية جديدة',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'المنطقة'),
        'الخليل',
      );
      await tester.tap(find.text('اختيار مدير من حسابات المرضى'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('سارة').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('إنشاء'));
      await tester.pumpAndSettle();
      expect(
        server.jsonOf(
          server.calls('POST', '/platform-admin/pharmacies').single,
        ),
        {'name': 'صيدلية جديدة', 'area': 'الخليل', 'adminUserId': 2},
      );
    });

    testWidgets('reviews: removes an abusive review', (tester) async {
      await signInAs('platform_admin');
      final server = platformServer()
        ..on(
          'GET',
          '/pharmacies/1/ratings',
          json: {
            'average': 1.0,
            'count': 1,
            'breakdown': {'1': 1, '2': 0, '3': 0, '4': 0, '5': 0},
            'ratings': [
              {
                'id': 8,
                'stars': 1,
                'comment': 'تعليق مسيء',
                'createdAt': '2026-10-30T10:00:00.000Z',
                'reviewer': 'مجهول',
              },
            ],
          },
        )
        ..on('DELETE', '/platform-admin/ratings/8', status: 204);
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'التقييمات');

      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('صيدلية الأمل · رام الله').last);
      await tester.pumpAndSettle();
      expect(find.text('تعليق مسيء'), findsOneWidget);

      await tester.tap(find.byTooltip('حذف'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'حذف'));
      await tester.pumpAndSettle();
      expect(server.calls('DELETE', '/platform-admin/ratings/8').length, 1);
    });

    testWidgets('reports: adds the platform numbers and the pharmacy ranking', (
      tester,
    ) async {
      await signInAs('platform_admin');
      platformServer()
        ..on(
          'GET',
          '/platform-admin/reports/summary',
          json: _summary(platform: true),
        )
        ..on('GET', '/platform-admin/reports/sales-by-day', json: [])
        ..on('GET', '/platform-admin/reports/top-medicines', json: [])
        ..on(
          'GET',
          '/platform-admin/reports/top-pharmacies',
          json: [
            {
              'pharmacyId': 1,
              'name': 'صيدلية الأمل',
              'area': 'رام الله',
              'completedOrders': 2,
              'revenue': 65.0,
              'averageRating': 4.0,
              'ratingCount': 2,
            },
            {
              'pharmacyId': 2,
              'name': 'صيدلية الندى',
              'area': 'نابلس',
              'completedOrders': 0,
              'revenue': 0.0,
              'averageRating': null,
              'ratingCount': 0,
            },
          ],
        );
      await pumpScreen(tester, const PlatformAdminOverviewScreen());
      await _openTab(tester, 'التقارير');

      expect(find.text('المنصة'), findsOneWidget);
      expect(find.text('ترتيب الصيدليات'), findsOneWidget);
      expect(find.textContaining('صيدلية الأمل (رام الله)'), findsOneWidget);
      expect(find.text('لا يوجد إيراد في هذه الفترة.'), findsOneWidget);
    });

    testWidgets('speaks English', (tester) async {
      await signInAs('platform_admin');
      platformServer();
      await pumpScreen(
        tester,
        const PlatformAdminOverviewScreen(),
        language: 'en',
      );
      expect(find.text('Platform overview'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Users'), findsOneWidget);
    });
  });
}
