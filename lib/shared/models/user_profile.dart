enum AppRole {
  student,
  driver,
  admin;

  static AppRole fromString(String value) {
    return switch (value) {
      'driver' => AppRole.driver,
      'admin' => AppRole.admin,
      _ => AppRole.student,
    };
  }
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.role,
    required this.identifier,
    required this.fullName,
    this.assignedBusId,
    this.pickupStopId,
  });

  final String uid;
  final AppRole role;
  final String identifier;
  final String fullName;
  final String? assignedBusId;
  final String? pickupStopId;

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'role': role.name,
      'identifier': identifier,
      'fullName': fullName,
      'assignedBusId': assignedBusId,
      'pickupStopId': pickupStopId,
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map, {String? uid}) {
    return UserProfile(
      uid: uid ?? (map['uid'] as String? ?? ''),
      role: AppRole.fromString(map['role'] as String? ?? 'student'),
      identifier: map['identifier'] as String? ?? '',
      fullName: map['fullName'] as String? ?? '',
      assignedBusId: map['assignedBusId'] as String?,
      pickupStopId: map['pickupStopId'] as String?,
    );
  }
}
