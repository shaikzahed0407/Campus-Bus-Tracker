class LiveLocation {
  const LiveLocation({
    required this.busId,
    required this.latitude,
    required this.longitude,
    required this.speedMps,
    required this.isOnline,
    required this.updatedAtMs,
  });

  final String busId;
  final double latitude;
  final double longitude;
  final double speedMps;
  final bool isOnline;
  final int updatedAtMs;

  Map<String, dynamic> toMap() {
    return {
      'busId': busId,
      'latitude': latitude,
      'longitude': longitude,
      'speedMps': speedMps,
      'isOnline': isOnline,
      'updatedAtMs': updatedAtMs,
    };
  }

  factory LiveLocation.fromMap(Map<String, dynamic> map, {String? busId}) {
    return LiveLocation(
      busId: busId ?? (map['busId'] as String? ?? ''),
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      speedMps: (map['speedMps'] as num?)?.toDouble() ?? 0.0,
      isOnline: map['isOnline'] as bool? ?? false,
      updatedAtMs: (map['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}
