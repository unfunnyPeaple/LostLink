import { useEffect } from "react";
import L from "leaflet";
import {
    CircleMarker, MapContainer, TileLayer, Tooltip, ZoomControl, useMap, useMapEvents,
} from "react-leaflet";

const KRAKOW = [50.0647, 19.945];

const COLORS = { LOST: "#c2410c", FOUND: "#3445c8" };

function FitToListings({ listings }) {
    const map = useMap();

    useEffect(() => {
        if (listings.length === 0) return;
        const bounds = L.latLngBounds(listings.map((l) => [l.latitude, l.longitude]));
        map.fitBounds(bounds, { padding: [48, 48], maxZoom: 16 });
    }, [map, listings]);

    return null;
}

function FlyToSelected({ selected }) {
    const map = useMap();

    useEffect(() => {
        if (!selected) return;
        map.flyTo([selected.latitude, selected.longitude], Math.max(map.getZoom(), 16), { duration: 0.6 });
    }, [map, selected]);

    return null;
}

function EmptyClick({ onClick }) {
    useMapEvents({ click: onClick });
    return null;
}

export default function ListingsOverviewMap({ listings, selectedId, onSelect }) {
    const selected = listings.find((l) => l.id === selectedId) ?? null;

    return (
        <MapContainer center={KRAKOW} zoom={13} zoomControl={false} className="overview-map">
            <TileLayer
                attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'
                url="https://tile.openstreetmap.org/{z}/{x}/{y}.png"
            />
            <ZoomControl position="bottomright" />
            <FitToListings listings={listings} />
            <FlyToSelected selected={selected} />
            <EmptyClick onClick={() => onSelect(null)} />

            {listings.map((listing) => {
                const isSelected = listing.id === selectedId;
                return (
                    <CircleMarker
                        key={listing.id}
                        center={[listing.latitude, listing.longitude]}
                        radius={isSelected ? 11 : 8}
                        bubblingMouseEvents={false}
                        pathOptions={{
                            color: "#ffffff",
                            weight: isSelected ? 3 : 2,
                            fillColor: COLORS[listing.type] ?? COLORS.FOUND,
                            fillOpacity: 1,
                        }}
                        eventHandlers={{ click: () => onSelect(listing.id) }}
                    >
                        <Tooltip direction="top" offset={[0, -8]}>{listing.title}</Tooltip>
                    </CircleMarker>
                );
            })}
        </MapContainer>
    );
}