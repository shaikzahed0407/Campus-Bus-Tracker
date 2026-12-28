class BusStop {
  const BusStop({
    required this.id,
    required this.busId,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.order,
  });

  final String id;
  final String busId;
  final String name;
  final double latitude;
  final double longitude;
  final int order;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'busId': busId,
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'order': order,
    };
  }

  factory BusStop.fromMap(
    Map<String, dynamic> map, {
    String? id,
    String? busId,
  }) {
    return BusStop(
      id: id ?? (map['id'] as String? ?? ''),
      busId: busId ?? (map['busId'] as String? ?? ''),
      name: map['name'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      order: (map['order'] as num?)?.toInt() ?? 0,
    );
  }
}
