import 'dart:math' as math;

import '../models/bus_stop.dart';
import '../models/live_location.dart';

class EtaResult {
  const EtaResult({
    required this.stop,
    required this.distanceMeters,
    required this.etaMinutes,
    required this.isApproaching,
    required this.hasArrived,
  });

  final BusStop stop;
  final double distanceMeters;
  final int etaMinutes;
  final bool isApproaching;
  final bool hasArrived;

  String get formattedDistance {
    if (distanceMeters >= 1000) {
      return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
    }
    return '${distanceMeters.round()} m';
  }

  String get formattedEta {
    if (hasArrived) {
      return 'Arriving now';
    }
    if (etaMinutes <= 1) {
      return '~1 min';
    }
    return '~$etaMinutes min';
  }
}

class EtaCalculator {
  /// Default city bus speed (~25 km/h) used when the bus is stopped or slow.
  static const double defaultSpeedMps = 7.0;

  /// Distance threshold (meters) where the student gets an approach alert.
  static const double approachingThresholdMeters = 1000.0;

  /// Distance threshold (meters) considered "arriving now".
  static const double arrivedThresholdMeters = 100.0;

  static double distanceMeters({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) {
    const earthRadiusMeters = 6371000.0;
    final dLat = _toRadians(endLat - startLat);
    final dLng = _toRadians(endLng - startLng);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(startLat)) *
            math.cos(_toRadians(endLat)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadiusMeters * c;
  }

  static EtaResult estimateForStop({
    required LiveLocation location,
    required BusStop stop,
  }) {
    final meters = distanceMeters(
      startLat: location.latitude,
      startLng: location.longitude,
      endLat: stop.latitude,
      endLng: stop.longitude,
    );

    final effectiveSpeed =
        location.speedMps >= 2.0 ? location.speedMps : defaultSpeedMps;
    final minutes = (meters / effectiveSpeed / 60.0).ceil();

    final hasArrived = meters <= arrivedThresholdMeters;
    final isApproaching = !hasArrived && meters <= approachingThresholdMeters;

    return EtaResult(
      stop: stop,
      distanceMeters: meters,
      etaMinutes: hasArrived ? 0 : (minutes < 1 ? 1 : minutes),
      isApproaching: isApproaching,
      hasArrived: hasArrived,
    );
  }

  static BusStop? pickTargetStop({
    required List<BusStop> stops,
    required LiveLocation location,
    String? assignedStopId,
  }) {
    if (stops.isEmpty) {
      return null;
    }

    if (assignedStopId != null && assignedStopId.isNotEmpty) {
      for (final stop in stops) {
        if (stop.id == assignedStopId) {
          return stop;
        }
      }
    }

    BusStop nearest = stops.first;
    var bestDistance = distanceMeters(
      startLat: location.latitude,
      startLng: location.longitude,
      endLat: nearest.latitude,
      endLng: nearest.longitude,
    );

    for (final stop in stops.skip(1)) {
      final d = distanceMeters(
        startLat: location.latitude,
        startLng: location.longitude,
        endLat: stop.latitude,
        endLng: stop.longitude,
      );
      if (d < bestDistance) {
        bestDistance = d;
        nearest = stop;
      }
    }

    return nearest;
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;
}
