import 'dart:async';

import 'package:bus_tracker/main.dart';
import 'package:bus_tracker/shared/models/user_profile.dart';
import 'package:bus_tracker/shared/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class FakeAuthService implements AuthService {
  FakeAuthService({Map<String, UserProfile>? users})
      : _users = users ??
            const {
              'U20261234': UserProfile(
                uid: 'stu-1',
                role: AppRole.student,
                identifier: 'U20261234',
                fullName: 'Asha Rao',
                assignedBusId: 'bus-01',
              ),
              'DRV-104': UserProfile(
                uid: 'drv-1',
                role: AppRole.driver,
                identifier: 'DRV-104',
                fullName: 'Ramesh Kumar',
                assignedBusId: 'bus-01',
              ),
            };

  final Map<String, UserProfile> _users;
  final _controller = StreamController<UserProfile?>.broadcast();
  UserProfile? _current;

  @override
  Stream<UserProfile?> get authStateChanges async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  Future<UserProfile> signIn({
    required String identifier,
    required String password,
    required AppRole role,
  }) async {
    final profile = _users[identifier];
    if (profile == null || password != 'secret') {
      throw const AuthException('Incorrect ID or password.');
    }
    if (profile.role != role) {
      throw AuthException(
        'This account is registered as a ${profile.role.name}, not a ${role.name}.',
      );
    }
    _current = profile;
    _controller.add(profile);
    return profile;
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }

  Future<void> dispose() => _controller.close();
}

void main() {
  testWidgets(
      'AuthGate routes Student and Driver logins, rejects role mismatch, and logs out',
      (WidgetTester tester) async {
    final authService = FakeAuthService();
    addTearDown(authService.dispose);

    await tester.pumpWidget(BusTrackerApp(authService: authService));
    await tester.pumpAndSettle();

    expect(find.text('Campus Bus Tracker'), findsOneWidget);
    expect(find.text('University Number or Email'), findsOneWidget);

    // Reject wrong role
    await tester.enterText(find.byType(TextFormField).at(0), 'DRV-104');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Continue as Student'));
    await tester.pumpAndSettle();
    expect(
      find.text('This account is registered as a driver, not a student.'),
      findsOneWidget,
    );

    // Log in as student
    await tester.enterText(find.byType(TextFormField).at(0), 'U20261234');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Continue as Student'));
    await tester.pumpAndSettle();

    expect(find.text('Student Bus Tracker'), findsOneWidget);
    expect(find.text('Welcome, Asha Rao'), findsOneWidget);
    expect(find.text('U20261234 · Assigned bus: bus-01'), findsOneWidget);

    // Logout back to login
    await tester.tap(find.byIcon(Icons.logout_rounded));
    await tester.pumpAndSettle();

    // Switch to Driver role and log in
    await tester.tap(find.text('Driver'));
    await tester.pumpAndSettle();
    expect(find.text('Driver ID or Email'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'DRV-104');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Continue as Driver'));
    await tester.pumpAndSettle();

    expect(find.text('Driver Console'), findsOneWidget);
    expect(find.text('Ramesh Kumar'), findsOneWidget);
    expect(find.text('DRV-104 · Bus: bus-01'), findsOneWidget);

    // Toggle morning trip
    await tester.tap(find.text('Start Morning Trip'));
    await tester.pumpAndSettle();
    expect(find.text('Morning Pickup Active'), findsOneWidget);
    expect(find.text('Stop Trip'), findsOneWidget);
  });
}
