import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Fetches road-following driving polylines using the free public OSRM API.
/// Falls back cleanly to a straight-line path if offline or if the API fails.
class RoutingService {
  RoutingService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final Map<String, List<LatLng>> _cache = {};

  Future<List<LatLng>> getRoadRoute(List<LatLng> waypoints) async {
    if (waypoints.length < 2) {
      return waypoints;
    }

    final key = waypoints
        .map((p) => '${p.latitude.toStringAsFixed(4)},${p.longitude.toStringAsFixed(4)}')
        .join(';');
    final cached = _cache[key];
    if (cached != null) {
      return cached;
    }

    final coords = waypoints
        .map((p) => '${p.longitude.toStringAsFixed(6)},${p.latitude.toStringAsFixed(6)}')
        .join(';');
    final uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/$coords?overview=full&geometries=geojson',
    );

    try {
      final response = await _client.get(uri).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final routes = decoded['routes'] as List<dynamic>?;
        if (routes != null && routes.isNotEmpty) {
          final first = routes.first as Map<String, dynamic>;
          final geometry = first['geometry'] as Map<String, dynamic>?;
          final coordsList = geometry?['coordinates'] as List<dynamic>?;
          if (coordsList != null && coordsList.length >= 2) {
            final points = coordsList.map((entry) {
              final pair = entry as List<dynamic>;
              return LatLng(
                (pair[1] as num).toDouble(),
                (pair[0] as num).toDouble(),
              );
            }).toList();
            if (_cache.length > 40) {
              _cache.clear();
            }
            _cache[key] = points;
            return points;
          }
        }
      }
    } catch (_) {
      // Offline or rate-limited: fall back to straight line connecting waypoints.
    }

    return waypoints;
  }

  void dispose() {
    _client.close();
  }
}
