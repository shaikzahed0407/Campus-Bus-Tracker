import 'package:bus_tracker/shared/models/bus_stop.dart';
import 'package:bus_tracker/shared/models/live_location.dart';
import 'package:bus_tracker/shared/utils/eta_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const stopA = BusStop(
    id: 'stop-a',
    busId: 'bus-01',
    name: 'Main Gate',
    latitude: 17.3850,
    longitude: 78.4867,
    order: 1,
  );

  const stopB = BusStop(
    id: 'stop-b',
    busId: 'bus-01',
    name: 'Library Circle',
    latitude: 17.3920,
    longitude: 78.4867,
    order: 2,
  );

  test('BusStop serializes and deserializes cleanly', () {
    final restored = BusStop.fromMap(stopA.toMap());
    expect(restored.id, 'stop-a');
    expect(restored.busId, 'bus-01');
    expect(restored.name, 'Main Gate');
    expect(restored.latitude, 17.3850);
    expect(restored.longitude, 78.4867);
    expect(restored.order, 1);
  });

  test('EtaCalculator detects approaching and arrived states accurately', () {
    const approachingLoc = LiveLocation(
      busId: 'bus-01',
      latitude: 17.3800,
      longitude: 78.4867,
      speedMps: 8.0,
      isOnline: true,
      updatedAtMs: 0,
    );
    final approaching = EtaCalculator.estimateForStop(
      location: approachingLoc,
      stop: stopA,
    );
    expect(approaching.isApproaching, isTrue);
    expect(approaching.hasArrived, isFalse);
    expect(approaching.etaMinutes, greaterThanOrEqualTo(1));

    const arrivedLoc = LiveLocation(
      busId: 'bus-01',
      latitude: 17.3852,
      longitude: 78.4867,
      speedMps: 2.0,
      isOnline: true,
      updatedAtMs: 0,
    );
    final arrived = EtaCalculator.estimateForStop(
      location: arrivedLoc,
      stop: stopA,
    );
    expect(arrived.hasArrived, isTrue);
    expect(arrived.formattedEta, 'Arriving now');
  });

  test('EtaCalculator prefers assignedStopId over nearest stop', () {
    const nearStopA = LiveLocation(
      busId: 'bus-01',
      latitude: 17.3851,
      longitude: 78.4867,
      speedMps: 5.0,
      isOnline: true,
      updatedAtMs: 0,
    );

    final assigned = EtaCalculator.pickTargetStop(
      stops: const [stopA, stopB],
      location: nearStopA,
      assignedStopId: 'stop-b',
    );
    expect(assigned?.id, 'stop-b');

    final nearest = EtaCalculator.pickTargetStop(
      stops: const [stopA, stopB],
      location: nearStopA,
    );
    expect(nearest?.id, 'stop-a');
  });
}
