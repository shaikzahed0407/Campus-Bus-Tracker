import type L from 'leaflet';

const routeCache = new Map<string, L.LatLngExpression[]>();

export async function fetchRoadRoute(
  waypoints: Array<{ lat: number; lng: number }>,
): Promise<L.LatLngExpression[]> {
  const fallback: L.LatLngExpression[] = waypoints.map((p) => [p.lat, p.lng]);
  if (waypoints.length < 2) {
    return fallback;
  }

  const key = waypoints
    .map((p) => `${p.lat.toFixed(4)},${p.lng.toFixed(4)}`)
    .join(';');
  const cached = routeCache.get(key);
  if (cached) return cached;

  const coords = waypoints
    .map((p) => `${p.lng.toFixed(6)},${p.lat.toFixed(6)}`)
    .join(';');
  const url = `https://router.project-osrm.org/route/v1/driving/${coords}?overview=full&geometries=geojson`;

  try {
    const controller = new AbortController();
    const timer = window.setTimeout(() => controller.abort(), 6000);
    const res = await fetch(url, { signal: controller.signal });
    window.clearTimeout(timer);

    if (res.ok) {
      const data = await res.json();
      const coordsList: Array<[number, number]> | undefined =
        data?.routes?.[0]?.geometry?.coordinates;
      if (Array.isArray(coordsList) && coordsList.length >= 2) {
        const points: L.LatLngExpression[] = coordsList.map(([lng, lat]) => [lat, lng]);
        if (routeCache.size > 40) routeCache.clear();
        routeCache.set(key, points);
        return points;
      }
    }
  } catch {
    // Offline or rate-limited: fall back to straight line connecting waypoints.
  }

  return fallback;
}
