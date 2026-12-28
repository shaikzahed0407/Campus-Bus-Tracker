import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_profile.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class AuthService {
  Stream<UserProfile?> get authStateChanges;

  Future<UserProfile> signIn({
    required String identifier,
    required String password,
    required AppRole role,
  });

  Future<UserProfile> registerPreRegisteredAccount({
    required String identifier,
    required String email,
    required String password,
    required AppRole role,
  });

  Future<void> signOut();
}

/// Converts a user-friendly ID (University Number or Driver ID)
/// into an internal email address for Firebase Email/Password auth.
String identifierToEmail(String identifier, AppRole role) {
  final cleaned = identifier.trim().toLowerCase().replaceAll(
    RegExp(r'\s+'),
    '',
  );
  if (cleaned.contains('@')) {
    return cleaned;
  }
  final domain = switch (role) {
    AppRole.student => 'students.busapp.local',
    AppRole.driver => 'drivers.busapp.local',
    AppRole.admin => 'admins.busapp.local',
  };
  return '$cleaned@$domain';
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  Stream<UserProfile?> get authStateChanges {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user == null) {
        return null;
      }
      return _fetchProfile(user.uid);
    });
  }

  @override
  Future<UserProfile> signIn({
    required String identifier,
    required String password,
    required AppRole role,
  }) async {
    final email = await _resolveEmail(identifier, role);

    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;
      if (user == null) {
        throw const AuthException('Unable to sign in. Please try again.');
      }

      final profile = await _fetchProfile(user.uid);
      if (profile == null) {
        await _auth.signOut();
        throw const AuthException(
          'Account profile not found. Ask your admin to finish setting up your account.',
        );
      }

      if (profile.role != role) {
        await _auth.signOut();
        throw AuthException(
          'This account is registered as a ${profile.role.name}, not a ${role.name}.',
        );
      }

      return profile;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_friendlyErrorMessage(e.code));
    }
  }

  @override
  Future<UserProfile> registerPreRegisteredAccount({
    required String identifier,
    required String email,
    required String password,
    required AppRole role,
  }) async {
    final lookupKey =
        identifier.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    final normalizedEmail =
        email.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');

    if (lookupKey.isEmpty) {
      throw const AuthException('Enter your ID before creating an account.');
    }
    if (!normalizedEmail.contains('@')) {
      throw const AuthException('Enter a valid email address.');
    }
    if (password.length < 6) {
      throw const AuthException('Password must be at least 6 characters.');
    }

    final lookupDoc =
        await _firestore.collection('id_lookups').doc(lookupKey).get();
    final lookupData = lookupDoc.data();
    if (!lookupDoc.exists || lookupData == null) {
      throw AuthException(
        'ID "$lookupKey" is not registered yet. Ask your admin to add you first.',
      );
    }

    final registeredEmail =
        (lookupData['email'] as String? ?? '').trim().toLowerCase();
    final isClaimed = lookupData['claimed'] == true || registeredEmail.isNotEmpty;
    final registeredRole =
        AppRole.fromString(lookupData['role'] as String? ?? '');

    if (isClaimed) {
      throw AuthException(
        'ID "$lookupKey" has already been activated. Switch to Sign In instead.',
      );
    }
    if (registeredRole != role) {
      throw AuthException(
        'This ID is registered as a ${registeredRole.name}, not a ${role.name}.',
      );
    }

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Could not create account. Please try again.');
      }

      final profile = UserProfile(
        uid: user.uid,
        role: registeredRole,
        identifier: lookupKey,
        fullName: (lookupData['fullName'] as String? ?? lookupKey).trim(),
        assignedBusId: lookupData['assignedBusId'] as String?,
        pickupStopId: lookupData['pickupStopId'] as String?,
      );

      final batch = _firestore.batch();
      batch.set(_firestore.collection('users').doc(user.uid), profile.toMap());
      batch.update(_firestore.collection('id_lookups').doc(lookupKey), {
        'email': normalizedEmail,
        'claimed': true,
        'uid': user.uid,
      });
      await batch.commit();

      return profile;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        throw const AuthException(
          'An account with this email already exists. Switch to Sign In instead.',
        );
      }
      throw AuthException(_friendlyErrorMessage(e.code));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  Future<String> _resolveEmail(String identifier, AppRole role) async {
    final trimmed = identifier.trim();
    if (trimmed.contains('@')) {
      return trimmed.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    }

    final lookupKey = trimmed.toUpperCase().replaceAll(RegExp(r'\s+'), '');
    try {
      final doc =
          await _firestore.collection('id_lookups').doc(lookupKey).get();
      final mappedEmail = doc.data()?['email'];
      if (doc.exists && mappedEmail is String && mappedEmail.trim().isNotEmpty) {
        return mappedEmail.trim().toLowerCase();
      }
    } on FirebaseException {
      // Fall back to deterministic domain mapping if lookup is unavailable.
    }

    return identifierToEmail(identifier, role);
  }

  Future<UserProfile?> _fetchProfile(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (!doc.exists || doc.data() == null) {
      return null;
    }
    return UserProfile.fromMap(doc.data()!, uid: doc.id);
  }

  String _friendlyErrorMessage(String code) {
    return switch (code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Incorrect ID or password.',
      'user-disabled' => 'This account has been disabled.',
      'too-many-requests' =>
        'Too many attempts. Please wait a moment and try again.',
      'network-request-failed' =>
        'No internet connection. Check your network and try again.',
      _ => 'Sign-in failed ($code). Please try again.',
    };
  }
}
