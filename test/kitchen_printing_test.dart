import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/l10n/app_localizations.dart';
import 'package:restaurant_ordering_app/printing/escpos.dart';
import 'package:restaurant_ordering_app/printing/kitchen_printer_service.dart';
import 'package:restaurant_ordering_app/printing/kitchen_ticket.dart';
import 'package:restaurant_ordering_app/printing/printer_transport.dart';
import 'package:restaurant_ordering_app/printing/printer_transport_io.dart'
    as io_transport;
import 'package:restaurant_ordering_app/printing/ticket_renderer.dart';
import 'package:restaurant_ordering_app/providers/branch_provider.dart';
import 'package:restaurant_ordering_app/providers/cart_provider.dart';
import 'package:restaurant_ordering_app/providers/catalog_provider.dart';
import 'package:restaurant_ordering_app/providers/language_provider.dart';
import 'package:restaurant_ordering_app/providers/loyalty_provider.dart';
import 'package:restaurant_ordering_app/providers/restaurant_info_provider.dart';
import 'package:restaurant_ordering_app/screens/admin_screen.dart';
import 'package:restaurant_ordering_app/theme/app_theme.dart';

/// Kitchen printing from the owner's September notes: order tickets on a
/// WiFi thermal printer, printed by hand or automatically, with reprints.

/// A live order as `AdminRepository.orders()` returns it.
Map<String, dynamic> _liveCarOrder() => {
  'id': '6f1c0000-0000-0000-0000-000000000001',
  'order_number': 'SP-AB12CD34',
  'status': 'pending',
  'fulfillment_type': 'Car Pickup',
  'customer_name': 'Faisal',
  'customer_phone': '0551234567',
  'created_at': '2026-12-19T11:05:00Z',
  'total_sar': 85.5,
  'payment_method': 'Cash',
  'order_notes': 'Extra napkins',
  'branch_name': 'Hail Main',
  'branch_name_ar': 'فرع حائل الرئيسي',
  'delivery_details': {
    'method': 'Car Pickup',
    'car_type': 'Camry',
    'car_color': 'White',
    'license_plate': 'ABC 1234',
  },
};

/// Live order items keep options as a list with English and Arabic labels.
List<Map<String, dynamic>> _liveItems() => [
  {
    'item_name_snapshot': 'Spaghetti Bolognese',
    'item_name_ar': 'سباغيتي بولونيز',
    'quantity': 2,
    'selected_options': [
      {'label_en': 'Large', 'label_ar': 'كبير'},
      {'label_en': 'Extra cheese', 'label_ar': 'جبن إضافي'},
    ],
    'instructions': 'No onions',
  },
  {
    'item_name_snapshot': 'Pepsi',
    'quantity': 1,
    'selected_options': <dynamic>[],
    'instructions': '',
  },
];

TicketRaster _blankRaster(int width, int height) => TicketRaster(
  width: width,
  height: height,
  bits: Uint8List(((width + 7) >> 3) * height),
);

/// Records what would go to the printer.
class _FakePrinter {
  final List<(String, int, Uint8List)> sent = [];
  final List<KitchenTicket> tickets = [];
  Object? error;

  Future<void> send(
    String host,
    int port,
    Uint8List bytes, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    if (error != null) throw error!;
    sent.add((host, port, bytes));
  }

  Future<TicketRaster> render(
    KitchenTicket ticket, {
    int widthDots = paper80mmDots,
  }) async {
    tickets.add(ticket);
    return _blankRaster(widthDots, 16);
  }

  KitchenPrinterService service({bool supported = true}) =>
      KitchenPrinterService(
        transport: send,
        renderer: render,
        supported: supported,
      );
}

Future<void> _demoOrder(String number, {String status = 'pending'}) =>
    AdminRepository.demo().saveDemoOrder(
      order: {
        'id': 'order_$number',
        'order_number': number,
        'status': status,
        'fulfillment_type': 'Delivery',
        'customer_name': 'Sara',
        'customer_phone': '0550000000',
        'created_at': DateTime.now().toIso8601String(),
        'total_sar': 42,
        'payment_method': 'Cash',
        'delivery_details': {
          'method': 'Delivery',
          'address': 'King Abdulaziz Rd 12',
          'area': 'Al Naqrah',
        },
      },
      items: [
        {
          'menu_item_id': 'item_2',
          'item_name_snapshot': 'Margherita',
          'quantity': 1,
          'selected_options': 'Large',
          'instructions': 'Well done',
        },
      ],
    );

Widget _app(
  KitchenPrinterService printer, {
  Locale locale = const Locale('en', 'SA'),
  double textScale = 1,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => CartProvider()),
    ChangeNotifierProvider(create: (_) => LoyaltyProvider()),
    ChangeNotifierProvider(create: (_) => BranchProvider()),
    ChangeNotifierProvider(create: (_) => LanguageProvider()),
    ChangeNotifierProvider(create: (_) => RestaurantInfoProvider()),
    ChangeNotifierProvider(create: (_) => CatalogProvider()),
    ChangeNotifierProvider<KitchenPrinterService>.value(value: printer),
  ],
  child: MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('en', 'SA'), Locale('ar', 'SA')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    theme: AppTheme.light,
    builder: (context, page) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: page!,
    ),
    home: const AdminScreen(),
  ),
);

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// The printer page's own list (text fields and tabs scroll sideways).
final _panelList = find.byWidgetPredicate(
  (widget) =>
      widget is Scrollable && widget.axisDirection == AxisDirection.down,
);

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AdminRepository.resetDemoRatings();
  });

  group('ticket content', () {
    test('a live car pickup order in English', () {
      final ticket = KitchenTicket.fromOrder(
        _liveCarOrder(),
        _liveItems(),
        arabic: false,
      );
      expect(ticket.orderNumber, 'SP-AB12CD34');
      expect(ticket.orderTypeBanner, 'CAR PICKUP');
      expect(ticket.carDetails, 'Camry · White · ABC 1234');
      expect(ticket.address, isEmpty);
      expect(ticket.branchName, 'Hail Main');
      expect(ticket.lines.first.name, 'Spaghetti Bolognese');
      expect(ticket.lines.first.options, 'Large, Extra cheese');
      expect(ticket.lines.first.instructions, 'No onions');
      expect(ticket.dishCount, 3);
      expect(ticket.orderNotes, 'Extra napkins');
      expect(ticket.paymentText, 'Cash');
      expect(ticket.totalText, 'SAR 85.50');
      expect(ticket.isReprint, isFalse);
    });

    test('the same order in Arabic uses Arabic names and options', () {
      final ticket = KitchenTicket.fromOrder(
        _liveCarOrder(),
        _liveItems(),
        arabic: true,
        isReprint: true,
      );
      expect(ticket.orderTypeBanner, 'استلام من السيارة');
      expect(ticket.branchName, 'فرع حائل الرئيسي');
      expect(ticket.lines.first.name, 'سباغيتي بولونيز');
      expect(ticket.lines.first.options, 'كبير، جبن إضافي');
      // No Arabic name saved: the English name is printed.
      expect(ticket.lines.last.name, 'Pepsi');
      expect(ticket.paymentText, 'نقدًا');
      expect(ticket.label('REPRINT'), 'إعادة طباعة');
    });

    test('a demo delivery order shows the address and text options', () {
      final ticket = KitchenTicket.fromOrder(
        {
          'id': 'demo_1',
          'order_number': 'DEMO-1',
          'fulfillment_type': 'Delivery',
          'delivery_address': 'Old address, Area',
          'delivery_details': {
            'address': 'King Abdulaziz Rd 12',
            'area': 'Al Naqrah',
          },
          'created_at': '2026-12-19T14:05:00',
        },
        [
          {
            'item_name_snapshot': 'Margherita',
            'quantity': 1,
            'selected_options': 'Large',
          },
        ],
        arabic: false,
      );
      expect(ticket.orderTypeBanner, 'DELIVERY');
      expect(ticket.address, 'King Abdulaziz Rd 12, Al Naqrah');
      expect(ticket.carDetails, isEmpty);
      expect(ticket.lines.single.options, 'Large');
      expect(ticket.dateText, '2026-12-19 14:05');
    });

    test('a table number, when an order has one, replaces the order type', () {
      final ticket = KitchenTicket.fromOrder(
        {
          'id': 'x',
          'fulfillment_type': 'Dine-in',
          'delivery_details': {'table_number': '7'},
        },
        const [],
        arabic: false,
      );
      expect(ticket.orderTypeBanner, 'TABLE 7');
      expect(
        KitchenTicket.fromOrder(
          {'id': 'x', 'table_number': 7},
          const [],
          arabic: true,
        ).orderTypeBanner,
        'طاولة 7',
      );
    });
  });

  group('printer commands', () {
    test('dark pixels become black dots, packed 8 to a byte', () {
      // 10 x 2 picture: row 0 has black at x = 0 and x = 9, row 1 is a
      // see-through pixel at x = 0 (prints white) and grey at x = 1.
      final rgba = Uint8List(10 * 2 * 4)..fillRange(0, 10 * 2 * 4, 255);
      void set(int x, int y, int r, int g, int b, int a) {
        final i = (y * 10 + x) * 4;
        rgba.setAll(i, [r, g, b, a]);
      }

      set(0, 0, 0, 0, 0, 255);
      set(9, 0, 10, 10, 10, 255);
      set(0, 1, 0, 0, 0, 0);
      set(1, 1, 120, 120, 120, 255);
      final raster = rasterFromRgba(rgba, 10, 2);
      expect(raster.bytesPerRow, 2);
      expect(raster.bits, [0x80, 0x40, 0x40, 0x00]);
      expect(raster.isBlack(0, 0), isTrue);
      expect(raster.isBlack(0, 1), isFalse);
      expect(raster.isBlack(1, 1), isTrue);
    });

    test('a tall ticket is sent in bands, then fed and cut', () {
      final raster = _blankRaster(576, 500);
      final bytes = escPosForRaster(raster);
      expect(bytes.sublist(0, 2), [0x1B, 0x40]);
      // Bands of 240, 240 and 20 rows, 72 bytes per row.
      final headers = <List<int>>[];
      var i = 2;
      while (i < bytes.length && bytes[i] == 0x1D && bytes[i + 1] == 0x76) {
        final header = bytes.sublist(i, i + 8);
        headers.add(header);
        final rows = header[6] | (header[7] << 8);
        i += 8 + rows * 72;
      }
      expect(headers.map((h) => h[6] | (h[7] << 8)), [240, 240, 20]);
      expect(headers.every((h) => h[4] == 72 && h[5] == 0), isTrue);
      expect(bytes.sublist(i), [0x1B, 0x64, 4, 0x1D, 0x56, 0x42, 0x00]);
      expect(bytes.length, 2 + 3 * 8 + 500 * 72 + 7);
    });

    testWidgets('a ticket is drawn at the printer width, in both languages', (
      tester,
    ) async {
      await tester.runAsync(() async {
        for (final arabic in [false, true]) {
          final ticket = KitchenTicket.fromOrder(
            _liveCarOrder(),
            _liveItems(),
            arabic: arabic,
            isReprint: true,
          );
          final raster = await renderKitchenTicket(ticket);
          expect(raster.width, 576);
          expect(raster.height, greaterThan(400));
          final blackBytes = raster.bits.where((b) => b != 0).length;
          expect(blackBytes, greaterThan(500));
          final narrow = await renderKitchenTicket(ticket, widthDots: 384);
          expect(narrow.width, 384);
        }
      });
    });
  });

  group('network printer connection', () {
    test('bytes reach a printer listening on the network', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final received = Completer<List<int>>();
      server.listen((client) async {
        final data = <int>[];
        await client.forEach(data.addAll);
        received.complete(data);
      });
      await io_transport.sendToNetworkPrinter(
        '127.0.0.1',
        server.port,
        Uint8List.fromList([0x1B, 0x40, 1, 2, 3]),
      );
      expect(await received.future, [0x1B, 0x40, 1, 2, 3]);
      await server.close();
    });

    test('a printer that is off gives a clear message', () async {
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = probe.port;
      await probe.close();
      await expectLater(
        io_transport.sendToNetworkPrinter(
          '127.0.0.1',
          port,
          Uint8List(1),
          timeout: const Duration(seconds: 2),
        ),
        throwsA(
          isA<PrinterException>().having(
            (e) => e.message,
            'message',
            printerUnreachableMessage,
          ),
        ),
      );
    });
  });

  group('printer settings', () {
    test('IP address and port checks', () {
      expect(KitchenPrinterSettings.validateHost('192.168.1.100'), isNull);
      expect(KitchenPrinterSettings.validateHost('kitchen.local'), isNull);
      expect(KitchenPrinterSettings.validateHost(''), isNotNull);
      expect(KitchenPrinterSettings.validateHost('192.168.1.300'), isNotNull);
      expect(KitchenPrinterSettings.validateHost('192.168.1'), isNotNull);
      expect(KitchenPrinterSettings.validatePort('9100'), isNull);
      expect(KitchenPrinterSettings.validatePort('0'), isNotNull);
      expect(KitchenPrinterSettings.validatePort('70000'), isNotNull);
    });

    test('settings and printed orders are kept on the device', () async {
      final printer = _FakePrinter();
      final service = printer.service();
      await service.load();
      await service.saveSettings(
        const KitchenPrinterSettings(
          host: '192.168.1.50',
          paperWidthMm: 58,
          arabicTickets: true,
        ),
      );
      await _demoOrder('A1');
      final order = (await AdminRepository.demo().orders()).single;
      await service.printOrder(order, AdminRepository.demo());

      final again = printer.service();
      await again.load();
      expect(again.settings.host, '192.168.1.50');
      expect(again.settings.port, 9100);
      expect(again.settings.widthDots, 384);
      expect(again.settings.arabicTickets, isTrue);
      expect(again.isPrinted('order_A1'), isTrue);
    });
  });

  group('printing orders', () {
    test('printing before setup asks to set up the printer', () async {
      final printer = _FakePrinter();
      final service = printer.service();
      await service.load();
      await expectLater(
        service.printTest(),
        throwsA(
          isA<PrinterException>().having(
            (e) => e.message,
            'message',
            printerNotSetUpMessage,
          ),
        ),
      );
      expect(printer.sent, isEmpty);
    });

    test('the second print of an order says REPRINT', () async {
      final printer = _FakePrinter();
      final service = printer.service();
      await service.load();
      await service.saveSettings(
        const KitchenPrinterSettings(host: '192.168.1.50'),
      );
      await _demoOrder('A1');
      final repository = AdminRepository.demo();
      final order = (await repository.orders()).single;

      await service.printOrder(order, repository);
      await service.printOrder(order, repository);

      expect(printer.sent, hasLength(2));
      expect(printer.sent.first.$1, '192.168.1.50');
      expect(printer.sent.first.$2, 9100);
      expect(printer.tickets.map((t) => t.isReprint), [false, true]);
      final ticket = printer.tickets.first;
      expect(ticket.address, 'King Abdulaziz Rd 12, Al Naqrah');
      expect(ticket.lines.single.instructions, 'Well done');
    });

    test('Arabic tickets use the menu\'s Arabic dish name', () async {
      final printer = _FakePrinter();
      final service = printer.service();
      await service.load();
      await service.saveSettings(
        const KitchenPrinterSettings(host: '10.0.0.9', arabicTickets: true),
      );
      final repository = AdminRepository.demo();
      await repository.saveDemoOrder(
        order: {
          'id': 'order_AR',
          'order_number': 'AR-1',
          'fulfillment_type': 'Personal Pickup',
          'created_at': DateTime.now().toIso8601String(),
        },
        items: [
          {
            'menu_item_id': 'box_mystery',
            'item_name_snapshot': 'Mystery Box',
            'quantity': 1,
          },
          {
            'menu_item_id': 'item_2',
            'item_name_snapshot': 'Margherita',
            'quantity': 1,
          },
        ],
      );
      await service.printOrder((await repository.orders()).single, repository);
      final ticket = printer.tickets.single;
      expect(ticket.arabic, isTrue);
      expect(ticket.orderTypeBanner, 'استلام من الفرع');
      expect(ticket.lines.first.name, 'بوكس المفاجأة');
      // No Arabic name on the menu yet: the English name prints.
      expect(ticket.lines.last.name, 'Margherita');
    });

    test('automatic printing prints only new orders, oldest first', () async {
      final printer = _FakePrinter();
      final service = printer.service();
      final repository = AdminRepository.demo();
      await service.load();
      await service.saveSettings(
        const KitchenPrinterSettings(host: '192.168.1.50'),
      );
      await _demoOrder('OLD');

      await service.setAutoPrint(true, repository);
      expect(service.canAutoPrint, isTrue);
      expect(await service.printNewOrders(repository), 0);
      expect(printer.sent, isEmpty);

      await _demoOrder('NEW1');
      await _demoOrder('NEW2');
      await _demoOrder('GONE', status: 'cancelled');
      expect(await service.printNewOrders(repository), 2);
      expect(printer.tickets.map((t) => t.orderNumber), ['NEW1', 'NEW2']);

      // Nothing new: nothing prints.
      expect(await service.printNewOrders(repository), 0);
      expect(printer.sent, hasLength(2));
    });

    test(
      'when the printer is off, the order waits and staff are told',
      () async {
        final printer = _FakePrinter();
        final service = printer.service();
        final repository = AdminRepository.demo();
        await service.load();
        await service.saveSettings(
          const KitchenPrinterSettings(host: '192.168.1.50'),
        );
        await service.setAutoPrint(true, repository);
        await _demoOrder('N1');

        printer.error = const PrinterException(printerUnreachableMessage);
        expect(await service.printNewOrders(repository), 0);
        expect(service.autoPrintError, printerUnreachableMessage);
        expect(service.isPrinted('order_N1'), isFalse);

        printer.error = null;
        expect(await service.printNewOrders(repository), 1);
        expect(service.autoPrintError, isNull);
        expect(service.isPrinted('order_N1'), isTrue);
      },
    );

    test('automatic printing stays off until it is switched on', () async {
      final printer = _FakePrinter();
      final service = printer.service();
      await service.load();
      await service.saveSettings(
        const KitchenPrinterSettings(host: '192.168.1.50'),
      );
      await _demoOrder('N1');
      expect(await service.printNewOrders(AdminRepository.demo()), 0);
      expect(printer.sent, isEmpty);
    });
  });

  group('admin screens', () {
    testWidgets('the owner sets up the printer and prints a test ticket', (
      tester,
    ) async {
      _view(tester, const Size(800, 1400));
      final printer = _FakePrinter();
      final service = printer.service();
      await service.load();
      await tester.pumpWidget(_app(service));
      await _openTab(tester, 'Printer');

      expect(find.text('Kitchen printer'), findsOneWidget);
      await tester.tap(find.text('Print test ticket'));
      await tester.pumpAndSettle();
      expect(find.text("Enter the printer's IP address."), findsOneWidget);
      expect(printer.sent, isEmpty);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Printer IP address'),
        '192.168.1.120',
      );
      await tester.tap(find.text('58 mm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Print test ticket'));
      await tester.pumpAndSettle();

      expect(printer.sent.single.$1, '192.168.1.120');
      expect(printer.tickets.single.isTest, isTrue);
      expect(service.settings.paperWidthMm, 58);
      expect(find.text('Test ticket sent. Check the printer.'), findsOneWidget);
    });

    testWidgets('staff print an order ticket from Orders, then reprint', (
      tester,
    ) async {
      _view(tester, const Size(800, 1400));
      await _demoOrder('DEMO-77');
      final printer = _FakePrinter();
      final service = printer.service();
      await service.load();
      await service.saveSettings(
        const KitchenPrinterSettings(host: '192.168.1.50'),
      );
      await tester.pumpWidget(_app(service));
      await tester.pumpAndSettle();

      await tester.tap(find.text('DEMO-77'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Print ticket'));
      await tester.pumpAndSettle();
      expect(printer.sent, hasLength(1));
      expect(find.text('Ticket sent to the printer.'), findsOneWidget);
      expect(find.text('Print again'), findsOneWidget);

      await tester.tap(find.text('Print again'));
      await tester.pumpAndSettle();
      expect(printer.tickets.map((t) => t.isReprint), [false, true]);
    });

    testWidgets('a printer that does not answer shows what to check', (
      tester,
    ) async {
      _view(tester, const Size(800, 1400));
      await _demoOrder('DEMO-78');
      final printer = _FakePrinter()
        ..error = const PrinterException(printerUnreachableMessage);
      final service = printer.service();
      await service.load();
      await service.saveSettings(
        const KitchenPrinterSettings(host: '192.168.1.50'),
      );
      await tester.pumpWidget(_app(service));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DEMO-78'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Print ticket'));
      await tester.pumpAndSettle();
      expect(find.text(printerUnreachableMessage), findsOneWidget);
      expect(find.text('Print ticket'), findsOneWidget);
    });

    testWidgets('new orders print by themselves while Admin is open', (
      tester,
    ) async {
      _view(tester, const Size(800, 1400));
      final printer = _FakePrinter();
      final service = printer.service();
      await service.load();
      await service.saveSettings(
        const KitchenPrinterSettings(host: '192.168.1.50'),
      );
      await service.setAutoPrint(true, AdminRepository.demo());
      await tester.pumpWidget(_app(service));
      await tester.pumpAndSettle();
      expect(printer.sent, isEmpty);

      await _demoOrder('DEMO-90');
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(printer.tickets.single.orderNumber, 'DEMO-90');

      // A failure shows a bar under the tabs.
      printer.error = const PrinterException(printerUnreachableMessage);
      await _demoOrder('DEMO-91');
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Kitchen tickets are not printing.'),
        findsOneWidget,
      );

      // Leaving Admin stops the timer.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('printer setup fits in Arabic at 360 px with large text', (
      tester,
    ) async {
      _view(tester, const Size(360, 800));
      final printer = _FakePrinter();
      final service = printer.service();
      await service.load();
      await tester.pumpWidget(
        _app(service, locale: const Locale('ar', 'SA'), textScale: 1.3),
      );
      await _openTab(tester, 'الطابعة');
      expect(find.text('طابعة المطبخ'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('طباعة تذكرة تجريبية'),
        200,
        scrollable: _panelList,
      );
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('طباعة الطلبات الجديدة تلقائيًا'),
        200,
        scrollable: _panelList,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the web version explains that printing needs the app', (
      tester,
    ) async {
      _view(tester, const Size(800, 1400));
      await _demoOrder('DEMO-80');
      final printer = _FakePrinter();
      final service = printer.service(supported: false);
      await service.load();
      await tester.pumpWidget(_app(service));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DEMO-80'));
      await tester.pumpAndSettle();
      expect(find.text('Print ticket'), findsNothing);

      await _openTab(tester, 'Printer');
      expect(find.text(printerUnsupportedMessage), findsOneWidget);
    });
  });
}
