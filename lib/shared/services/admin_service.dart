import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/bus_info.dart';
import '../models/bus_stop.dart';
import '../models/live_location.dart';
import '../models/user_profile.dart';

abstract class AdminService {
  Stream<List<UserProfile>> watchUsers();

  Stream<List<BusInfo>> watchBuses();

  Stream<List<BusStop>> watchStops(String busId);

  Stream<Map<String, LiveLocation>> watchLiveLocations();

  Future<void> upsertUser(UserProfile profile, {String? loginEmail});

  Future<void> deleteUser(UserProfile profile);

  Future<void> upsertBus(BusInfo bus);

  Future<void> deleteBus(String busId);

  Future<void> upsertStop(BusStop stop);

  Future<void> deleteStop(String busId, String stopId);
}

class FirebaseAdminService implements AdminService {
  FirebaseAdminService({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<List<UserProfile>> watchUsers() {
    return _firestore.collection('users').snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => UserProfile.fromMap(doc.data(), uid: doc.id))
          .toList();
      list.sort((a, b) => a.identifier.compareTo(b.identifier));
      return list;
    });
  }

  @override
  Stream<List<BusInfo>> watchBuses() {
    return _firestore.collection('buses').snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => BusInfo.fromMap(doc.data(), id: doc.id))
          .toList();
      list.sort((a, b) => a.id.compareTo(b.id));
      return list;
    });
  }

  @override
  Stream<List<BusStop>> watchStops(String busId) {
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
  Stream<Map<String, LiveLocation>> watchLiveLocations() {
    return _firestore.collection('live_locations').snapshots().map((snapshot) {
      final map = <String, LiveLocation>{};
      for (final doc in snapshot.docs) {
        map[doc.id] = LiveLocation.fromMap(doc.data(), busId: doc.id);
      }
      return map;
    });
  }

  @override
  Future<void> upsertUser(UserProfile profile, {String? loginEmail}) async {
    final batch = _firestore.batch();
    batch.set(
      _firestore.collection('users').doc(profile.uid),
      profile.toMap(),
      SetOptions(merge: true),
    );

    final email = loginEmail?.trim().toLowerCase();
    final lookupId =
        profile.identifier.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    if (email != null && email.isNotEmpty && lookupId.isNotEmpty) {
      batch.set(
        _firestore.collection('id_lookups').doc(lookupId),
        {
          'email': email,
          'role': profile.role.name,
        },
        SetOptions(merge: true),
      );
    }

    await batch.commit();
  }

  @override
  Future<void> deleteUser(UserProfile profile) async {
    final batch = _firestore.batch();
    batch.delete(_firestore.collection('users').doc(profile.uid));

    final lookupId =
        profile.identifier.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    if (lookupId.isNotEmpty) {
      batch.delete(_firestore.collection('id_lookups').doc(lookupId));
    }

    await batch.commit();
  }

  @override
  Future<void> upsertBus(BusInfo bus) {
    return _firestore
        .collection('buses')
        .doc(bus.id)
        .set(bus.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> deleteBus(String busId) {
    return _firestore.collection('buses').doc(busId).delete();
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
