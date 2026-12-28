import 'package:bus_tracker/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Login screen switches roles and navigates to Student and Driver screens',
      (WidgetTester tester) async {
    await tester.pumpWidget(const BusTrackerApp());

    expect(find.text('Campus Bus Tracker'), findsOneWidget);
    expect(find.text('University Number'), findsOneWidget);

    // Log in as student
    await tester.enterText(find.byType(TextFormField).at(0), 'U20261234');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Continue as Student'));
    await tester.pumpAndSettle();

    expect(find.text('Student Bus Tracker'), findsOneWidget);
    expect(find.text('Welcome, U20261234'), findsOneWidget);

    // Logout back to login
    await tester.tap(find.byIcon(Icons.logout_rounded));
    await tester.pumpAndSettle();

    // Switch to Driver role and log in
    await tester.tap(find.text('Driver'));
    await tester.pumpAndSettle();
    expect(find.text('Driver ID'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'DRV-104');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Continue as Driver'));
    await tester.pumpAndSettle();

    expect(find.text('Driver Console'), findsOneWidget);
    expect(find.text('Driver ID: DRV-104'), findsOneWidget);

    // Toggle morning trip
    await tester.tap(find.text('Start Morning Trip'));
    await tester.pumpAndSettle();
    expect(find.text('Morning Pickup Active'), findsOneWidget);
    expect(find.text('Stop Trip'), findsOneWidget);
  });
}
