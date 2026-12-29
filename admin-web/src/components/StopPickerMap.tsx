import { useEffect, useRef } from 'react';
import L from 'leaflet';
import type { BusStop } from '../types';

interface StopPickerMapProps {
  stops: BusStop[];
  selectedPoint: { lat: number; lng: number } | null;
  onPickPoint: (point: { lat: number; lng: number }) => void;
  onSelectStop: (stop: BusStop) => void;
}

export function StopPickerMap({
  stops,
  selectedPoint,
  onPickPoint,
  onSelectStop,
}: StopPickerMapProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const mapRef = useRef<L.Map | null>(null);
  const markersRef = useRef<L.LayerGroup | null>(null);
  const onPickRef = useRef(onPickPoint);
  const onSelectRef = useRef(onSelectStop);
  onPickRef.current = onPickPoint;
  onSelectRef.current = onSelectStop;

  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;

    const initial: L.LatLngExpression =
      stops.length > 0 ? [stops[0].latitude, stops[0].longitude] : [17.385, 78.4867];
    const map = L.map(containerRef.current).setView(initial, 14);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '&copy; OpenStreetMap contributors',
    }).addTo(map);

    map.on('click', (event: L.LeafletMouseEvent) => {
      onPickRef.current({ lat: event.latlng.lat, lng: event.latlng.lng });
    });

    markersRef.current = L.layerGroup().addTo(map);
    mapRef.current = map;

    window.setTimeout(() => map.invalidateSize(), 120);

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
    const bounds: L.LatLngExpression[] = [];

    for (const stop of stops) {
      const point: L.LatLngExpression = [stop.latitude, stop.longitude];
      bounds.push(point);

      const marker = L.circleMarker(point, {
        radius: 9,
        color: '#ffffff',
        weight: 2,
        fillColor: '#ea580c',
        fillOpacity: 1,
      }).bindTooltip(`${stop.order}. ${stop.name}`);
      marker.on('click', (e) => {
        L.DomEvent.stopPropagation(e);
        onSelectRef.current(stop);
      });
      marker.addTo(layer);
    }

    if (selectedPoint) {
      const p: L.LatLngExpression = [selectedPoint.lat, selectedPoint.lng];
      L.circleMarker(p, {
        radius: 10,
        color: '#ffffff',
        weight: 3,
        fillColor: '#1565c0',
        fillOpacity: 1,
      })
        .bindTooltip('Selected stop location')
        .addTo(layer);
    }

    if (stops.length >= 2) {
      L.polyline(bounds, {
        color: '#1565c0',
        weight: 3,
        opacity: 0.65,
      }).addTo(layer);
    }
  }, [stops, selectedPoint]);

  return (
    <div
      ref={containerRef}
      style={{ height: 220, width: '100%', borderRadius: 10, border: '1px solid var(--border)' }}
      aria-label="Click on map to pick stop coordinates"
    />
  );
}
