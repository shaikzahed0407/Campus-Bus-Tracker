import 'dart:async';

import 'package:bus_tracker/features/admin/admin_home_screen.dart';
import 'package:bus_tracker/shared/models/bus_info.dart';
import 'package:bus_tracker/shared/models/bus_stop.dart';
import 'package:bus_tracker/shared/models/live_location.dart';
import 'package:bus_tracker/shared/models/user_profile.dart';
import 'package:bus_tracker/shared/services/admin_service.dart';
import 'package:bus_tracker/shared/services/auth_service.dart';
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

class _FakeAdminService implements AdminService {
  final _busesCtrl = StreamController<List<BusInfo>>.broadcast();
  final _usersCtrl = StreamController<List<UserProfile>>.broadcast();
  final _locsCtrl = StreamController<Map<String, LiveLocation>>.broadcast();
  final _stopsCtrl = StreamController<List<BusStop>>.broadcast();

  final List<BusInfo> _buses = [
    const BusInfo(
      id: 'bus-01',
      routeName: 'Morning Pickup Route',
      plateNumber: 'BUS-01',
      driverUid: 'drv-1',
      isActive: true,
    ),
  ];

  final List<UserProfile> _users = [
    const UserProfile(
      uid: 'stu-1',
      role: AppRole.student,
      identifier: 'SG25ADI000',
      fullName: 'Test Student',
      assignedBusId: 'bus-01',
    ),
    const UserProfile(
      uid: 'drv-1',
      role: AppRole.driver,
      identifier: 'DRV000',
      fullName: 'Test Driver',
      assignedBusId: 'bus-01',
    ),
  ];

  @override
  Stream<List<BusInfo>> watchBuses() async* {
    yield List.of(_buses);
    yield* _busesCtrl.stream;
  }

  @override
  Stream<List<UserProfile>> watchUsers() async* {
    yield List.of(_users);
    yield* _usersCtrl.stream;
  }

  @override
  Stream<List<BusStop>> watchStops(String busId) async* {
    yield const [];
    yield* _stopsCtrl.stream;
  }

  @override
  Stream<Map<String, LiveLocation>> watchLiveLocations() async* {
    yield {
      'bus-01': LiveLocation(
        busId: 'bus-01',
        latitude: 17.385,
        longitude: 78.4867,
        speedMps: 8.0,
        isOnline: true,
        updatedAtMs: DateTime(2026, 12, 28, 7, 30, 0).millisecondsSinceEpoch,
      ),
    };
    yield* _locsCtrl.stream;
  }

  @override
  Future<void> upsertBus(BusInfo bus) async {
    _buses.add(bus);
    _busesCtrl.add(List.of(_buses));
  }

  @override
  Future<void> deleteBus(String busId) async {
    _buses.removeWhere((b) => b.id == busId);
    _busesCtrl.add(List.of(_buses));
  }

  @override
  Future<void> upsertUser(UserProfile profile, {String? loginEmail}) async {
    _users.add(profile);
    _usersCtrl.add(List.of(_users));
  }

  @override
  Future<void> deleteUser(UserProfile profile) async {
    _users.removeWhere((u) => u.uid == profile.uid);
    _usersCtrl.add(List.of(_users));
  }

  @override
  Future<void> upsertStop(BusStop stop) async {}

  @override
  Future<void> deleteStop(String busId, String stopId) async {}

  Future<void> dispose() async {
    await _busesCtrl.close();
    await _usersCtrl.close();
    await _locsCtrl.close();
    await _stopsCtrl.close();
  }
}

void main() {
  testWidgets('AdminHomeScreen switches across Buses, Users, and Live Fleet tabs',
      (WidgetTester tester) async {
    final adminService = _FakeAdminService();
    addTearDown(adminService.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: AdminHomeScreen(
          profile: const UserProfile(
            uid: 'adm-1',
            role: AppRole.admin,
            identifier: 'ADMIN01',
            fullName: 'Campus Admin',
          ),
          authService: _NoopAuthService(),
          adminService: adminService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Buses tab
    expect(find.text('Admin · Buses'), findsOneWidget);
    expect(find.textContaining('bus-01 · Morning Pickup Route'), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);

    // Users tab + role filter
    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();
    expect(find.text('Admin · Users'), findsOneWidget);
    expect(find.textContaining('Test Student (SG25ADI000)'), findsOneWidget);
    expect(find.textContaining('Test Driver (DRV000)'), findsOneWidget);

    await tester.tap(find.text('Drivers'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Test Student'), findsNothing);
    expect(find.textContaining('Test Driver (DRV000)'), findsOneWidget);

    // Live Fleet tab
    await tester.tap(find.text('Live Fleet'));
    await tester.pumpAndSettle();
    expect(find.text('Admin · Live Fleet'), findsOneWidget);
    expect(find.text('bus-01'), findsOneWidget);
    expect(find.textContaining('17.38500'), findsOneWidget);
  });
}
