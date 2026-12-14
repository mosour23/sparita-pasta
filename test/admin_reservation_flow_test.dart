import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:restaurant_ordering_app/data/admin_repository.dart';
import 'package:restaurant_ordering_app/main.dart';
import 'package:restaurant_ordering_app/models/reservation.dart';
import 'package:restaurant_ordering_app/screens/home_screen.dart';
import 'package:restaurant_ordering_app/screens/reservation_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(
    () => SharedPreferences.setMockInitialValues({'app_language_v2': 'en'}),
  );

  testWidgets('customer reservation appears in Admin and can be confirmed', (
    tester,
  ) async {
    await tester.pumpWidget(const RestaurantApp());
    await tester.pumpAndSettle();

    final homeContext = tester.element(find.byType(HomeScreen));
    Navigator.of(homeContext).pushNamed('/reservation');
    await tester.pumpAndSettle();
    expect(find.byType(ReservationScreen), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Family Section (Privacy)'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Family Section (Privacy)'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(TextFormField, 'Full name'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Sara Ahmed',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contact phone'),
      '0551234567',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Reservation'));
    await tester.pumpAndSettle();

    expect(find.text('Reservation saved'), findsOneWidget);
    final saved = Reservation.fromMap(
      (await AdminRepository.demo().reservations()).first,
    );
    expect(saved.guests, 2);
    expect(saved.isFamilySection, isTrue);
    expect(saved.status, 'pending');

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    Navigator.of(homeContext).pop();
    await tester.pumpAndSettle();
    Navigator.of(homeContext).pushNamed('/admin');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reservations'));
    await tester.pumpAndSettle();

    expect(find.text('Family Section · Privacy'), findsOneWidget);
    expect(find.textContaining('2 guests'), findsOneWidget);
    expect(find.text('Sara Ahmed'), findsOneWidget);
    expect(find.text('0551234567'), findsOneWidget);
    expect(find.text('Al-Nuqra Branch'), findsOneWidget);
    // The status shows as a badge and inside the status dropdown.
    final statusDropdown = find.descendant(
      of: find.byType(DropdownButton<String>),
      matching: find.text('Pending'),
    );
    expect(statusDropdown, findsOneWidget);

    await tester.tap(statusDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmed').last);
    await tester.pumpAndSettle();

    final updated = (await AdminRepository.demo().reservations())
        .map(Reservation.fromMap)
        .firstWhere((reservation) => reservation.id == saved.id);
    expect(updated.status, 'confirmed');

    final reservationCard = find
        .ancestor(
          of: find.textContaining('2 guests'),
          matching: find.byType(Card),
        )
        .first;
    final reservationStatus = find.descendant(
      of: reservationCard,
      matching: find.byType(DropdownButton<String>),
    );
    expect(
      tester.widget<DropdownButton<String>>(reservationStatus).value,
      'confirmed',
    );
  });
}
