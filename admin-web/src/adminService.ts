import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  onSnapshot,
  orderBy,
  query,
  setDoc,
  writeBatch,
  type Unsubscribe,
} from 'firebase/firestore';
import { signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { auth, db } from './firebase';
import type { BusInfo, BusStop, LiveLocation, UserProfile } from './types';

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
        return {
          id: d.id,
          routeName: String(data.routeName ?? ''),
          plateNumber: String(data.plateNumber ?? ''),
          driverUid: data.driverUid ?? null,
          isActive: Boolean(data.isActive),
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
        };
      }
      onData(map);
    },
    (err) => onError(err),
  );
}

export async function upsertUser(profile: UserProfile, loginEmail?: string): Promise<void> {
  const batch = writeBatch(db);
  batch.set(
    doc(db, 'users', profile.uid),
    {
      uid: profile.uid,
      role: profile.role,
      identifier: profile.identifier.trim().toUpperCase(),
      fullName: profile.fullName.trim(),
      assignedBusId: profile.assignedBusId?.trim() || null,
      pickupStopId: profile.pickupStopId?.trim() || null,
    },
    { merge: true },
  );

  const email = loginEmail?.trim().toLowerCase();
  const lookupKey = normalizeLookupId(profile.identifier);
  if (email && lookupKey) {
    batch.set(
      doc(db, 'id_lookups', lookupKey),
      {
        email,
        role: profile.role,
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
