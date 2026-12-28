import 'package:material_ui/material_ui.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/services/auth_service.dart';
import '../../shared/services/location_service.dart';
import '../driver/driver_home_screen.dart';
import '../student/student_home_screen.dart';
import 'login_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.authService,
    this.locationService,
  });

  final AuthService authService;
  final LocationService? locationService;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile?>(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final profile = snapshot.data;
        if (profile == null) {
          return LoginScreen(authService: authService);
        }

        return switch (profile.role) {
          AppRole.driver => DriverHomeScreen(
              profile: profile,
              authService: authService,
              locationService: locationService,
            ),
          AppRole.student || AppRole.admin => StudentHomeScreen(
              profile: profile,
              authService: authService,
              locationService: locationService,
            ),
        };
      },
    );
  }
}
