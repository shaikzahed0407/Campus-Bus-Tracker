import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/models/bus_stop.dart';
import '../../shared/services/location_service.dart';

class ManageStopsScreen extends StatefulWidget {
  const ManageStopsScreen({
    super.key,
    required this.busId,
    required this.locationService,
    this.initialCenter,
  });

  final String busId;
  final LocationService locationService;
  final LatLng? initialCenter;

  @override
  State<ManageStopsScreen> createState() => _ManageStopsScreenState();
}

class _ManageStopsScreenState extends State<ManageStopsScreen> {
  final MapController _mapController = MapController();
  StreamSubscription<List<BusStop>>? _stopsSub;
  List<BusStop> _stops = const [];
  LatLng? _selectedPoint;

  @override
  void initState() {
    super.initState();
    _stopsSub = widget.locationService.watchBusStops(widget.busId).listen(
      (stops) {
        if (!mounted) return;
        setState(() {
          _stops = stops;
        });
      },
    );
  }

  @override
  void dispose() {
    _stopsSub?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  LatLng get _defaultCenter {
    if (widget.initialCenter != null &&
        (widget.initialCenter!.latitude != 0 ||
            widget.initialCenter!.longitude != 0)) {
      return widget.initialCenter!;
    }
    if (_stops.isNotEmpty) {
      return LatLng(_stops.first.latitude, _stops.first.longitude);
    }
    return const LatLng(17.385, 78.4867);
  }

  String _nextStopId() {
    final existingIds = _stops.map((s) => s.id).toSet();
    var num = _stops.length + 1;
    while (existingIds.contains('stop-$num')) {
      num += 1;
    }
    return 'stop-$num';
  }

  int _nextOrder() {
    if (_stops.isEmpty) return 1;
    return _stops.map((s) => s.order).reduce((a, b) => a > b ? a : b) + 1;
  }

  Future<void> _openStopDialog({BusStop? existing, LatLng? point}) async {
    final targetPoint = point ??
        (existing != null
            ? LatLng(existing.latitude, existing.longitude)
            : _selectedPoint);
    if (targetPoint == null) return;

    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: existing?.name ?? '');
    final orderController = TextEditingController(
      text: '${existing?.order ?? _nextOrder()}',
    );
    final stopId = existing?.id ?? _nextStopId();

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add Pickup Spot' : 'Edit Pickup Spot'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ID: $stopId\n'
                'Location: ${targetPoint.latitude.toStringAsFixed(5)}, '
                '${targetPoint.longitude.toStringAsFixed(5)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Stop Name',
                  hintText: 'e.g. Main Gate',
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter a stop name' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: orderController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Route Order',
                ),
                validator: (v) =>
                    int.tryParse(v?.trim() ?? '') == null
                        ? 'Enter a valid number'
                        : null,
              ),
            ],
          ),
        ),
        actions: [
          if (existing != null)
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop(false);
                await _confirmDelete(existing);
              },
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: const Text('Delete'),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(context).pop(true);
              }
            },
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final stop = BusStop(
        id: stopId,
        busId: widget.busId,
        name: nameController.text.trim(),
        latitude: targetPoint.latitude,
        longitude: targetPoint.longitude,
        order: int.parse(orderController.text.trim()),
      );
      try {
        await widget.locationService.upsertStop(stop);
        if (!mounted) return;
        setState(() => _selectedPoint = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved pickup spot "${stop.name}".')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save stop: $e')),
        );
      }
    }

    nameController.dispose();
    orderController.dispose();
  }

  Future<void> _confirmDelete(BusStop stop) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${stop.name}"?'),
        content: const Text(
          'This removes the pickup spot from this bus route immediately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size(0, 40),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await widget.locationService.deleteStop(widget.busId, stop.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted "${stop.name}".')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete stop: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final routePoints = _stops
        .map((s) => LatLng(s.latitude, s.longitude))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Pickup Spots · ${widget.busId}'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
            child: const Text(
              'Tap anywhere on the map to add a pickup spot. Tap an existing stop to edit or delete.',
              style: TextStyle(fontSize: 13),
            ),
          ),
          Expanded(
            flex: 3,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _defaultCenter,
                initialZoom: 14.5,
                onTap: (_, latLng) {
                  setState(() => _selectedPoint = latLng);
                  _openStopDialog(point: latLng);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.studentbustracker.bus_tracker',
                ),
                if (routePoints.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: routePoints,
                        strokeWidth: 4,
                        color: theme.colorScheme.primary.withValues(alpha: 0.7),
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    ..._stops.map(
                      (stop) => Marker(
                        point: LatLng(stop.latitude, stop.longitude),
                        width: 40,
                        height: 40,
                        child: GestureDetector(
                          onTap: () => _openStopDialog(existing: stop),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.orange.shade700,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 4,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                '${stop.order}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_selectedPoint != null)
                      Marker(
                        point: _selectedPoint!,
                        width: 36,
                        height: 36,
                        child: Icon(
                          Icons.add_location_alt_rounded,
                          color: theme.colorScheme.primary,
                          size: 36,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: _stops.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No pickup spots yet. Tap anywhere on the map above to drop your first stop.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: _stops.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final stop = _stops[index];
                      return Card(
                        child: ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: Colors.orange.shade100,
                            child: Text(
                              '${stop.order}',
                              style: TextStyle(
                                color: Colors.orange.shade900,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            stop.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${stop.id} · ${stop.latitude.toStringAsFixed(4)}, '
                            '${stop.longitude.toStringAsFixed(4)}',
                          ),
                          onTap: () {
                            _mapController.move(
                              LatLng(stop.latitude, stop.longitude),
                              16,
                            );
                          },
                          trailing: Wrap(
                            spacing: 2,
                            children: [
                              IconButton(
                                tooltip: 'Edit stop',
                                onPressed: () => _openStopDialog(existing: stop),
                                icon: const Icon(Icons.edit_outlined, size: 20),
                              ),
                              IconButton(
                                tooltip: 'Delete stop',
                                onPressed: () => _confirmDelete(stop),
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
