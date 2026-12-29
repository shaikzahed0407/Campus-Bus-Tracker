import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/bus_info.dart';
import '../models/bus_stop.dart';
import '../models/live_location.dart';

class LocationFailure implements Exception {
  const LocationFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class LocationService {
  Future<void> ensurePermission();

  Stream<LiveLocation> positionStream(String busId);

  Future<void> publishLocation(LiveLocation location);

  Future<void> setBusOnline(String busId, {required bool isOnline});

  Stream<LiveLocation?> watchBusLocation(String busId);

  Stream<List<BusStop>> watchBusStops(String busId);

  Future<BusInfo?> getBusInfo(String busId);

  Stream<List<RouteWaypoint>> watchRouteWaypoints(String busId);

  Future<void> saveRouteWaypoints(String busId, List<RouteWaypoint> waypoints);

  Future<void> upsertStop(BusStop stop);

  Future<void> deleteStop(String busId, String stopId);
}

class FirebaseLocationService implements LocationService {
  FirebaseLocationService({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<void> ensurePermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationFailure(
        'Location services are turned off. Please enable GPS and try again.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationFailure(
        'Location permission was denied. Allow location access to share the bus location.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        'Location permission is permanently denied. Enable it in browser or device settings.',
      );
    }
  }

  @override
  Stream<LiveLocation> positionStream(String busId) {
    final settings = _buildLocationSettings();

    return Geolocator.getPositionStream(locationSettings: settings).map(
      (position) => LiveLocation(
        busId: busId,
        latitude: position.latitude,
        longitude: position.longitude,
        speedMps: position.speed < 0 ? 0 : position.speed,
        isOnline: true,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  LocationSettings _buildLocationSettings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        intervalDuration: const Duration(seconds: 4),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Morning Pickup Active',
          notificationText: 'Sharing live bus location with students.',
          enableWakeLock: true,
        ),
      );
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        activityType: ActivityType.automotiveNavigation,
        distanceFilter: 5,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }

    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
    );
  }

  @override
  Future<void> publishLocation(LiveLocation location) {
    return _firestore
        .collection('live_locations')
        .doc(location.busId)
        .set(location.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> setBusOnline(String busId, {required bool isOnline}) async {
    final batch = _firestore.batch();

    batch.set(
      _firestore.collection('buses').doc(busId),
      {'isActive': isOnline},
      SetOptions(merge: true),
    );

    batch.set(
      _firestore.collection('live_locations').doc(busId),
      {
        'busId': busId,
        'isOnline': isOnline,
        'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
        if (!isOnline) 'tripOriginLat': FieldValue.delete(),
        if (!isOnline) 'tripOriginLng': FieldValue.delete(),
      },
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  @override
  Stream<LiveLocation?> watchBusLocation(String busId) {
    return _firestore
        .collection('live_locations')
        .doc(busId)
        .snapshots()
        .map((snapshot) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        return null;
      }
      return LiveLocation.fromMap(data, busId: snapshot.id);
    });
  }

  @override
  Stream<List<BusStop>> watchBusStops(String busId) {
    return _firestore
        .collection('buses')
        .doc(busId)
        .collection('stops')
        .orderBy('order')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => BusStop.fromMap(doc.data(), id: doc.id, busId: busId))
          .toList();
    });
  }

  @override
  Future<BusInfo?> getBusInfo(String busId) async {
    final doc = await _firestore.collection('buses').doc(busId).get();
    final data = doc.data();
    if (!doc.exists || data == null) {
      return null;
    }
    return BusInfo.fromMap(data, id: doc.id);
  }

  @override
  Stream<List<RouteWaypoint>> watchRouteWaypoints(String busId) {
    return _firestore
        .collection('buses')
        .doc(busId)
        .snapshots()
        .map((snapshot) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        return const <RouteWaypoint>[];
      }
      return BusInfo.fromMap(data, id: snapshot.id).routeWaypoints;
    });
  }

  @override
  Future<void> saveRouteWaypoints(
    String busId,
    List<RouteWaypoint> waypoints,
  ) {
    return _firestore.collection('buses').doc(busId).set(
      {'routeWaypoints': waypoints.map((w) => w.toMap()).toList()},
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> upsertStop(BusStop stop) {
    return _firestore
        .collection('buses')
        .doc(stop.busId)
        .collection('stops')
        .doc(stop.id)
        .set(stop.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> deleteStop(String busId, String stopId) {
    return _firestore
        .collection('buses')
        .doc(busId)
        .collection('stops')
        .doc(stopId)
        .delete();
  }
}
