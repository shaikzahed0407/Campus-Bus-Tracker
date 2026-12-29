export type AppRole = 'student' | 'driver' | 'admin';

export interface UserProfile {
  uid: string;
  role: AppRole;
  identifier: string;
  fullName: string;
  assignedBusId?: string | null;
  pickupStopId?: string | null;
}

export interface IdLookup {
  identifier: string;
  email?: string;
  role: AppRole;
  fullName?: string;
  assignedBusId?: string | null;
  pickupStopId?: string | null;
  claimed?: boolean;
}

export interface RouteWaypoint {
  lat: number;
  lng: number;
}

export interface BusInfo {
  id: string;
  routeName: string;
  plateNumber: string;
  driverUid?: string | null;
  isActive: boolean;
  routeWaypoints?: RouteWaypoint[];
}

export interface BusStop {
  id: string;
  busId: string;
  name: string;
  latitude: number;
  longitude: number;
  order: number;
}

export interface LiveLocation {
  busId: string;
  latitude: number;
  longitude: number;
  speedMps: number;
  isOnline: boolean;
  updatedAtMs: number;
  tripOriginLat?: number;
  tripOriginLng?: number;
}
