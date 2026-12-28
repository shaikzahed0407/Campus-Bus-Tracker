import 'package:bus_tracker/shared/models/user_profile.dart';
import 'package:bus_tracker/shared/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('identifierToEmail maps student and driver IDs cleanly', () {
    expect(
      identifierToEmail(' U2026 1234 ', AppRole.student),
      'u20261234@students.busapp.local',
    );
    expect(
      identifierToEmail('DRV-104', AppRole.driver),
      'drv-104@drivers.busapp.local',
    );
    expect(
      identifierToEmail('ADMIN-1', AppRole.admin),
      'admin-1@admins.busapp.local',
    );
    expect(
      identifierToEmail(' TestStudent@gmail.com ', AppRole.student),
      'teststudent@gmail.com',
    );
  });
}
