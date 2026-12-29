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
import '../../shared/widgets/account_menu_button.dart';
import 'manage_route_screen.dart';
import 'manage_stops_screen.dart';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({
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
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  static const _minPublishInterval = Duration(seconds: 3);
  static const _autoCenterInterval = Duration(seconds: 4);

  final MapController _mapController = MapController();
  late final LocationService _locationService;
  late final RoutingService _routingService;
  late final bool _ownsRoutingService;

  StreamSubscription<LiveLocation>? _locationSub;
  StreamSubscription<List<BusStop>>? _stopsSub;
  StreamSubscription<List<RouteWaypoint>>? _routeWaypointsSub;
  Timer? _retryTimer;
  Timer? _autoCenterTimer;
  DateTime? _lastPublishAt;
  LiveLocation? _lastLocation;
  LiveLocation? _pendingLocation;
  List<BusStop> _stops = const [];
  List<RouteWaypoint> _customWaypoints = const [];
  List<LatLng> _routePoints = const [];
  LatLng? _tripOrigin;
  String? _lastRouteKey;

  bool _isTripActive = false;
  bool _isBusy = false;
  bool _isUploading = false;
  bool _autoFollow = true;
  bool _mapReady = false;
  LatLng? _lastCenteredLatLng;
  int _consecutiveUploadFailures = 0;
  int? _lastSyncedAtMs;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _locationService = widget.locationService ?? FirebaseLocationService();
    _ownsRoutingService = widget.routingService == null;
    _routingService = widget.routingService ?? RoutingService();
    _subscribeStops();
    _startAutoCenterTimer();
  }

  @override
  void dispose() {
    _autoCenterTimer?.cancel();
    _retryTimer?.cancel();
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

  void _subscribeStops() {
    _stopsSub?.cancel();
    _routeWaypointsSub?.cancel();
    final busId = _busId;
    if (busId == null) return;
    _stopsSub = _locationService.watchBusStops(busId).listen((stops) {
      if (!mounted) return;
      setState(() {
        _stops = stops;
      });
      _refreshRoute();
    });
    _routeWaypointsSub =
        _locationService.watchRouteWaypoints(busId).listen((waypoints) {
      if (!mounted) return;
      setState(() {
        _customWaypoints = waypoints;
      });
      _refreshRoute();
    });
  }

  void _startAutoCenterTimer() {
    _autoCenterTimer?.cancel();
    _autoCenterTimer = Timer.periodic(_autoCenterInterval, (_) {
      if (!mounted || !_autoFollow || !_mapReady) return;
      final loc = _lastLocation;
      if (loc == null || (loc.latitude == 0 && loc.longitude == 0)) return;
      final target = LatLng(loc.latitude, loc.longitude);
      _centerMapOn(target, onlyIfMoved: true);
    });
  }

  Future<void> _refreshRoute() async {
    final waypoints = <LatLng>[];
    if (_customWaypoints.length >= 2) {
      waypoints.addAll(
        _customWaypoints.map((w) => LatLng(w.latitude, w.longitude)),
      );
    } else {
      final origin = _tripOrigin;
      if (origin != null && (origin.latitude != 0 || origin.longitude != 0)) {
        waypoints.add(origin);
      }
      for (final stop in _stops) {
        waypoints.add(LatLng(stop.latitude, stop.longitude));
      }
    }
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

  void _centerMapOn(LatLng target, {bool onlyIfMoved = false}) {
    if (!_mapReady) return;
    if (onlyIfMoved && _lastCenteredLatLng != null) {
      final moved = (_lastCenteredLatLng!.latitude - target.latitude).abs() > 1e-6 ||
          (_lastCenteredLatLng!.longitude - target.longitude).abs() > 1e-6;
      if (!moved) return;
    }
    try {
      _mapController.move(target, _mapController.camera.zoom);
      _lastCenteredLatLng = target;
    } catch (_) {}
  }

  LatLng get _initialMapCenter {
    final loc = _lastLocation;
    if (loc != null && (loc.latitude != 0 || loc.longitude != 0)) {
      return LatLng(loc.latitude, loc.longitude);
    }
    if (_stops.isNotEmpty) {
      return LatLng(_stops.first.latitude, _stops.first.longitude);
    }
    return const LatLng(17.385, 78.4867);
  }

  Future<void> _openManageStops() async {
    final busId = _busId;
    if (busId == null) {
      setState(() {
        _errorMessage =
            'No bus is assigned to your account. Ask your admin to assign one.';
      });
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ManageStopsScreen(
          busId: busId,
          locationService: _locationService,
          initialCenter: _initialMapCenter,
        ),
      ),
    );
  }

  Future<void> _openManageRoute() async {
    final busId = _busId;
    if (busId == null) {
      setState(() {
        _errorMessage =
            'No bus is assigned to your account. Ask your admin to assign one.';
      });
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ManageRouteScreen(
          busId: busId,
          locationService: _locationService,
          routingService: _routingService,
          stops: _stops,
          initialWaypoints: _customWaypoints,
          initialCenter: _initialMapCenter,
        ),
      ),
    );
  }

  void _openSettingsDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Driver Settings'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-follow bus on map'),
                subtitle: const Text('Re-center every 4 seconds while moving'),
                value: _autoFollow,
                onChanged: (value) {
                  setState(() => _autoFollow = value);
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

  Future<void> _startTrip() async {
    final busId = _busId;
    if (busId == null) {
      setState(() {
        _errorMessage =
            'No bus is assigned to your account. Ask your admin to assign one.';
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      await _locationService.ensurePermission();
      await _locationService.setBusOnline(busId, isOnline: true);

      _lastPublishAt = null;
      _pendingLocation = null;
      _consecutiveUploadFailures = 0;
      _lastSyncedAtMs = null;
      _tripOrigin = null;
      _lastRouteKey = null;

      _locationSub = _locationService.positionStream(busId).listen(
        (location) {
          if (!mounted) return;
          final isFirstFix = _tripOrigin == null &&
              (location.latitude != 0 || location.longitude != 0);
          final enriched = isFirstFix
              ? location.copyWith(
                  tripOriginLat: location.latitude,
                  tripOriginLng: location.longitude,
                )
              : location;

          setState(() {
            _lastLocation = enriched;
            if (isFirstFix) {
              _tripOrigin = LatLng(location.latitude, location.longitude);
            }
          });

          if (isFirstFix) {
            _refreshRoute();
          }

          _pendingLocation = enriched;
          final now = DateTime.now();
          final shouldThrottle = _lastPublishAt != null &&
              now.difference(_lastPublishAt!) < _minPublishInterval &&
              _consecutiveUploadFailures == 0;
          if (!shouldThrottle) {
            _uploadPendingLocation();
          }
        },
        onError: (_) {
          if (!mounted) return;
          setState(() {
            _errorMessage = 'Lost GPS signal. Check location settings.';
          });
        },
      );

      if (!mounted) return;
      setState(() {
        _isTripActive = true;
      });
    } on LocationFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to start the trip: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _uploadPendingLocation() async {
    final location = _pendingLocation;
    if (location == null || _isUploading) {
      return;
    }

    _isUploading = true;
    _lastPublishAt = DateTime.now();
    _retryTimer?.cancel();

    try {
      await _locationService.publishLocation(location);
      if (!mounted) return;
      final wasSameLocation = identical(_pendingLocation, location);
      if (wasSameLocation) {
        _pendingLocation = null;
      }
      setState(() {
        _consecutiveUploadFailures = 0;
        _lastSyncedAtMs = location.updatedAtMs;
        _errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _consecutiveUploadFailures += 1;
        _errorMessage =
            'Sync delayed (attempt $_consecutiveUploadFailures). Will retry automatically.';
      });
      _retryTimer = Timer(const Duration(seconds: 5), () {
        if (mounted && _isTripActive && _pendingLocation != null) {
          _uploadPendingLocation();
        }
      });
    } finally {
      _isUploading = false;
    }
  }

  Future<void> _stopTrip() async {
    final busId = _busId;
    final sub = _locationSub;
    _locationSub = null;
    _retryTimer?.cancel();
    _pendingLocation = null;
    _tripOrigin = null;
    _lastRouteKey = null;

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      sub?.cancel();
      if (busId != null) {
        await _locationService.setBusOnline(busId, isOnline: false);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Stopped GPS locally, but failed to mark bus offline.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isTripActive = false;
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _handleLogout() async {
    if (_isTripActive) {
      await _stopTrip();
    }
    await widget.authService.signOut();
  }

  String _formatUpdatedAt(int updatedAtMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(updatedAtMs);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busLabel = _busId != null ? 'Bus: $_busId' : 'Bus: Not assigned yet';
    final loc = _lastLocation;
    final hasBusPos = loc != null && (loc.latitude != 0 || loc.longitude != 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Console'),
        actions: [
          AccountMenuButton(
            profile: widget.profile,
            onLogout: () {
              if (!_isBusy) _handleLogout();
            },
            extraActions: [
              AccountMenuAction(
                value: 'stops',
                label: 'Manage Pickup Spots',
                icon: Icons.pin_drop_outlined,
                onSelected: _openManageStops,
              ),
              AccountMenuAction(
                value: 'route',
                label: 'Set Custom Route',
                icon: Icons.alt_route_rounded,
                onSelected: _openManageRoute,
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: _isTripActive
                            ? Colors.green.shade100
                            : theme.colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.location_on_rounded,
                          color: _isTripActive
                              ? Colors.green.shade800
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.profile.fullName.isNotEmpty
                                  ? widget.profile.fullName
                                  : 'Driver ID: ${widget.profile.identifier}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${widget.profile.identifier} · $busLabel',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Chip(
                        label: Text(_isTripActive ? 'Live' : 'Offline'),
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          Icons.circle,
                          size: 10,
                          color: _isTripActive
                              ? Colors.green.shade700
                              : theme.colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _initialMapCenter,
                          initialZoom: 14.5,
                          onMapReady: () {
                            _mapReady = true;
                            _lastCenteredLatLng = _initialMapCenter;
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName:
                                'com.studentbustracker.bus_tracker',
                          ),
                          if (_routePoints.length >= 2)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: _routePoints,
                                  strokeWidth: 4.5,
                                  color: theme.colorScheme.primary
                                      .withValues(alpha: 0.8),
                                ),
                              ],
                            ),
                          MarkerLayer(
                            markers: [
                              ..._stops.map(
                                (stop) => Marker(
                                  point: LatLng(stop.latitude, stop.longitude),
                                  width: 36,
                                  height: 36,
                                  child: Tooltip(
                                    message: '${stop.order}. ${stop.name}',
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade700,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2,
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${stop.order}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (hasBusPos)
                                Marker(
                                  point: LatLng(loc.latitude, loc.longitude),
                                  width: 48,
                                  height: 48,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: _isTripActive
                                          ? Colors.green.shade700
                                          : theme.colorScheme.outline,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 3,
                                      ),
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
                          heroTag: 'driver-center',
                          tooltip: 'Center on bus',
                          onPressed: hasBusPos
                              ? () => _centerMapOn(
                                    LatLng(loc.latitude, loc.longitude),
                                  )
                              : () => _centerMapOn(_initialMapCenter),
                          child: const Icon(Icons.my_location_rounded),
                        ),
                      ),
                      if (hasBusPos)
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
                                    'Lat: ${loc.latitude.toStringAsFixed(5)}   '
                                    'Lng: ${loc.longitude.toStringAsFixed(5)}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'Speed: ${(loc.speedMps * 3.6).toStringAsFixed(1)} km/h · '
                                    '${_lastSyncedAtMs != null ? 'Synced ${_formatUpdatedAt(_lastSyncedAtMs!)}' : 'Updated ${_formatUpdatedAt(loc.updatedAtMs)}'}',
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
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isBusy
                          ? null
                          : (_isTripActive ? _stopTrip : _startTrip),
                      style: FilledButton.styleFrom(
                        backgroundColor: _isTripActive
                            ? theme.colorScheme.error
                            : theme.colorScheme.primary,
                      ),
                      icon: _isBusy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              _isTripActive
                                  ? Icons.stop_circle_outlined
                                  : Icons.play_arrow_rounded,
                            ),
                      label: Text(
                        _isTripActive
                            ? 'Stop Trip'
                            : 'Start Morning Trip',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
