import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/models/bus_info.dart';
import '../../shared/models/bus_stop.dart';
import '../../shared/services/location_service.dart';
import '../../shared/services/routing_service.dart';

class ManageRouteScreen extends StatefulWidget {
  const ManageRouteScreen({
    super.key,
    required this.busId,
    required this.locationService,
    required this.routingService,
    required this.stops,
    required this.initialWaypoints,
    this.initialCenter,
  });

  final String busId;
  final LocationService locationService;
  final RoutingService routingService;
  final List<BusStop> stops;
  final List<RouteWaypoint> initialWaypoints;
  final LatLng? initialCenter;

  @override
  State<ManageRouteScreen> createState() => _ManageRouteScreenState();
}

class _ManageRouteScreenState extends State<ManageRouteScreen> {
  final MapController _mapController = MapController();
  late List<RouteWaypoint> _waypoints;
  List<LatLng> _previewPoints = const [];
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _waypoints = List<RouteWaypoint>.of(widget.initialWaypoints);
    _updatePreview();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  LatLng get _defaultCenter {
    if (_waypoints.isNotEmpty) {
      return LatLng(_waypoints.first.latitude, _waypoints.first.longitude);
    }
    if (widget.initialCenter != null &&
        (widget.initialCenter!.latitude != 0 ||
            widget.initialCenter!.longitude != 0)) {
      return widget.initialCenter!;
    }
    if (widget.stops.isNotEmpty) {
      return LatLng(widget.stops.first.latitude, widget.stops.first.longitude);
    }
    return const LatLng(17.385, 78.4867);
  }

  Future<void> _updatePreview() async {
    final pts = _waypoints.length >= 2
        ? _waypoints.map((w) => LatLng(w.latitude, w.longitude)).toList()
        : widget.stops.map((s) => LatLng(s.latitude, s.longitude)).toList();

    if (pts.length < 2) {
      if (mounted) setState(() => _previewPoints = const []);
      return;
    }

    final road = await widget.routingService.getRoadRoute(pts);
    if (!mounted) return;
    setState(() => _previewPoints = road);
  }

  Future<void> _saveRoute() async {
    setState(() => _isSaving = true);
    try {
      await widget.locationService.saveRouteWaypoints(widget.busId, _waypoints);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _waypoints.isEmpty
                ? 'Reset to automatic route between stops.'
                : 'Saved custom route (${_waypoints.length} points).',
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save route: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Custom Route · ${widget.busId}'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
            child: Text(
              _waypoints.isEmpty
                  ? 'Tap along the road to draw your custom route (in order). Leave empty to use automatic routing between stops.'
                  : 'Custom route has ${_waypoints.length} guide point(s). OSRM snaps the line to real roads.',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _defaultCenter,
                initialZoom: 14.5,
                onTap: (_, latLng) {
                  setState(() {
                    _waypoints.add(
                      RouteWaypoint(
                        latitude: latLng.latitude,
                        longitude: latLng.longitude,
                      ),
                    );
                  });
                  _updatePreview();
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.studentbustracker.bus_tracker',
                ),
                if (_previewPoints.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _previewPoints,
                        strokeWidth: 4.5,
                        color: theme.colorScheme.primary.withValues(alpha: 0.85),
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    // Existing pickup stops (orange)
                    ...widget.stops.map(
                      (stop) => Marker(
                        point: LatLng(stop.latitude, stop.longitude),
                        width: 34,
                        height: 34,
                        child: Tooltip(
                          message: '${stop.order}. ${stop.name}',
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.orange.shade700,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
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
                    // Driver custom route guide points (blue)
                    ..._waypoints.asMap().entries.map(
                      (entry) => Marker(
                        point: LatLng(
                          entry.value.latitude,
                          entry.value.longitude,
                        ),
                        width: 28,
                        height: 28,
                        child: Container(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Center(
                            child: Text(
                              '${entry.key + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _waypoints.isEmpty || _isSaving
                        ? null
                        : () {
                            setState(() => _waypoints.removeLast());
                            _updatePreview();
                          },
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: const Text('Undo'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _waypoints.isEmpty || _isSaving
                        ? null
                        : () {
                            setState(() => _waypoints.clear());
                            _updatePreview();
                          },
                    icon: const Icon(Icons.clear_all_rounded, size: 18),
                    label: const Text('Auto'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isSaving ? null : _saveRoute,
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: Text(_isSaving ? 'Saving...' : 'Save Route'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
