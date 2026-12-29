import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/services/admin_service.dart';
import '../../shared/services/auth_service.dart';
import '../../shared/services/location_service.dart';
import '../admin/admin_home_screen.dart';
import '../driver/driver_home_screen.dart';
import '../student/student_home_screen.dart';
import 'login_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.authService,
    this.locationService,
    this.adminService,
  });

  final AuthService authService;
  final LocationService? locationService;
  final AdminService? adminService;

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
          AppRole.admin => kIsWeb
              ? AdminHomeScreen(
                  profile: profile,
                  authService: authService,
                  adminService: adminService,
                )
              : Scaffold(
                  body: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.admin_panel_settings_outlined, size: 56),
                          const SizedBox(height: 12),
                          const Text(
                            'Admin access is available on the Admin Web Dashboard.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: authService.signOut,
                            child: const Text('Sign Out'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          AppRole.student => StudentHomeScreen(
              profile: profile,
              authService: authService,
              locationService: locationService,
            ),
        };
      },
    );
  }
}
