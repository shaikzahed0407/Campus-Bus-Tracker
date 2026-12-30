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
admin-web/                                  # Standalone Admin-only Web Dashboard (React + Vite + TS)
├── package.json
├── index.html
├── vite.config.ts
├── tsconfig.json
└── src/
    ├── firebase.ts                         # Firebase Web SDK config (student-bus-tracker-14e79)
    ├── types.ts                            # Shared TypeScript interfaces
    ├── adminService.ts                     # Admin auth + Firestore CRUD & live listeners
    ├── styles.css                          # Responsive dashboard, table, & dialog styles
    ├── main.tsx
    ├── App.tsx                             # Live Fleet, Buses & Stops, Users views
    └── components/
        ├── LoginView.tsx                   # Admin-only sign-in form
        ├── LiveFleetMap.tsx                # Live Leaflet / OpenStreetMap fleet map
        └── ModalDialog.tsx                 # Accessible native <dialog> wrapper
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
│   │   ├── admin_service.dart              # Admin CRUD for users, id_lookups, buses, & stops
│   │   ├── auth_service.dart               # Auth interface + FirebaseAuthService + id_lookups
│   │   └── location_service.dart           # Location interface + FirebaseLocationService
│   └── utils/
│       └── eta_calculator.dart             # Haversine distance, ETA, & approach detection
└── features/
    ├── admin/
    │   └── admin_home_screen.dart          # Admin dashboard (Buses, Stops, Users, Live Fleet)
    ├── auth/
    │   ├── auth_gate.dart                  # Persistent session listener & role router
    │   └── login_screen.dart               # Role login (Student / Driver / Admin)
    ├── driver/
    │   └── driver_home_screen.dart         # Start/Stop morning trip & live GPS broadcaster
    └── student/
        └── student_home_screen.dart        # Live OpenStreetMap view with bus marker
firestore.rules                             # Deployed Cloud Firestore security rules
test/
├── admin_dashboard_test.dart               # Widget test for Admin Buses, Users, & Live Fleet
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

### Phase 8: Admin Dashboard (Built-In Web/Mobile) — **DONE**
* Added `AdminService` interface + `FirebaseAdminService` for real-time CRUD across `users`, `id_lookups` (kept in sync automatically on add/edit/delete), `buses`, `buses/{busId}/stops`, and `live_locations`.
* Built `AdminHomeScreen` with 3 tabs:
  * **Buses:** Add/edit/delete buses, view Live/Offline status, assign driver UID, and manage route pickup stops via a dedicated dialog.
  * **Users:** Role filter chips (`All`, `Students`, `Drivers`, `Admins`), add/edit/delete user profiles, assign bus & pickup stop IDs, and optionally link login email → ID in `id_lookups`.
  * **Live Fleet:** Live overview of all buses showing Online/Offline status, coordinates, speed (km/h), and last update time.
* Wired `AuthGate` to route `AppRole.admin` to `AdminHomeScreen`, and added the **Admin** tab to `LoginScreen`.
* Added `test/admin_dashboard_test.dart`.
* Verified: `flutter analyze` (0 issues), `flutter test` (10/10 passed).

### Phase 9: Standalone Admin Web Dashboard (`admin-web/`) — **DONE** (`d53b68d`)
* Created a completely separate **React + TypeScript + Vite** Admin-only web application in `admin-web/` connected to the same `student-bus-tracker-14e79` Firebase project.
* **Flutter app unchanged:** Kept the built-in Admin option inside the Flutter app for now (to decide later whether to remove it when packaging the Student/Driver APKs).
* **Admin-only auth:** Accepts Admin ID (via `id_lookups`) or email + password; immediately denies and signs out non-admin accounts.
* **Views:**
  * **Live Fleet:** KPI cards, real-time Leaflet/OpenStreetMap fleet map with active bus markers, and responsive telemetry table.
  * **Buses & Stops:** Add/edit/delete buses, assign driver UID, and manage ordered pickup stops in a modal dialog.
  * **Users:** Role filter pills (`All`, `Students`, `Drivers`, `Admins`), search box, and add/edit/delete user profiles (syncs `users` and `id_lookups` together in a Firestore batch).

### Firebase Hosting Deployment (`admin-web`) — **DONE**
* Configured `hosting` in `firebase.json` (`public: "admin-web/dist"` with SPA rewrite to `/index.html`).
* Deployed live Admin Web Dashboard to: `https://student-bus-tracker-14e79.web.app`

### Release Android APK Build — **DONE**
* Configured Flutter to use `D:\AndroidSDK`, installed `ndk/28.2.13676358`, and added `-Djava.net.preferIPv4Stack=true` to `android/gradle.properties` so Gradle downloads work reliably over IPv4.
* Built installable release APK: `build\app\outputs\flutter-apk\app-release.apk` (**53.0 MB**), containing **Student + Driver** only (Admin hidden on mobile).

### Phase 13: Frozen Automatic Trip Route (`tripOrigin`) — **DONE** (`ca7b32c`)
* Added optional `tripOriginLat` / `tripOriginLng` to `LiveLocation` (Flutter & `admin-web`).
* On **Start Morning Trip**, the driver's first GPS fix is locked as `tripOrigin` in `live_locations/{busId}` (cleared automatically on **Stop Trip**).
* **Driver**, **Student**, and **`admin-web` Live Fleet** maps generate the automatic road-following route **once** from `tripOrigin → stop 1 → stop 2 → ...` and do **not** recalculate as the bus moves — preventing the route from looping back to visited stops and cutting OSRM API calls down to 1 per trip.
* **Mobile App Split (`!kIsWeb`):** Hidden the **Admin** tab on `LoginScreen` and guarded `AuthGate` on mobile builds so Android/iOS apps are strictly **Student + Driver**, while **Admin** uses the standalone `admin-web/` dashboard.
* Verified: `flutter analyze` (0 issues), `flutter test` (10/10 passed), and `admin-web` `npm run build` (0 errors).

### Phase 12: Custom Driver Route Waypoints — **DONE** (`ee009b9`)
* **Firestore Rules (`firestore.rules`):** Deployed update allowing assigned drivers to update `routeWaypoints` alongside `isActive` on `buses/{busId}`.
* **Data Model & Service:** Added `RouteWaypoint` + `routeWaypoints` to `BusInfo` (Flutter & `admin-web`) and `watchRouteWaypoints` / `saveRouteWaypoints` to `LocationService`.
* **Set Custom Route Screen (`ManageRouteScreen`):** Added to the **Driver** top-right dropdown menu — drivers tap guide points along the exact roads they want to take, see a live OSRM road-snapped preview, and use **Undo**, **Auto** (reset to automatic stop-to-stop routing), or **Save Route**.
* **Synced Across All Maps:** **Driver**, **Student**, and **`admin-web` Live Fleet** maps all automatically draw the driver's custom road-following route when set (and fall back cleanly to automatic routing if cleared).
* Verified: `firestore.rules` deployed, `flutter analyze` (0 issues), `flutter test` (10/10 passed), and `admin-web` `npm run build` (0 errors).

### Phase 11: Map Stop Picker, Road-Following Routes & Account Menu — **DONE** (`7cfa134`)
* **Firestore Rules (`firestore.rules`):** Deployed update allowing assigned drivers (`isAssignedDriver(busId)`) to **add, edit, and delete** pickup stops on their own bus (`buses/{busId}/stops/{stopId}`).
* **Real Road-Following Routing:** Added `RoutingService` (Flutter) and `routing.ts` (`admin-web`) using the free public **OSRM** driving route API with caching and automatic straight-line fallback when offline.
* **Driver Console (Flutter):**
  * **Always-on Live Map:** Shows pickup stops with order badges, live bus marker, and road-following route path even before starting the trip.
  * **Manage Pickup Spots (`ManageStopsScreen`):** Tap anywhere on the map to add/edit/delete pickup stops directly on the bus route.
* **Student Screen (Flutter):** Displays road-following route path from the bus through the pickup stops, respects **Auto-follow** and **Approach Alerts** toggles from **Settings**.
* **Top-Right Account Menu Dropdown (`AccountMenuButton`):** Replaced the single logout button with a dropdown containing user info, **Manage Pickup Spots** (driver), **Assigned Bus Details** & **Reload Bus Status** (student), **Settings**, **About**, and **Logout**.
* **Admin Web Dashboard (`admin-web`):**
  * Added **StopPickerMap** (Leaflet click-on-map add/edit/delete stop picker) inside the Stops modal.
  * Converted **Assigned Bus** and **Pickup Stop** in the Add/Edit User modal into dropdowns auto-populated from saved buses & stops.
  * Added pickup stop markers and **road-following route polylines** to the **Live Fleet** map.
* Verified: `firestore.rules` deployed, `flutter analyze` (0 issues), `flutter test` (10/10 passed), and `admin-web` `npm run build` (0 errors).
* **Admin Pre-Registration (`admin-web`):** Admins pre-register users **without an email or Firebase Auth UID** using only **Role**, **University No. / Driver ID**, **Full Name**, **Assigned Bus ID**, and **Pickup Stop ID** *(shown only for students)*. Duplicate IDs (and emails on edits) are blocked across `id_lookups` and `users`. Pending invites appear in **Pending Activation** inside the **Users** tab.
* **Self Sign-Up (Flutter App & `admin-web`):** First-time users tap **"First time? Create Account"**, enter their pre-registered ID, and **choose their own email & password**. An atomic Firestore batch creates `users/{uid}` and claims `id_lookups/{ID}` (`email`, `claimed: true`, `uid`) so nobody else can reuse that ID and future logins work with **either ID or email**. Duplicate emails are blocked by Firebase Auth.
* **Firestore Rules (`firestore.rules`):** Deployed `isUnclaimedLookup()` checks so users can only create their own `users/{uid}` profile and claim their `id_lookups/{ID}` entry **once** if it is unclaimed and matches their role. Existing accounts (`SG25ADI000`, `DRV000`, `ADMIN01`) are protected.
* Verified: `flutter analyze` (0 issues), `flutter test` (10/10 passed), `admin-web` `npm run build` (0 errors), and `firestore.rules` deployed.

### Phase 10: Invite-Only Account Activation & Duplicate Prevention — **DONE** (`9c36e12`, `079e9ca`)

---

## Remaining Phases / Optional Future Enhancements
* **Single-Device Session Lock (Security):** Prevent the same user account from staying logged in on two phones simultaneously by tracking `users/{uid}.activeSessionId` and listening in `AuthGate` (new login kicks out the old device, stops any active driver GPS trip, and shows a sign-out reason message).
* Add Firebase Cloud Messaging (FCM) push notifications (requires Cloud Functions / Blaze plan for automated server-side proximity triggers).
* Add `passedStopIds` per trip to mark visited stops grey with a checkmark and skip them when calculating ETAs/approach alerts.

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
