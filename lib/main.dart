import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'features/auth/auth_gate.dart';
import 'firebase_options.dart';
import 'shared/services/auth_service.dart';
import 'shared/services/location_service.dart';
import 'shared/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(
    BusTrackerApp(
      authService: FirebaseAuthService(),
      locationService: FirebaseLocationService(),
    ),
  );
}

class BusTrackerApp extends StatelessWidget {
  const BusTrackerApp({
    super.key,
    required this.authService,
    this.locationService,
  });

  final AuthService authService;
  final LocationService? locationService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Campus Bus Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: AuthGate(
        authService: authService,
        locationService: locationService,
      ),
    );
  }
}
