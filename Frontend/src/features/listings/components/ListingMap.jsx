import { Circle, CircleMarker, MapContainer, TileLayer } from "react-leaflet";

const AREA_RADIUS_M = 300;

const COLORS = { LOST: "#c2410c", FOUND: "#3445c8" };

export default function ListingMap({ latitude, longitude, type }) {
    const center = [latitude, longitude];
    const color = COLORS[type] ?? COLORS.FOUND;

    return (
        <MapContainer center={center} zoom={15} scrollWheelZoom={false} className="listing-map">
            <TileLayer
                attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'
                url="https://tile.openstreetmap.org/{z}/{x}/{y}.png"
            />
            <Circle
                center={center}
                radius={AREA_RADIUS_M}
                pathOptions={{ color, weight: 2, dashArray: "6 6", fillColor: color, fillOpacity: 0.15 }}
            />
            <CircleMarker
                center={center}
                radius={6}
                pathOptions={{ color: "#ffffff", weight: 2, fillColor: color, fillOpacity: 1 }}
            />
        </MapContainer>
    );
}