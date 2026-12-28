import 'package:bus_tracker/shared/models/bus_info.dart';
import 'package:bus_tracker/shared/models/live_location.dart';
import 'package:bus_tracker/shared/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UserProfile serializes and deserializes cleanly', () {
    const profile = UserProfile(
      uid: 'uid-1',
      role: AppRole.student,
      identifier: 'U20261234',
      fullName: 'Asha Rao',
      assignedBusId: 'bus-01',
      pickupStopId: 'stop-a',
    );

    final restored = UserProfile.fromMap(profile.toMap());
    expect(restored.uid, 'uid-1');
    expect(restored.role, AppRole.student);
    expect(restored.identifier, 'U20261234');
    expect(restored.fullName, 'Asha Rao');
    expect(restored.assignedBusId, 'bus-01');
    expect(restored.pickupStopId, 'stop-a');
  });

  test('BusInfo serializes and deserializes cleanly', () {
    const bus = BusInfo(
      id: 'bus-01',
      routeName: 'North Gate Morning',
      plateNumber: 'TS-09-AB-1234',
      driverUid: 'drv-uid-1',
      isActive: true,
    );

    final restored = BusInfo.fromMap(bus.toMap());
    expect(restored.id, 'bus-01');
    expect(restored.routeName, 'North Gate Morning');
    expect(restored.plateNumber, 'TS-09-AB-1234');
    expect(restored.driverUid, 'drv-uid-1');
    expect(restored.isActive, isTrue);
  });

  test('LiveLocation serializes and deserializes cleanly', () {
    const loc = LiveLocation(
      busId: 'bus-01',
      latitude: 17.385,
      longitude: 78.4867,
      speedMps: 8.5,
      isOnline: true,
      updatedAtMs: 1735368000000,
    );

    final restored = LiveLocation.fromMap(loc.toMap());
    expect(restored.busId, 'bus-01');
    expect(restored.latitude, 17.385);
    expect(restored.longitude, 78.4867);
    expect(restored.speedMps, 8.5);
    expect(restored.isOnline, isTrue);
    expect(restored.updatedAtMs, 1735368000000);
  });
}
