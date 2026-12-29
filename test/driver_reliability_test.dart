import 'dart:async';

import 'package:bus_tracker/features/driver/driver_home_screen.dart';
import 'package:bus_tracker/shared/models/bus_info.dart';
import 'package:bus_tracker/shared/models/bus_stop.dart';
import 'package:bus_tracker/shared/models/live_location.dart';
import 'package:bus_tracker/shared/models/user_profile.dart';
import 'package:bus_tracker/shared/services/auth_service.dart';
import 'package:bus_tracker/shared/services/location_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _NoopAuthService implements AuthService {
  @override
  Stream<UserProfile?> get authStateChanges => const Stream.empty();

  @override
  Future<UserProfile> signIn({
    required String identifier,
    required String password,
    required AppRole role,
  }) =>
      throw UnimplementedError();

  @override
  Future<UserProfile> registerPreRegisteredAccount({
    required String identifier,
    required String email,
    required String password,
    required AppRole role,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

class _FlakyLocationService implements LocationService {
  final _controller = StreamController<LiveLocation>.broadcast();
  bool shouldFailPublish = true;
  int publishAttempts = 0;

  @override
  Future<void> ensurePermission() async {}

  @override
  Stream<LiveLocation> positionStream(String busId) => _controller.stream;

  @override
  Future<void> publishLocation(LiveLocation location) async {
    publishAttempts += 1;
    if (shouldFailPublish) {
      throw Exception('Network unavailable');
    }
  }

  @override
  Future<void> setBusOnline(String busId, {required bool isOnline}) async {}

  @override
  Stream<LiveLocation?> watchBusLocation(String busId) => const Stream.empty();

  @override
  Stream<List<BusStop>> watchBusStops(String busId) => const Stream.empty();

  @override
  Future<BusInfo?> getBusInfo(String busId) async => null;

  @override
  Stream<List<RouteWaypoint>> watchRouteWaypoints(String busId) =>
      const Stream.empty();

  @override
  Future<void> saveRouteWaypoints(
    String busId,
    List<RouteWaypoint> waypoints,
  ) async {}

  @override
  Future<void> upsertStop(BusStop stop) async {}

  @override
  Future<void> deleteStop(String busId, String stopId) async {}

  void emit(LiveLocation location) => _controller.add(location);

  Future<void> dispose() => _controller.close();
}

void main() {
  testWidgets('DriverHomeScreen shows retry warning on upload failure and clears on recovery',
      (WidgetTester tester) async {
    final locationService = _FlakyLocationService();
    addTearDown(locationService.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: DriverHomeScreen(
          profile: const UserProfile(
            uid: 'drv-1',
            role: AppRole.driver,
            identifier: 'DRV000',
            fullName: 'Test Driver',
            assignedBusId: 'bus-01',
          ),
          authService: _NoopAuthService(),
          locationService: locationService,
        ),
      ),
    );

    await tester.tap(find.text('Start Morning Trip'));
    await tester.pump();
    await tester.pump();

    final firstLoc = LiveLocation(
      busId: 'bus-01',
      latitude: 17.385,
      longitude: 78.4867,
      speedMps: 5.0,
      isOnline: true,
      updatedAtMs: DateTime(2026, 12, 28, 7, 30, 0).millisecondsSinceEpoch,
    );

    // First upload fails -> retry warning shown
    locationService.emit(firstLoc);
    await tester.pump();
    await tester.pump();
    expect(
      find.text('Sync delayed (attempt 1). Will retry automatically.'),
      findsOneWidget,
    );

    // Network recovers -> retry succeeds and clears banner
    locationService.shouldFailPublish = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();

    expect(
      find.text('Sync delayed (attempt 1). Will retry automatically.'),
      findsNothing,
    );
    expect(find.textContaining('Synced 07:30:00'), findsOneWidget);
    expect(locationService.publishAttempts, 2);

    // Stop trip cleanly to cancel any pending timers
    await tester.ensureVisible(find.text('Stop Trip'));
    await tester.tap(find.text('Stop Trip'));
    await tester.pump();
    await tester.pump();
  });
}
