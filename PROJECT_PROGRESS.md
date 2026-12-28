# Campus Bus Tracker — Project Progress & Roadmap

A single cross-platform mobile application (built with **Flutter + Firebase**) where **students** track their assigned college/school/university bus in real time during morning pickups, and **drivers** broadcast live GPS locations from their mobile phone.

---

## Tech Stack
* **Mobile / Web App:** Dart + Flutter 3.50.4 (stable), Material 3 (`package:material_ui/material_ui.dart`)
* **Backend & Real-Time Sync:** Firebase (`student-bus-tracker-14e79`, Spark free plan)
  * Firebase Authentication (Email/Password + ID lookup)
  * Cloud Firestore (real-time streams & role-based security rules)
* **Location & Maps:** `geolocator` (GPS streaming) + `flutter_map` & `latlong2` (OpenStreetMap — no API billing required)
* **Version Control:** Git (clean checkpoint commit after every verified phase)

---

## Project Structure
```text
lib/
├── main.dart                               # App entry point & Firebase initialization
├── firebase_options.dart                   # Generated FlutterFire config (Android, iOS, Web)
├── shared/
│   ├── theme/app_theme.dart                # Material 3 light theme
│   ├── models/
│   │   ├── user_profile.dart               # users/{uid} model & AppRole enum
│   │   ├── bus_info.dart                   # buses/{busId} model
│   │   ├── bus_stop.dart                   # buses/{busId}/stops/{stopId} model
│   │   └── live_location.dart              # live_locations/{busId} model
│   ├── services/
│   │   ├── auth_service.dart               # Auth interface + FirebaseAuthService + id_lookups
│   │   └── location_service.dart           # Location interface + FirebaseLocationService
│   └── utils/
│       └── eta_calculator.dart             # Haversine distance, ETA, & approach detection
└── features/
    ├── auth/
    │   ├── auth_gate.dart                  # Persistent session listener & role router
    │   └── login_screen.dart               # Dual-role login (ID or Email + Password)
    ├── driver/
    │   └── driver_home_screen.dart         # Start/Stop morning trip & live GPS broadcaster
    └── student/
        └── student_home_screen.dart        # Live OpenStreetMap view with bus marker
firestore.rules                             # Deployed Cloud Firestore security rules
test/
├── auth_service_test.dart                  # Unit tests for ID/email mapping
├── driver_reliability_test.dart            # Widget test for GPS upload retry & recovery
├── eta_calculator_test.dart                # Unit tests for BusStop & ETA calculations
├── models_test.dart                        # Unit tests for data model serialization
└── widget_test.dart                        # End-to-end widget tests (auth + GPS + map + stops)
```

---

## Firestore Schema (Deployed Rules in `firestore.rules`)

| Collection | Document ID | Key Fields | Access Rule Summary |
| :--- | :--- | :--- | :--- |
| `users` | Auth `uid` | `uid`, `role` (`student`/`driver`/`admin`), `identifier`, `fullName`, `assignedBusId`, `pickupStopId` | User reads own profile; admins manage all. |
| `id_lookups` | Uppercase ID (e.g. `SG25ADI000`, `DRV000`) | `email`, `role` | Exact single-doc `get` allowed for login; `list` blocked; writes admin-only. |
| `buses` | `busId` (e.g. `bus-01`) | `id`, `routeName`, `plateNumber`, `driverUid` (exact camelCase), `isActive` | Signed-in read; assigned driver can update `isActive`; admins manage all. |
| `buses/{busId}/stops` | `stopId` (e.g. `stop-1`) | `id`, `busId`, `name`, `latitude`, `longitude`, `order` | Signed-in read; admins manage all. |
| `live_locations` | `busId` (e.g. `bus-01`) | `busId`, `latitude`, `longitude`, `speedMps`, `isOnline`, `updatedAtMs` | Signed-in read; assigned driver or admin updates; single doc overwritten per bus. |

### Current Test Accounts
* **Student:** `SG25ADI000` or `teststudent@gmail.com` → assigned to `bus-01`
* **Driver:** `DRV000` or `testdriver@gmail.com` → assigned to `bus-01` (`buses/bus-01.driverUid`)

---

## Completed Phases

### Phase 1: Project Setup & Dual-Role Shell — **DONE** (`9eff33b`)
* Installed Flutter SDK 3.50.4 (stable) on `D:\flutter` and added to Windows User `PATH`.
* Scaffolded `bus_tracker` (`android`, `ios`, `web`).
* Built Material 3 theme, role-switching `LoginScreen`, placeholder `StudentHomeScreen`, and `DriverHomeScreen` with local trip toggle.
* Migrated imports to `package:material_ui/material_ui.dart` for Flutter 3.50+ compliance.
* Verified: `flutter analyze` (0 issues), `flutter test` (passed).

### Phase 2: Backend & Data Schema (Firebase) — **DONE** (`1dfd769`, `cc6e46b`)
* Created Firebase project **`student-bus-tracker-14e79`** (Spark plan) with Authentication (Email/Password) and Cloud Firestore (Standard edition, Production mode).
* Added typed data models (`UserProfile`, `BusInfo`, `LiveLocation`) and unit tests.
* Wrote `firestore.rules` with strict role-based access control.
* Added `firebase_core`, `firebase_auth`, `cloud_firestore`, installed `firebase-tools` and `flutterfire_cli`.
* Configured FlutterFire for Android, iOS, and Web (`lib/firebase_options.dart`, `firebase.json`, `android/app/google-services.json`).
* Initialized Firebase cleanly in `main.dart`.
* Verified: `flutter analyze` (0 issues), `flutter test` (4/4 passed).

### Phase 3: Role-Based Login — **DONE** (`7795615`, `7ee9dbb`, `c36a3fa`, `067eaf6`)
* Built `AuthService` interface + `FirebaseAuthService` and reactive `AuthGate` for persistent login sessions.
* Wired `LoginScreen`, `StudentHomeScreen`, and `DriverHomeScreen` to real Firebase Auth & Firestore profiles with loading/error states and wrong-role rejection.
* Added `id_lookups` support so users can sign in with **either** their **University Number / Driver ID** **or** their **email** using the same password.
* Configured `firebase.json` and deployed `firestore.rules` to Cloud Firestore.
* Verified: `flutter analyze` (0 issues), `flutter test` (5/5 passed), and live login tested in Chrome.

### Phase 4: Driver GPS Sender (Foreground) — **DONE** (`8753bcc`, `d8daf90`)
* Added `geolocator` plus Android (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`) and iOS (`NSLocationWhenInUseUsageDescription`) location permissions.
* Built `LocationService` interface + `FirebaseLocationService` to check/request permissions, stream GPS positions, throttle Firestore writes to every ~3 seconds, and update `buses/{busId}.isActive` + `live_locations/{busId}`.
* Wired `DriverHomeScreen` with **Start Morning Trip / Stop Trip**, **Live / Offline** status badge, live Lat/Lng/speed/time card, scrollable layout for smaller screens, and safe non-blocking stream cancellation.
* Updated error display to surface exact Firebase/location errors (helped catch the `driverUID` → `driverUid` typo in Firestore).
* Verified: `flutter analyze` (0 issues), `flutter test` (5/5 passed), and live Firestore GPS updates confirmed in Chrome.

### Phase 5: Student Live Map — **DONE** (`c06b4d0`)
* Added `flutter_map` and `latlong2` (OpenStreetMap).
* Extended `LocationService` with `watchBusLocation(busId)` for real-time Firestore snapshots.
* Upgraded `StudentHomeScreen` with a cached Firestore stream, interactive OpenStreetMap, moving bus marker (green when Live, grey when Offline), **Center on bus** button, speed/coordinates/timestamp overlay, and clean offline/empty/error states.
* Verified: `flutter analyze` (0 issues), `flutter test` (5/5 passed), and end-to-end Driver → Firestore → Student live map tested in Chrome.

### Phase 6: Background Tracking & Reliability — **DONE**
* Added Android background tracking permissions (`ACCESS_BACKGROUND_LOCATION`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`, `POST_NOTIFICATIONS`, `WAKE_LOCK`) in `AndroidManifest.xml`.
* Added iOS background location mode (`NSLocationAlwaysAndWhenInUseUsageDescription`, `UIBackgroundModes: location`) in `Info.plist`.
* Upgraded `FirebaseLocationService.positionStream` with platform-aware `AndroidSettings` (foreground notification + wake lock + 4s interval) and `AppleSettings` (`automotiveNavigation`, background updates enabled), keeping Web clean for Chrome testing.
* Added automatic poor-network retry handling in `DriverHomeScreen` (pending upload queue, non-overlapping upload guard, 5s retry timer, clear `Synced HH:MM:SS` indicator, and automatic recovery banner clearing).
* Added `test/driver_reliability_test.dart` verifying upload failure warning and recovery.
* Verified: `flutter analyze` (0 issues), `flutter test` (6/6 passed).
* *(Reminder: Install Android Studio / Android SDK on `D:\Android` when ready to test locked-screen background tracking on a real Android phone or emulator.)*

### Phase 7: Stops, ETA & Approach Alerts — **DONE**
* Added `BusStop` model (`buses/{busId}/stops/{stopId}`) and deployed updated `firestore.rules`.
* Added `EtaCalculator` (Haversine distance, ETA minutes using live speed or 25 km/h fallback, `isApproaching` within 1 km, and `hasArrived` within 100 m).
* Extended `LocationService` with `watchBusStops(busId)`.
* Upgraded `StudentHomeScreen`:
  * **Offline state:** Hides/turns off the map when the bus is offline and shows **"Waiting for Bus to Start"** with a built-in **Reload** button (plus a refresh icon in the app bar).
  * **Auto-follow:** Automatically re-centers the map on the bus's new GPS position every **4 seconds** while Live (manual **Center on bus** button still available).
  * **Stops & ETA:** Plots route stop markers (highlighting the student's assigned `pickupStopId`), shows stop distance & ETA in the overlay card, and displays an in-app **Approach Alert Banner** when the bus is within 1 km or arriving.
* Added `test/eta_calculator_test.dart` and expanded `test/widget_test.dart` to verify offline hiding, reload button, ETA, approach banner, and returning to offline state.
* Verified: `flutter analyze` (0 issues), `flutter test` (9/9 passed), and `firestore.rules` deployed.

---

## Remaining Phases (Roadmap)

### Phase 8: Web Admin Dashboard *(Next / Optional)*
* Build a separate lightweight web admin panel (React/Next.js or Flutter Web) connected to the same `student-bus-tracker-14e79` Firebase project.
* Allow admins to add/edit/remove students, drivers, buses, routes, and pickup stops (automatically creating matching `users` and `id_lookups` documents).
* Update `PROJECT_PROGRESS.md` and commit verified checkpoint.

---

## Quick Commands
```powershell
# Run app in Chrome
flutter run -d chrome

# Analyze & run all automated tests
flutter analyze
flutter test

# Deploy updated Firestore security rules
firebase deploy --only firestore:rules --project student-bus-tracker-14e79
```

*(Note: Use two Chrome windows — one normal, one Incognito — to test Driver `DRV000` and Student `SG25ADI000` side by side. In Chrome DevTools, press `F12` → `Ctrl+Shift+P` → `Sensors` to simulate moving GPS coordinates.)*
