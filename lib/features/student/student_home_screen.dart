import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/models/live_location.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/services/auth_service.dart';
import '../../shared/services/location_service.dart';

class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({
    super.key,
    required this.profile,
    required this.authService,
    this.locationService,
  });

  final UserProfile profile;
  final AuthService authService;
  final LocationService? locationService;

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  final MapController _mapController = MapController();
  late final LocationService _locationService;
  Stream<LiveLocation?>? _busLocationStream;

  @override
  void initState() {
    super.initState();
    _locationService = widget.locationService ?? FirebaseLocationService();
    _subscribeToBus();
  }

  @override
  void didUpdateWidget(covariant StudentHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.assignedBusId != widget.profile.assignedBusId) {
      _subscribeToBus();
    }
  }

  void _subscribeToBus() {
    final busId = _busId;
    _busLocationStream =
        busId == null ? null : _locationService.watchBusLocation(busId);
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  String? get _busId {
    final id = widget.profile.assignedBusId?.trim();
    return (id == null || id.isEmpty) ? null : id;
  }

  String _formatUpdatedAt(int updatedAtMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(updatedAtMs);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  bool _hasValidCoordinates(LiveLocation? location) {
    if (location == null) return false;
    return location.latitude != 0.0 || location.longitude != 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayName = widget.profile.fullName.isNotEmpty
        ? widget.profile.fullName
        : widget.profile.identifier;
    final busId = _busId;
    final busLabel = busId != null
        ? 'Assigned bus: $busId'
        : 'Assigned bus: Not assigned yet';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Bus Tracker'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: widget.authService.signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: busId == null
              ? _buildNoBusState(theme, displayName, busLabel)
              : StreamBuilder<LiveLocation?>(
                  stream: _busLocationStream,
                  builder: (context, snapshot) {
                    final location = snapshot.data;
                    final isOnline = location?.isOnline ?? false;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildStatusHeader(
                          theme: theme,
                          displayName: displayName,
                          busLabel: busLabel,
                          isOnline: isOnline,
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: _buildMapCard(
                            theme: theme,
                            snapshot: snapshot,
                            location: location,
                            isOnline: isOnline,
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildNoBusState(
    ThemeData theme,
    String displayName,
    String busLabel,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStatusHeader(
          theme: theme,
          displayName: displayName,
          busLabel: busLabel,
          isOnline: false,
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Card(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.directions_bus_outlined,
                      size: 64,
                      color: theme.colorScheme.outline,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No Bus Assigned',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ask your school or college admin to assign a bus to your account.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusHeader({
    required ThemeData theme,
    required String displayName,
    required String busLabel,
    required bool isOnline,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: isOnline
                  ? Colors.green.shade100
                  : theme.colorScheme.primaryContainer,
              child: Icon(
                Icons.directions_bus_rounded,
                color: isOnline
                    ? Colors.green.shade800
                    : theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome, $displayName',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${widget.profile.identifier} · $busLabel',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Chip(
              label: Text(isOnline ? 'Live' : 'Offline'),
              visualDensity: VisualDensity.compact,
              avatar: Icon(
                Icons.circle,
                size: 10,
                color: isOnline
                    ? Colors.green.shade700
                    : theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapCard({
    required ThemeData theme,
    required AsyncSnapshot<LiveLocation?> snapshot,
    required LiveLocation? location,
    required bool isOnline,
  }) {
    if (snapshot.hasError) {
      return Card(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Unable to load live bus location: ${snapshot.error}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ),
      );
    }

    if (!_hasValidCoordinates(location)) {
      return Card(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isOnline ? Icons.gps_not_fixed_rounded : Icons.map_outlined,
                  size: 64,
                  color: theme.colorScheme.primary.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 12),
                Text(
                  isOnline
                      ? 'Waiting for GPS Signal...'
                      : 'Bus Is Currently Offline',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isOnline
                      ? 'Your driver started the trip. Waiting for the first location reading.'
                      : 'The live map will appear as soon as your driver starts the morning pickup.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final busLatLng = LatLng(location!.latitude, location.longitude);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: busLatLng,
              initialZoom: 15.5,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.studentbustracker.bus_tracker',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: busLatLng,
                    width: 48,
                    height: 48,
                    child: Container(
                      decoration: BoxDecoration(
                        color: isOnline
                            ? Colors.green.shade700
                            : theme.colorScheme.outline,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.directions_bus_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Positioned(
            top: 12,
            right: 12,
            child: FloatingActionButton.small(
              tooltip: 'Center on bus',
              onPressed: () => _mapController.move(busLatLng, 15.5),
              child: const Icon(Icons.my_location_rounded),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Material(
              elevation: 2,
              borderRadius: BorderRadius.circular(12),
              color: Colors.white.withValues(alpha: 0.95),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Lat: ${location.latitude.toStringAsFixed(5)}   '
                      'Lng: ${location.longitude.toStringAsFixed(5)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Speed: ${(location.speedMps * 3.6).toStringAsFixed(1)} km/h · '
                      'Updated ${_formatUpdatedAt(location.updatedAtMs)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
