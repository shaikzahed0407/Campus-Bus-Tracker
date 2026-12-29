import 'dart:async';

import 'package:bus_tracker/main.dart';
import 'package:bus_tracker/shared/models/bus_info.dart';
import 'package:bus_tracker/shared/models/bus_stop.dart';
import 'package:bus_tracker/shared/models/live_location.dart';
import 'package:bus_tracker/shared/models/user_profile.dart';
import 'package:bus_tracker/shared/services/auth_service.dart';
import 'package:bus_tracker/shared/services/location_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class FakeAuthService implements AuthService {
  FakeAuthService({Map<String, UserProfile>? users})
      : _users = users ??
            const {
              'SG25ADI000': UserProfile(
                uid: 'stu-1',
                role: AppRole.student,
                identifier: 'SG25ADI000',
                fullName: 'Test Student',
                assignedBusId: 'bus-01',
                pickupStopId: 'stop-1',
              ),
              'DRV000': UserProfile(
                uid: 'drv-1',
                role: AppRole.driver,
                identifier: 'DRV000',
                fullName: 'Test Driver',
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
  Future<UserProfile> registerPreRegisteredAccount({
    required String identifier,
    required String email,
    required String password,
    required AppRole role,
  }) async {
    throw const AuthException('Not pre-registered in test.');
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }

  Future<void> dispose() => _controller.close();
}

class FakeLocationService implements LocationService {
  final _controller = StreamController<LiveLocation>.broadcast();
  final _busWatchController = StreamController<LiveLocation?>.broadcast();
  final _stopsController = StreamController<List<BusStop>>.broadcast();
  final List<LiveLocation> published = [];
  bool? lastOnlineState;
  LiveLocation? _latest;
  List<BusStop> stops = const [
    BusStop(
      id: 'stop-1',
      busId: 'bus-01',
      name: 'Main Gate',
      latitude: 17.390,
      longitude: 78.4867,
      order: 1,
    ),
  ];

  @override
  Future<void> ensurePermission() async {}

  @override
  Stream<LiveLocation> positionStream(String busId) => _controller.stream;

  @override
  Future<void> publishLocation(LiveLocation location) async {
    published.add(location);
    _latest = location;
    _busWatchController.add(location);
  }

  @override
  Future<void> setBusOnline(String busId, {required bool isOnline}) async {
    lastOnlineState = isOnline;
    if (!isOnline && _latest != null) {
      _latest = LiveLocation(
        busId: _latest!.busId,
        latitude: _latest!.latitude,
        longitude: _latest!.longitude,
        speedMps: 0,
        isOnline: false,
        updatedAtMs: _latest!.updatedAtMs,
      );
      _busWatchController.add(_latest);
    }
  }

  @override
  Stream<LiveLocation?> watchBusLocation(String busId) async* {
    yield _latest;
    yield* _busWatchController.stream;
  }

  @override
  Stream<List<BusStop>> watchBusStops(String busId) async* {
    yield stops;
    yield* _stopsController.stream;
  }

  @override
  Future<BusInfo?> getBusInfo(String busId) async => const BusInfo(
        id: 'bus-01',
        routeName: 'Morning Route',
        plateNumber: 'BUS-01',
      );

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

  void emit(LiveLocation location) {
    _latest = location;
    _controller.add(location);
    _busWatchController.add(location);
  }

  Future<void> dispose() async {
    await _controller.close();
    await _busWatchController.close();
    await _stopsController.close();
  }
}

void main() {
  testWidgets(
      'AuthGate routes Student and Driver logins, rejects role mismatch, and streams GPS',
      (WidgetTester tester) async {
    final authService = FakeAuthService();
    final locationService = FakeLocationService();
    addTearDown(authService.dispose);
    addTearDown(locationService.dispose);

    await tester.pumpWidget(
      BusTrackerApp(
        authService: authService,
        locationService: locationService,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Campus Bus Tracker'), findsOneWidget);
    expect(find.text('University Number or Email'), findsOneWidget);

    // Reject wrong role
    await tester.enterText(find.byType(TextFormField).at(0), 'DRV000');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Continue as Student'));
    await tester.pumpAndSettle();
    expect(
      find.text('This account is registered as a driver, not a student.'),
      findsOneWidget,
    );

    // Log in as student
    await tester.enterText(find.byType(TextFormField).at(0), 'SG25ADI000');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Continue as Student'));
    await tester.pumpAndSettle();

    expect(find.text('Student Bus Tracker'), findsOneWidget);
    expect(find.text('Welcome, Test Student'), findsOneWidget);
    expect(find.text('SG25ADI000 · Assigned bus: bus-01'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Waiting for Bus to Start'), findsOneWidget);
    expect(find.text('Reload'), findsOneWidget);

    // Emit a live bus location near stop-1 and verify map + ETA + alert appear
    locationService.emit(
      LiveLocation(
        busId: 'bus-01',
        latitude: 17.385,
        longitude: 78.4867,
        speedMps: 10.0,
        isOnline: true,
        updatedAtMs: DateTime(2026, 12, 28, 7, 30, 0).millisecondsSinceEpoch,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Live'), findsOneWidget);
    expect(find.textContaining('Main Gate:'), findsOneWidget);
    expect(find.textContaining('Bus is approaching Main Gate'), findsOneWidget);
    expect(find.textContaining('17.38500'), findsOneWidget);
    expect(find.textContaining('36.0 km/h'), findsOneWidget);
    expect(find.byTooltip('Center on bus'), findsOneWidget);

    // Going back offline hides the map and shows waiting message again
    locationService.emit(
      LiveLocation(
        busId: 'bus-01',
        latitude: 17.385,
        longitude: 78.4867,
        speedMps: 0.0,
        isOnline: false,
        updatedAtMs: DateTime(2026, 12, 28, 7, 35, 0).millisecondsSinceEpoch,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Waiting for Bus to Start'), findsOneWidget);
    expect(find.byTooltip('Center on bus'), findsNothing);

    // Logout via top-right account menu dropdown
    await tester.tap(find.byTooltip('Account menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    // Switch to Driver role and log in
    await tester.tap(find.text('Driver'));
    await tester.pumpAndSettle();
    expect(find.text('Driver ID or Email'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'DRV000');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Continue as Driver'));
    await tester.pumpAndSettle();

    expect(find.text('Driver Console'), findsOneWidget);
    expect(find.text('Test Driver'), findsOneWidget);
    expect(find.text('DRV000 · Bus: bus-01'), findsOneWidget);
    // Driver map is always visible even before starting the trip
    expect(find.byTooltip('Center on bus'), findsOneWidget);

    // Start morning trip and emit a fake GPS coordinate
    await tester.tap(find.text('Start Morning Trip'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Stop Trip'), findsOneWidget);
    expect(locationService.lastOnlineState, isTrue);

    locationService.emit(
      LiveLocation(
        busId: 'bus-01',
        latitude: 17.385,
        longitude: 78.4867,
        speedMps: 10.0,
        isOnline: true,
        updatedAtMs: DateTime(2026, 12, 28, 7, 30, 0).millisecondsSinceEpoch,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('17.38500'), findsOneWidget);
    expect(find.textContaining('78.48670'), findsOneWidget);
    expect(locationService.published, hasLength(1));

    // Stop trip
    await tester.ensureVisible(find.text('Stop Trip'));
    await tester.tap(find.text('Stop Trip'));
    await tester.pump();
    await tester.pump();
    expect(locationService.lastOnlineState, isFalse);
    expect(find.text('Start Morning Trip'), findsOneWidget);
  });
}
