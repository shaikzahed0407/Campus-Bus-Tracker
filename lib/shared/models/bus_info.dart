class RouteWaypoint {
  const RouteWaypoint({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  Map<String, dynamic> toMap() {
    return {
      'lat': latitude,
      'lng': longitude,
    };
  }

  factory RouteWaypoint.fromMap(Map<String, dynamic> map) {
    return RouteWaypoint(
      latitude: (map['lat'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['lng'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class BusInfo {
  const BusInfo({
    required this.id,
    required this.routeName,
    required this.plateNumber,
    this.driverUid,
    this.isActive = false,
    this.routeWaypoints = const [],
  });

  final String id;
  final String routeName;
  final String plateNumber;
  final String? driverUid;
  final bool isActive;
  final List<RouteWaypoint> routeWaypoints;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'routeName': routeName,
      'plateNumber': plateNumber,
      'driverUid': driverUid,
      'isActive': isActive,
      'routeWaypoints': routeWaypoints.map((w) => w.toMap()).toList(),
    };
  }

  factory BusInfo.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawWaypoints = map['routeWaypoints'];
    final waypoints = rawWaypoints is List
        ? rawWaypoints
            .whereType<Map>()
            .map(
              (item) => RouteWaypoint.fromMap(Map<String, dynamic>.from(item)),
            )
            .toList()
        : const <RouteWaypoint>[];

    return BusInfo(
      id: id ?? (map['id'] as String? ?? ''),
      routeName: map['routeName'] as String? ?? '',
      plateNumber: map['plateNumber'] as String? ?? '',
      driverUid: map['driverUid'] as String?,
      isActive: map['isActive'] as bool? ?? false,
      routeWaypoints: waypoints,
    );
  }
}
