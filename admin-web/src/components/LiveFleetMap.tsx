import { useEffect, useRef } from 'react';
import L from 'leaflet';
import type { LiveLocation } from '../types';

interface LiveFleetMapProps {
  locations: LiveLocation[];
}

export function LiveFleetMap({ locations }: LiveFleetMapProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const mapRef = useRef<L.Map | null>(null);
  const markersRef = useRef<L.LayerGroup | null>(null);

  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;

    const map = L.map(containerRef.current).setView([17.385, 78.4867], 12);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '&copy; OpenStreetMap contributors',
    }).addTo(map);

    markersRef.current = L.layerGroup().addTo(map);
    mapRef.current = map;

    return () => {
      map.remove();
      mapRef.current = null;
      markersRef.current = null;
    };
  }, []);

  useEffect(() => {
    const map = mapRef.current;
    const layer = markersRef.current;
    if (!map || !layer) return;

    layer.clearLayers();
    const online = locations.filter(
      (loc) => loc.isOnline && (loc.latitude !== 0 || loc.longitude !== 0),
    );

    const bounds: L.LatLngExpression[] = [];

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
  }, [locations]);

  return <div ref={containerRef} className="fleet-map" aria-label="Live bus fleet map" />;
}
