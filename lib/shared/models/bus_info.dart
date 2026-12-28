class BusInfo {
  const BusInfo({
    required this.id,
    required this.routeName,
    required this.plateNumber,
    this.driverUid,
    this.isActive = false,
  });

  final String id;
  final String routeName;
  final String plateNumber;
  final String? driverUid;
  final bool isActive;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'routeName': routeName,
      'plateNumber': plateNumber,
      'driverUid': driverUid,
      'isActive': isActive,
    };
  }

  factory BusInfo.fromMap(Map<String, dynamic> map, {String? id}) {
    return BusInfo(
      id: id ?? (map['id'] as String? ?? ''),
      routeName: map['routeName'] as String? ?? '',
      plateNumber: map['plateNumber'] as String? ?? '',
      driverUid: map['driverUid'] as String?,
      isActive: map['isActive'] as bool? ?? false,
    );
  }
}
