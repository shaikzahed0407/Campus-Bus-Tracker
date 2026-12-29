import { useEffect, useRef } from 'react';
import L from 'leaflet';
import { fetchRoadRoute } from '../routing';
import type { BusStop, LiveLocation, RouteWaypoint } from '../types';

interface LiveFleetMapProps {
  locations: LiveLocation[];
  stopsByBus: Record<string, BusStop[]>;
  waypointsByBus: Record<string, RouteWaypoint[]>;
}

export function LiveFleetMap({
  locations,
  stopsByBus,
  waypointsByBus,
}: LiveFleetMapProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const mapRef = useRef<L.Map | null>(null);
  const markersRef = useRef<L.LayerGroup | null>(null);
  const routesRef = useRef<L.LayerGroup | null>(null);

  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;

    const map = L.map(containerRef.current).setView([17.385, 78.4867], 12);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '&copy; OpenStreetMap contributors',
    }).addTo(map);

    routesRef.current = L.layerGroup().addTo(map);
    markersRef.current = L.layerGroup().addTo(map);
    mapRef.current = map;

    return () => {
      map.remove();
      mapRef.current = null;
      markersRef.current = null;
      routesRef.current = null;
    };
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    const layer = markersRef.current;
    const routeLayer = routesRef.current;
    if (!map || !layer || !routeLayer) return;

    let cancelled = false;
    layer.clearLayers();
    routeLayer.clearLayers();

    const online = locations.filter(
      (loc) => loc.isOnline && (loc.latitude !== 0 || loc.longitude !== 0),
    );
    const bounds: L.LatLngExpression[] = [];

    // Plot all pickup stops
    for (const [busId, stops] of Object.entries(stopsByBus)) {
      for (const stop of stops) {
        const pt: L.LatLngExpression = [stop.latitude, stop.longitude];
        bounds.push(pt);
        L.circleMarker(pt, {
          radius: 7,
          color: '#ffffff',
          weight: 2,
          fillColor: '#ea580c',
          fillOpacity: 0.95,
        })
          .bindTooltip(`${busId} · ${stop.order}. ${stop.name}`)
          .addTo(layer);
      }
    }

    // Plot live bus markers
    for (const loc of online) {
      const point: L.LatLngExpression = [loc.latitude, loc.longitude];
      bounds.push(point);

      const speedKmh = (loc.speedMps * 3.6).toFixed(1);
      L.circleMarker(point, {
        radius: 10,
        color: '#ffffff',
        weight: 3,
        fillColor: '#15803d',
        fillOpacity: 1,
      })
        .bindPopup(
          `<strong>${loc.busId}</strong><br/>Speed: ${speedKmh} km/h<br/>${loc.latitude.toFixed(5)}, ${loc.longitude.toFixed(5)}`,
        )
        .addTo(layer);
    }

    if (bounds.length === 1) {
      map.setView(bounds[0], 15);
    } else if (bounds.length > 1) {
      map.fitBounds(L.latLngBounds(bounds), { padding: [36, 36] });
    }

    // Fetch real road-following routes (frozen using tripOrigin when no custom route is set)
    for (const loc of online) {
      const custom = waypointsByBus[loc.busId] ?? [];
      const stops = stopsByBus[loc.busId] ?? [];
      const hasOrigin =
        typeof loc.tripOriginLat === 'number' &&
        typeof loc.tripOriginLng === 'number' &&
        (loc.tripOriginLat !== 0 || loc.tripOriginLng !== 0);
      const waypoints =
        custom.length >= 2
          ? custom
          : stops.length > 0
            ? [
                ...(hasOrigin
                  ? [{ lat: loc.tripOriginLat!, lng: loc.tripOriginLng! }]
                  : []),
                ...stops.map((s) => ({ lat: s.latitude, lng: s.longitude })),
              ]
            : [];
      if (waypoints.length < 2) continue;
      void fetchRoadRoute(waypoints).then((points) => {
        if (cancelled || !routesRef.current || points.length < 2) return;
        L.polyline(points, {
          color: '#1565c0',
          weight: 4,
          opacity: 0.78,
        }).addTo(routesRef.current);
      });
    }

    return () => {
      cancelled = true;
    };
  }, [locations, stopsByBus, waypointsByBus]);

  return <div ref={containerRef} className="fleet-map" aria-label="Live bus fleet map" />;
}
