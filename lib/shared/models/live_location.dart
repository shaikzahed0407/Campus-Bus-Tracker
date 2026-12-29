class LiveLocation {
  const LiveLocation({
    required this.busId,
    required this.latitude,
    required this.longitude,
    required this.speedMps,
    required this.isOnline,
    required this.updatedAtMs,
    this.tripOriginLat,
    this.tripOriginLng,
  });

  final String busId;
  final double latitude;
  final double longitude;
  final double speedMps;
  final bool isOnline;
  final int updatedAtMs;
  final double? tripOriginLat;
  final double? tripOriginLng;

  bool get hasTripOrigin =>
      tripOriginLat != null &&
      tripOriginLng != null &&
      (tripOriginLat != 0.0 || tripOriginLng != 0.0);

  LiveLocation copyWith({
    double? tripOriginLat,
    double? tripOriginLng,
  }) {
    return LiveLocation(
      busId: busId,
      latitude: latitude,
      longitude: longitude,
      speedMps: speedMps,
      isOnline: isOnline,
      updatedAtMs: updatedAtMs,
      tripOriginLat: tripOriginLat ?? this.tripOriginLat,
      tripOriginLng: tripOriginLng ?? this.tripOriginLng,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'busId': busId,
      'latitude': latitude,
      'longitude': longitude,
      'speedMps': speedMps,
      'isOnline': isOnline,
      'updatedAtMs': updatedAtMs,
      if (tripOriginLat != null) 'tripOriginLat': tripOriginLat,
      if (tripOriginLng != null) 'tripOriginLng': tripOriginLng,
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
      tripOriginLat: (map['tripOriginLat'] as num?)?.toDouble(),
      tripOriginLng: (map['tripOriginLng'] as num?)?.toDouble(),
    );
  }
}
