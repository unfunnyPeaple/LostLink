import { useEffect, useId, useState } from "react";
import L from "leaflet";
import { MapContainer, Marker, TileLayer, useMap, useMapEvents } from "react-leaflet";
import { PinIcon, SearchIcon } from "../../../components/icons";
import { searchPlaces } from "../../../lib/geocode";

const KRAKOW = [50.0647, 19.945];

const PIN = L.divIcon({
    className: "map-pin",
    html: "<span></span>",
    iconSize: [28, 34],
    iconAnchor: [14, 29],
});

function ClickHandler({ onPick }) {
    useMapEvents({
        click(event) {
            onPick({ latitude: event.latlng.lat, longitude: event.latlng.lng });
        },
    });
    return null;
}

function FlyTo({ target }) {
    const map = useMap();

    useEffect(() => {
        if (target) map.flyTo(target, 17, { duration: 0.8 });
    }, [map, target]);

    return null;
}


export default function LocationPicker({ location, onLocationChange, value, onChange }) {
    const inputId = useId();
    const [results, setResults] = useState([]);
    const [searching, setSearching] = useState(false);
    const [message, setMessage] = useState("");
    const [flyTarget, setFlyTarget] = useState(null);
    const point = value ? [value.latitude, value.longitude] : null;
    const query = location.trim();

    function handleTextChange(event) {
        onLocationChange(event.target.value);
        setResults([]);
        setMessage("");
    }

    function pick(place) {
        onChange({ latitude: place.latitude, longitude: place.longitude });
        setFlyTarget([place.latitude, place.longitude]);
        setResults([]);
        setMessage("");
    }

    async function search() {
        if (!query || searching) return;
        setSearching(true);
        setMessage("");
        setResults([]);
        try {
            const places = await searchPlaces(query);
            if (places.length === 0) {
                setMessage("Nie znaleźliśmy tego miejsca. Zaznacz je ręcznie na mapie.");
            } else if (places.length === 1) {
                pick(places[0]);
            } else {
                setResults(places);
            }
        } catch (requestError) {
            setMessage(requestError.message);
        } finally {
            setSearching(false);
        }
    }

    function handleKeyDown(event) {
        if (event.key === "Enter") {
            event.preventDefault();
            search();
        }
        if (event.key === "Escape") setResults([]);
    }

    function handleDragEnd(event) {
        const { lat, lng } = event.target.getLatLng();
        onChange({ latitude: lat, longitude: lng });
    }

    return (
        <div className="location-field">
            <div className="listing-form__field">
                <label htmlFor={inputId}>Miejsce</label>
                <div className="location-field__search">
                    <input
                        id={inputId}
                        type="text"
                        value={location}
                        placeholder="np. Wawel, Biblioteka PK, przystanek Teatr Bagatela"
                        required
                        autoComplete="off"
                        onChange={handleTextChange}
                        onKeyDown={handleKeyDown}
                    />
                    <button
                        type="button"
                        className="location-field__search-btn"
                        aria-label="Pokaż na mapie"
                        disabled={!query || searching}
                        onClick={search}
                    >
                        <SearchIcon size={16} />
                        <span className="location-field__search-label">
                            {searching ? "Szukam..." : "Pokaż na mapie"}
                        </span>
                    </button>

                    {results.length > 0 && (
                        <ul className="location-field__results">
                            {results.map((place) => {
                                const [name, ...rest] = place.label.split(", ");
                                return (
                                    <li key={place.id}>
                                        <button type="button" onClick={() => pick(place)}>
                                            <PinIcon size={16} />
                                            <span>
                                                <strong>{name}</strong>
                                                {rest.length > 0 && <small>{rest.join(", ")}</small>}
                                            </span>
                                        </button>
                                    </li>
                                );
                            })}
                        </ul>
                    )}
                </div>
                {message && <p className="location-field__message" role="status">{message}</p>}
            </div>

            <div className="location-field__map">
                <MapContainer
                    center={point ?? KRAKOW}
                    zoom={point ? 16 : 13}
                    //scrollWheelZoom={false}
                    className="location-field__leaflet"
                >
                    <TileLayer
                        attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'
                        url="https://tile.openstreetmap.org/{z}/{x}/{y}.png"
                    />
                    <ClickHandler onPick={onChange} />
                    <FlyTo target={flyTarget} />
                    {point && (
                        <Marker
                            position={point}
                            icon={PIN}
                            draggable
                            eventHandlers={{ dragend: handleDragEnd }}
                        />
                    )}
                </MapContainer>
                <p className="location-field__hint">
                    {point
                        ? "Przeciągnij pinezkę, aby poprawić miejsce"
                        : "Kliknij na mapie, aby postawić pinezkę"}
                </p>
            </div>

            <div className="location-field__status">
                {point ? (
                    <>
                        <span className="location-field__status-ok">Pinezka postawiona</span>
                        <button type="button" className="link-btn" onClick={() => onChange(null)}>
                            Usuń pinezkę
                        </button>
                    </>
                ) : (
                    <span>Pinezka jest opcjonalna, ale ułatwia znalezienie miejsca</span>
                )}
            </div>
        </div>
    );
}