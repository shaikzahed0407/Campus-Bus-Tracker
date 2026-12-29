import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  onSnapshot,
  orderBy,
  query,
  setDoc,
  writeBatch,
  type Unsubscribe,
} from 'firebase/firestore';
import {
  createUserWithEmailAndPassword,
  signInWithEmailAndPassword,
  signOut,
} from 'firebase/auth';
import { auth, db } from './firebase';
import type { BusInfo, BusStop, IdLookup, LiveLocation, UserProfile } from './types';

function normalizeLookupId(identifier: string): string {
  return identifier.trim().toUpperCase().replace(/\s+/g, '');
}

export async function signInAdmin(identifierOrEmail: string, password: string): Promise<UserProfile> {
  const trimmed = identifierOrEmail.trim();
  let email = trimmed.toLowerCase().replace(/\s+/g, '');

  if (!email.includes('@')) {
    const lookupKey = normalizeLookupId(trimmed);
    const lookupSnap = await getDoc(doc(db, 'id_lookups', lookupKey));
    const mapped = lookupSnap.data()?.email;
    if (lookupSnap.exists() && typeof mapped === 'string' && mapped.trim().length > 0) {
      email = mapped.trim().toLowerCase();
    } else {
      email = `${email}@admins.busapp.local`;
    }
  }

  const credential = await signInWithEmailAndPassword(auth, email, password);
  const profile = await fetchUserProfile(credential.user.uid);

  if (!profile) {
    await signOut(auth);
    throw new Error('Account profile not found in Firestore.');
  }

  if (profile.role !== 'admin') {
    await signOut(auth);
    throw new Error(
      `Access denied: this dashboard is for admins only (your role is "${profile.role}").`,
    );
  }

  return profile;
}

export async function fetchUserProfile(uid: string): Promise<UserProfile | null> {
  const snap = await getDoc(doc(db, 'users', uid));
  if (!snap.exists()) return null;
  const data = snap.data();
  return {
    uid: snap.id,
    role: data.role === 'driver' || data.role === 'admin' ? data.role : 'student',
    identifier: String(data.identifier ?? ''),
    fullName: String(data.fullName ?? ''),
    assignedBusId: data.assignedBusId ?? null,
    pickupStopId: data.pickupStopId ?? null,
  };
}

export async function registerPreRegisteredAdmin(
  identifier: string,
  emailInput: string,
  password: string,
): Promise<UserProfile> {
  const lookupKey = normalizeLookupId(identifier);
  const email = emailInput.trim().toLowerCase().replace(/\s+/g, '');

  if (!lookupKey) throw new Error('Enter your Admin ID.');
  if (!email.includes('@')) throw new Error('Enter a valid email address.');
  if (password.length < 6) throw new Error('Password must be at least 6 characters.');

  const lookupSnap = await getDoc(doc(db, 'id_lookups', lookupKey));
  if (!lookupSnap.exists()) {
    throw new Error(`Admin ID "${lookupKey}" is not registered yet.`);
  }
  const data = lookupSnap.data();
  const registeredEmail = String(data.email ?? '').trim().toLowerCase();
  const isClaimed = data.claimed === true || registeredEmail.length > 0;
  const registeredRole = String(data.role ?? '');

  if (isClaimed) {
    throw new Error(`Admin ID "${lookupKey}" has already been activated. Switch to Sign In instead.`);
  }
  if (registeredRole !== 'admin') {
    throw new Error(`This ID is registered as "${registeredRole}", not "admin".`);
  }

  let credential;
  try {
    credential = await createUserWithEmailAndPassword(auth, email, password);
  } catch (err: unknown) {
    const code = (err as { code?: string })?.code;
    if (code === 'auth/email-already-in-use') {
      throw new Error('An account with this email already exists. Switch to Sign In instead.');
    }
    throw err;
  }

  const profile: UserProfile = {
    uid: credential.user.uid,
    role: 'admin',
    identifier: lookupKey,
    fullName: String(data.fullName ?? lookupKey).trim(),
    assignedBusId: data.assignedBusId ?? null,
    pickupStopId: data.pickupStopId ?? null,
  };

  const batch = writeBatch(db);
  batch.set(doc(db, 'users', profile.uid), profile);
  batch.update(doc(db, 'id_lookups', lookupKey), {
    email,
    claimed: true,
    uid: profile.uid,
  });
  await batch.commit();
  return profile;
}

export function watchIdLookups(
  onData: (lookups: IdLookup[]) => void,
  onError: (err: Error) => void,
): Unsubscribe {
  return onSnapshot(
    collection(db, 'id_lookups'),
    (snapshot) => {
      const list: IdLookup[] = snapshot.docs.map((d) => {
        const data = d.data();
        return {
          identifier: d.id,
          email: String(data.email ?? ''),
          role: data.role === 'driver' || data.role === 'admin' ? data.role : 'student',
          fullName: data.fullName ? String(data.fullName) : undefined,
          assignedBusId: data.assignedBusId ?? null,
          pickupStopId: data.pickupStopId ?? null,
          claimed: Boolean(data.claimed),
        };
      });
      list.sort((a, b) => a.identifier.localeCompare(b.identifier));
      onData(list);
    },
    (err) => onError(err),
  );
}

export async function assertNoDuplicateUserOrLookup({
  identifier,
  email,
  excludeUid,
  excludeLookupId,
}: {
  identifier: string;
  email?: string;
  excludeUid?: string;
  excludeLookupId?: string;
}): Promise<void> {
  const lookupKey = normalizeLookupId(identifier);
  const normalizedEmail = email?.trim().toLowerCase();
  const prevLookupKey = excludeLookupId ? normalizeLookupId(excludeLookupId) : undefined;

  const [lookupsSnap, usersSnap] = await Promise.all([
    getDocs(collection(db, 'id_lookups')),
    getDocs(collection(db, 'users')),
  ]);

  for (const d of lookupsSnap.docs) {
    const data = d.data();
    if (d.id === lookupKey && d.id !== prevLookupKey) {
      throw new Error(`ID "${lookupKey}" is already registered.`);
    }
    if (
      normalizedEmail &&
      String(data.email ?? '').trim().toLowerCase() === normalizedEmail &&
      d.id !== prevLookupKey &&
      d.id !== lookupKey
    ) {
      throw new Error(`Email "${normalizedEmail}" is already registered to ID "${d.id}".`);
    }
  }

  for (const d of usersSnap.docs) {
    if (d.id === excludeUid) continue;
    const existingId = normalizeLookupId(String(d.data().identifier ?? ''));
    if (existingId && existingId === lookupKey) {
      throw new Error(`ID "${lookupKey}" is already assigned to another active user.`);
    }
  }
}

export async function preRegisterUser(invite: IdLookup): Promise<void> {
  const lookupKey = normalizeLookupId(invite.identifier);
  if (!lookupKey) throw new Error('ID is required.');

  await assertNoDuplicateUserOrLookup({
    identifier: lookupKey,
  });

  await setDoc(doc(db, 'id_lookups', lookupKey), {
    identifier: lookupKey,
    email: '',
    claimed: false,
    role: invite.role,
    fullName: (invite.fullName ?? lookupKey).trim(),
    assignedBusId: invite.assignedBusId?.trim() || null,
    pickupStopId:
      invite.role === 'student' ? invite.pickupStopId?.trim() || null : null,
  });
}

export async function deleteIdLookup(identifier: string): Promise<void> {
  await deleteDoc(doc(db, 'id_lookups', normalizeLookupId(identifier)));
}

export function signOutAdmin(): Promise<void> {
  return signOut(auth);
}

export function watchUsers(onData: (users: UserProfile[]) => void, onError: (err: Error) => void): Unsubscribe {
  return onSnapshot(
    collection(db, 'users'),
    (snapshot) => {
      const list: UserProfile[] = snapshot.docs.map((d) => {
        const data = d.data();
        return {
          uid: d.id,
          role: data.role === 'driver' || data.role === 'admin' ? data.role : 'student',
          identifier: String(data.identifier ?? ''),
          fullName: String(data.fullName ?? ''),
          assignedBusId: data.assignedBusId ?? null,
          pickupStopId: data.pickupStopId ?? null,
        };
      });
      list.sort((a, b) => a.identifier.localeCompare(b.identifier));
      onData(list);
    },
    (err) => onError(err),
  );
}

export function watchBuses(onData: (buses: BusInfo[]) => void, onError: (err: Error) => void): Unsubscribe {
  return onSnapshot(
    collection(db, 'buses'),
    (snapshot) => {
      const list: BusInfo[] = snapshot.docs.map((d) => {
        const data = d.data();
        const rawWaypoints = Array.isArray(data.routeWaypoints)
          ? data.routeWaypoints
              .filter(
                (w): w is { lat: unknown; lng: unknown } =>
                  Boolean(w) && typeof w === 'object',
              )
              .map((w) => ({ lat: Number(w.lat), lng: Number(w.lng) }))
          : [];
        return {
          id: d.id,
          routeName: String(data.routeName ?? ''),
          plateNumber: String(data.plateNumber ?? ''),
          driverUid: data.driverUid ?? null,
          isActive: Boolean(data.isActive),
          routeWaypoints: rawWaypoints,
        };
      });
      list.sort((a, b) => a.id.localeCompare(b.id));
      onData(list);
    },
    (err) => onError(err),
  );
}

export function watchStops(
  busId: string,
  onData: (stops: BusStop[]) => void,
  onError: (err: Error) => void,
): Unsubscribe {
  const q = query(collection(db, 'buses', busId, 'stops'), orderBy('order'));
  return onSnapshot(
    q,
    (snapshot) => {
      const list: BusStop[] = snapshot.docs.map((d) => {
        const data = d.data();
        return {
          id: d.id,
          busId,
          name: String(data.name ?? ''),
          latitude: Number(data.latitude ?? 0),
          longitude: Number(data.longitude ?? 0),
          order: Number(data.order ?? 0),
        };
      });
      onData(list);
    },
    (err) => onError(err),
  );
}

export function watchLiveLocations(
  onData: (locations: Record<string, LiveLocation>) => void,
  onError: (err: Error) => void,
): Unsubscribe {
  return onSnapshot(
    collection(db, 'live_locations'),
    (snapshot) => {
      const map: Record<string, LiveLocation> = {};
      for (const d of snapshot.docs) {
        const data = d.data();
        map[d.id] = {
          busId: d.id,
          latitude: Number(data.latitude ?? 0),
          longitude: Number(data.longitude ?? 0),
          speedMps: Number(data.speedMps ?? 0),
          isOnline: Boolean(data.isOnline),
          updatedAtMs: Number(data.updatedAtMs ?? 0),
          tripOriginLat:
            typeof data.tripOriginLat === 'number' ? data.tripOriginLat : undefined,
          tripOriginLng:
            typeof data.tripOriginLng === 'number' ? data.tripOriginLng : undefined,
        };
      }
      onData(map);
    },
    (err) => onError(err),
  );
}

export async function upsertUser(
  profile: UserProfile,
  loginEmail?: string,
  previousIdentifier?: string,
): Promise<void> {
  const lookupKey = normalizeLookupId(profile.identifier);
  const email = loginEmail?.trim().toLowerCase();

  await assertNoDuplicateUserOrLookup({
    identifier: lookupKey,
    email,
    excludeUid: profile.uid,
    excludeLookupId: previousIdentifier ?? lookupKey,
  });

  const batch = writeBatch(db);
  batch.set(
    doc(db, 'users', profile.uid),
    {
      uid: profile.uid,
      role: profile.role,
      identifier: lookupKey,
      fullName: profile.fullName.trim(),
      assignedBusId: profile.assignedBusId?.trim() || null,
      pickupStopId: profile.pickupStopId?.trim() || null,
    },
    { merge: true },
  );

  if (email && lookupKey) {
    batch.set(
      doc(db, 'id_lookups', lookupKey),
      {
        identifier: lookupKey,
        email,
        role: profile.role,
        fullName: profile.fullName.trim(),
        assignedBusId: profile.assignedBusId?.trim() || null,
        pickupStopId: profile.pickupStopId?.trim() || null,
      },
      { merge: true },
    );
  }

  await batch.commit();
}

export async function deleteUser(profile: UserProfile): Promise<void> {
  const batch = writeBatch(db);
  batch.delete(doc(db, 'users', profile.uid));
  const lookupKey = normalizeLookupId(profile.identifier);
  if (lookupKey) {
    batch.delete(doc(db, 'id_lookups', lookupKey));
  }
  await batch.commit();
}

export function upsertBus(bus: BusInfo): Promise<void> {
  return setDoc(
    doc(db, 'buses', bus.id.trim()),
    {
      id: bus.id.trim(),
      routeName: bus.routeName.trim(),
      plateNumber: bus.plateNumber.trim(),
      driverUid: bus.driverUid?.trim() || null,
      isActive: bus.isActive,
    },
    { merge: true },
  );
}

export function deleteBus(busId: string): Promise<void> {
  return deleteDoc(doc(db, 'buses', busId));
}

export function upsertStop(stop: BusStop): Promise<void> {
  return setDoc(
    doc(db, 'buses', stop.busId, 'stops', stop.id.trim()),
    {
      id: stop.id.trim(),
      busId: stop.busId,
      name: stop.name.trim(),
      latitude: stop.latitude,
      longitude: stop.longitude,
      order: stop.order,
    },
    { merge: true },
  );
}

export function deleteStop(busId: string, stopId: string): Promise<void> {
  return deleteDoc(doc(db, 'buses', busId, 'stops', stopId));
}
