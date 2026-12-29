import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/models/bus_info.dart';
import '../../shared/models/bus_stop.dart';
import '../../shared/models/live_location.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/services/auth_service.dart';
import '../../shared/services/location_service.dart';
import '../../shared/services/routing_service.dart';
import '../../shared/utils/eta_calculator.dart';
import '../../shared/widgets/account_menu_button.dart';

class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({
    super.key,
    required this.profile,
    required this.authService,
    this.locationService,
    this.routingService,
  });

  final UserProfile profile;
  final AuthService authService;
  final LocationService? locationService;
  final RoutingService? routingService;

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  static const _autoCenterInterval = Duration(seconds: 4);

  final MapController _mapController = MapController();
  late final LocationService _locationService;
  late final RoutingService _routingService;
  late final bool _ownsRoutingService;

  StreamSubscription<LiveLocation?>? _locationSub;
  StreamSubscription<List<BusStop>>? _stopsSub;
  StreamSubscription<List<RouteWaypoint>>? _routeWaypointsSub;
  Timer? _autoCenterTimer;

  LiveLocation? _location;
  List<BusStop> _stops = const [];
  List<RouteWaypoint> _customWaypoints = const [];
  List<LatLng> _routePoints = const [];
  String? _lastRouteKey;
  Object? _streamError;
  bool _isReloading = false;
  bool _mapReady = false;
  bool _autoFollow = true;
  bool _showApproachAlerts = true;
  LatLng? _lastCenteredLatLng;
  LatLng? _pendingCenterLatLng;

  @override
  void initState() {
    super.initState();
    _locationService = widget.locationService ?? FirebaseLocationService();
    _ownsRoutingService = widget.routingService == null;
    _routingService = widget.routingService ?? RoutingService();
    _subscribeToBus();
    _startAutoCenterTimer();
  }

  @override
  void didUpdateWidget(covariant StudentHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.assignedBusId != widget.profile.assignedBusId) {
      _subscribeToBus();
    }
  }

  @override
  void dispose() {
    _autoCenterTimer?.cancel();
    _locationSub?.cancel();
    _stopsSub?.cancel();
    _routeWaypointsSub?.cancel();
    _mapController.dispose();
    if (_ownsRoutingService) {
      _routingService.dispose();
    }
    super.dispose();
  }

  String? get _busId {
    final id = widget.profile.assignedBusId?.trim();
    return (id == null || id.isEmpty) ? null : id;
  }

  void _startAutoCenterTimer() {
    _autoCenterTimer?.cancel();
    _autoCenterTimer = Timer.periodic(_autoCenterInterval, (_) {
      if (!mounted || !_autoFollow) return;
      final location = _location;
      if (location == null ||
          !location.isOnline ||
          !_hasValidCoordinates(location)) {
        return;
      }
      final target = LatLng(location.latitude, location.longitude);
      _centerMapOn(target, onlyIfMoved: true);
    });
  }

  Future<void> _refreshRoute() async {
    final location = _location;
    if (location == null ||
        !location.isOnline ||
        !_hasValidCoordinates(location)) {
      _lastRouteKey = null;
      if (mounted && _routePoints.isNotEmpty) {
        setState(() => _routePoints = const []);
      }
      return;
    }

    final waypoints = _customWaypoints.length >= 2
        ? _customWaypoints.map((w) => LatLng(w.latitude, w.longitude)).toList()
        : _stops.isEmpty
            ? const <LatLng>[]
            : <LatLng>[
                if (location.hasTripOrigin)
                  LatLng(location.tripOriginLat!, location.tripOriginLng!),
                ..._stops.map((s) => LatLng(s.latitude, s.longitude)),
              ];

    if (waypoints.length < 2) {
      _lastRouteKey = null;
      if (mounted && _routePoints.isNotEmpty) {
        setState(() => _routePoints = const []);
      }
      return;
    }

    final key = waypoints
        .map((p) =>
            '${p.latitude.toStringAsFixed(4)},${p.longitude.toStringAsFixed(4)}')
        .join(';');
    if (key == _lastRouteKey) {
      return;
    }
    _lastRouteKey = key;

    final points = await _routingService.getRoadRoute(waypoints);
    if (!mounted) return;
    setState(() => _routePoints = points);
  }

  void _subscribeToBus() {
    _locationSub?.cancel();
    _stopsSub?.cancel();
    _routeWaypointsSub?.cancel();

    final busId = _busId;
    if (busId == null) {
      return;
    }

    _locationSub = _locationService.watchBusLocation(busId).listen(
      (location) {
        if (!mounted) return;
        final wasOffline = !(_location?.isOnline ?? false);
        setState(() {
          _location = location;
          _streamError = null;
          _isReloading = false;
        });

        if (location != null &&
            location.isOnline &&
            _hasValidCoordinates(location)) {
          final target = LatLng(location.latitude, location.longitude);
          _pendingCenterLatLng = target;
          if (wasOffline) {
            _mapReady = false;
            _lastCenteredLatLng = null;
          }
          _refreshRoute();
        } else {
          _mapReady = false;
          _pendingCenterLatLng = null;
          _lastCenteredLatLng = null;
          _routePoints = const [];
        }
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _streamError = error;
          _isReloading = false;
        });
      },
    );

    _stopsSub = _locationService.watchBusStops(busId).listen(
      (stops) {
        if (!mounted) return;
        setState(() {
          _stops = stops;
        });
        _refreshRoute();
      },
      onError: (_) {},
    );

    _routeWaypointsSub = _locationService.watchRouteWaypoints(busId).listen(
      (waypoints) {
        if (!mounted) return;
        setState(() {
          _customWaypoints = waypoints;
        });
        _refreshRoute();
      },
      onError: (_) {},
    );
  }

  void _reloadBusStatus() {
    setState(() {
      _isReloading = true;
      _streamError = null;
    });
    _subscribeToBus();
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (mounted && _isReloading) {
        setState(() {
          _isReloading = false;
        });
      }
    });
  }

  Future<void> _showAssignedBusDialog() async {
    final busId = _busId;
    final assignedStop = _stops
        .where((s) => s.id == widget.profile.pickupStopId)
        .firstOrNull;
    final busInfo =
        busId == null ? null : await _locationService.getBusInfo(busId);
    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Assigned Bus Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bus ID: ${busId ?? 'Not assigned'}'),
            if (busInfo != null) ...[
              const SizedBox(height: 6),
              Text('Route: ${busInfo.routeName}'),
              const SizedBox(height: 6),
              Text('Plate Number: ${busInfo.plateNumber}'),
              const SizedBox(height: 6),
              Text('Status: ${busInfo.isActive ? 'Live' : 'Offline'}'),
            ],
            const SizedBox(height: 6),
            Text(
              'Pickup Stop: ${assignedStop?.name ?? widget.profile.pickupStopId ?? 'Not assigned'}',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openSettingsDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Student Settings'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-follow bus on map'),
                subtitle: const Text('Re-center every 4 seconds while live'),
                value: _autoFollow,
                onChanged: (value) {
                  setState(() => _autoFollow = value);
                  setDialogState(() {});
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Approach alerts'),
                subtitle: const Text('Show banner when bus is within 1 km'),
                value: _showApproachAlerts,
                onChanged: (value) {
                  setState(() => _showApproachAlerts = value);
                  setDialogState(() {});
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  void _centerMapOn(LatLng target, {bool onlyIfMoved = false}) {
    if (!_mapReady) {
      _pendingCenterLatLng = target;
      return;
    }

    if (onlyIfMoved && _lastCenteredLatLng != null) {
      final moved = (_lastCenteredLatLng!.latitude - target.latitude).abs() > 1e-6 ||
          (_lastCenteredLatLng!.longitude - target.longitude).abs() > 1e-6;
      if (!moved) return;
    }

    try {
      final currentZoom = _mapController.camera.zoom;
      _mapController.move(target, currentZoom);
      _lastCenteredLatLng = target;
      _pendingCenterLatLng = null;
    } catch (_) {
      _pendingCenterLatLng = target;
    }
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
    final location = _location;
    final isOnline = location?.isOnline ?? false;

    EtaResult? eta;
    if (isOnline && location != null && _hasValidCoordinates(location)) {
      final targetStop = EtaCalculator.pickTargetStop(
        stops: _stops,
        location: location,
        assignedStopId: widget.profile.pickupStopId,
      );
      if (targetStop != null) {
        eta = EtaCalculator.estimateForStop(
          location: location,
          stop: targetStop,
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Bus Tracker'),
        actions: [
          AccountMenuButton(
            profile: widget.profile,
            onLogout: widget.authService.signOut,
            extraActions: [
              AccountMenuAction(
                value: 'bus',
                label: 'Assigned Bus',
                icon: Icons.directions_bus_outlined,
                onSelected: _showAssignedBusDialog,
              ),
              if (busId != null)
                AccountMenuAction(
                  value: 'reload',
                  label: 'Reload Bus Status',
                  icon: Icons.refresh_rounded,
                  onSelected: _reloadBusStatus,
                ),
              AccountMenuAction(
                value: 'settings',
                label: 'Settings',
                icon: Icons.settings_outlined,
                onSelected: _openSettingsDialog,
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: busId == null
              ? _buildNoBusState(theme, displayName, busLabel)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildStatusHeader(
                      theme: theme,
                      displayName: displayName,
                      busLabel: busLabel,
                      isOnline: isOnline,
                    ),
                    if (_showApproachAlerts &&
                        eta != null &&
                        (eta.isApproaching || eta.hasArrived)) ...[
                      const SizedBox(height: 12),
                      _buildApproachAlertBanner(theme, eta),
                    ],
                    const SizedBox(height: 16),
                    Expanded(
                      child: _buildMapCard(
                        theme: theme,
                        location: location,
                        isOnline: isOnline,
                        eta: eta,
                      ),
                    ),
                  ],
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

  Widget _buildApproachAlertBanner(ThemeData theme, EtaResult eta) {
    final bgColor =
        eta.hasArrived ? Colors.green.shade100 : Colors.amber.shade100;
    final fgColor =
        eta.hasArrived ? Colors.green.shade900 : Colors.amber.shade900;
    final message = eta.hasArrived
        ? 'Bus is arriving now at ${eta.stop.name}!'
        : 'Bus is approaching ${eta.stop.name} (${eta.formattedEta} · ${eta.formattedDistance})';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fgColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(
            eta.hasArrived
                ? Icons.notifications_active_rounded
                : Icons.directions_bus_filled_rounded,
            color: fgColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: fgColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapCard({
    required ThemeData theme,
    required LiveLocation? location,
    required bool isOnline,
    required EtaResult? eta,
  }) {
    if (_streamError != null) {
      return Card(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Unable to load live bus location: $_streamError',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _isReloading ? null : _reloadBusStatus,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Reload'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!isOnline || !_hasValidCoordinates(location)) {
      return Card(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isOnline ? Icons.gps_not_fixed_rounded : Icons.schedule_rounded,
                  size: 64,
                  color: theme.colorScheme.primary.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 12),
                Text(
                  isOnline
                      ? 'Waiting for GPS Signal...'
                      : 'Waiting for Bus to Start',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isOnline
                      ? 'Your driver started the trip. Waiting for the first location reading.'
                      : 'Your bus is currently offline. The live map will appear automatically once the driver starts the morning pickup.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _isReloading ? null : _reloadBusStatus,
                  icon: _isReloading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                  label: Text(_isReloading ? 'Checking...' : 'Reload'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final busLatLng = LatLng(location!.latitude, location.longitude);
    final stopMarkers = _stops.map((stop) {
      final isAssigned = stop.id == widget.profile.pickupStopId;
      return Marker(
        point: LatLng(stop.latitude, stop.longitude),
        width: isAssigned ? 40 : 34,
        height: isAssigned ? 40 : 34,
        child: Tooltip(
          message: '${stop.order}. ${stop.name}',
          child: Container(
            decoration: BoxDecoration(
              color: isAssigned
                  ? theme.colorScheme.primary
                  : Colors.orange.shade700,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Icon(
              isAssigned ? Icons.star_rounded : Icons.location_on_rounded,
              color: Colors.white,
              size: isAssigned ? 22 : 18,
            ),
          ),
        ),
      );
    }).toList();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: busLatLng,
              initialZoom: 15.5,
              onMapReady: () {
                _mapReady = true;
                _lastCenteredLatLng = busLatLng;
                final pending = _pendingCenterLatLng;
                if (pending != null) {
                  _centerMapOn(pending, onlyIfMoved: true);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.studentbustracker.bus_tracker',
              ),
              if (_routePoints.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 4.5,
                      color: theme.colorScheme.primary.withValues(alpha: 0.8),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  ...stopMarkers,
                  Marker(
                    point: busLatLng,
                    width: 48,
                    height: 48,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.green.shade700,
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
              onPressed: () => _centerMapOn(busLatLng),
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
                    if (eta != null) ...[
                      Text(
                        '${eta.stop.name}: ${eta.formattedEta} (${eta.formattedDistance})',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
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
