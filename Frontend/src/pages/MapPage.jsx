import { useEffect, useMemo, useRef, useState } from "react";
import { Link } from "react-router-dom";
import { ChevronDownIcon, SearchIcon } from "../components/icons";
import { badgeFor } from "../features/listings/badges";
import ListingsOverviewMap from "../features/listings/components/ListingsOverviewMap";
import { LISTING_TYPES, TIME_RANGES } from "../features/listings/constants";
import { useCategories } from "../features/listings/useCategories";
import { api } from "../lib/api";
import { formatListingDate } from "../utils/format";

const DAY_MS = 24 * 60 * 60 * 1000;
const TYPE_LABELS = { LOST: "Zgubione", FOUND: "Znalezione" };

export default function MapPage() {
    const [listings, setListings] = useState([]);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");
    const [query, setQuery] = useState("");
    const [type, setType] = useState("ALL");
    const [category, setCategory] = useState("ALL");
    const { categories } = useCategories();
    const [range, setRange] = useState("ALL");
    const [selectedId, setSelectedId] = useState(null);
    const [openedAt] = useState(() => Date.now());
    const listRef = useRef(null);

    useEffect(() => {
        let active = true;

        api("GET", "/listings/")
            .then((response) => {
                if (active) setListings(Array.isArray(response) ? response : []);
            })
            .catch((requestError) => {
                if (active) setError(requestError.message);
            })
            .finally(() => {
                if (active) setLoading(false);
            });

        return () => {
            active = false;
        };
    }, []);

    const visible = useMemo(() => {
        const q = query.trim().toLowerCase();
        const days = TIME_RANGES.find((r) => r.id === range)?.days;
        const cutoff = days ? openedAt - days * DAY_MS : null;

        return listings
            .filter((l) => l.latitude != null && l.status !== "RETURNED")
            .filter((l) => type === "ALL" || l.type === type)
            .filter((l) => category === "ALL" || l.category === category)
            .filter((l) => !cutoff || new Date(l.date).getTime() >= cutoff)
            .filter((l) => !q || `${l.title} ${l.description} ${l.location}`.toLowerCase().includes(q))
            .sort((a, b) => b.date.localeCompare(a.date));
    }, [listings, query, type, category, range, openedAt]);

    const selected = visible.find((l) => l.id === selectedId) ?? null;

    useEffect(() => {
        const list = listRef.current;
        const item = list?.querySelector(`[data-id="${selectedId}"]`);
        if (!item) return;
        list.scrollTo({
            top: item.offsetTop - list.clientHeight / 2 + item.clientHeight / 2,
            behavior: "smooth",
        });
    }, [selectedId]);

    return (
        <div className="container map-page">
            <aside className="map-panel">
                <h1 className="map-panel__title">Mapa ogłoszeń</h1>

                <label className="map-panel__search">
                    <SearchIcon size={16} />
                    <span className="sr-only">Szukaj ogłoszeń</span>
                    <input
                        type="search"
                        placeholder="Czego szukasz?"
                        value={query}
                        onChange={(event) => setQuery(event.target.value)}
                    />
                </label>

                <div className="segmented" role="group" aria-label="Typ ogłoszenia">
                    {LISTING_TYPES.map(({ id, label }) => (
                        <button
                            key={id}
                            type="button"
                            className={`segmented__btn ${type === id ? "is-active" : ""}`}
                            aria-pressed={type === id}
                            onClick={() => setType(id)}
                        >
                            {label}
                        </button>
                    ))}
                </div>

                <div className="map-panel__selects">
                    <label className="map-select">
                        <span className="sr-only">Kategoria</span>
                        <select value={category} onChange={(event) => setCategory(event.target.value)}>
                            <option value="ALL">Kategoria</option>
                            {categories.map(({ id, label }) => (
                                <option key={id} value={id}>{label}</option>
                            ))}
                        </select>
                        <ChevronDownIcon size={14} />
                    </label>
                    <label className="map-select">
                        <span className="sr-only">Okres</span>
                        <select value={range} onChange={(event) => setRange(event.target.value)}>
                            {TIME_RANGES.map(({ id, label }) => (
                                <option key={id} value={id}>{label}</option>
                            ))}
                        </select>
                        <ChevronDownIcon size={14} />
                    </label>
                </div>

                {loading ? (
                    <p className="map-panel__info" aria-live="polite">Ładowanie ogłoszeń...</p>
                ) : error ? (
                    <p className="error" role="alert">{error}</p>
                ) : visible.length === 0 ? (
                    <p className="map-panel__info">Brak ogłoszeń z pinezką dla wybranych filtrów.</p>
                ) : (
                    <ul className="map-list" ref={listRef}>
                        {visible.map((listing) => (
                            <li key={listing.id} data-id={listing.id}>
                                <button
                                    type="button"
                                    className={`map-list__item ${listing.id === selectedId ? "is-selected" : ""}`}
                                    aria-pressed={listing.id === selectedId}
                                    onClick={() => setSelectedId(listing.id)}
                                >
                                    <span className={`map-dot map-dot--${listing.type.toLowerCase()}`} aria-hidden="true" />
                                    <span className="map-list__text">
                                        <strong>{listing.title}</strong>
                                        <small>
                                            {TYPE_LABELS[listing.type]} · {listing.location} · {formatListingDate(listing.date)}
                                        </small>
                                    </span>
                                </button>
                            </li>
                        ))}
                    </ul>
                )}
            </aside>

            <div className="map-page__map">
                <ListingsOverviewMap listings={visible} selectedId={selectedId} onSelect={setSelectedId} />

                <div className="map-legend" aria-hidden="true">
                    <span><span className="map-dot map-dot--lost" /> Zgubione</span>
                    <span><span className="map-dot map-dot--found" /> Znalezione</span>
                </div>

                {selected && (
                    <div className="map-selected">
                        <span className={`badge badge--${badgeFor(selected).mod}`}>{badgeFor(selected).label}</span>
                        <strong>{selected.title}</strong>
                        <small>{selected.location} · {formatListingDate(selected.date)}</small>
                        <div className="map-selected__actions">
                            <Link className="btn btn--primary" to={`/listings/${selected.id}`}>
                                Zobacz ogłoszenie
                            </Link>
                            <button type="button" className="link-btn" onClick={() => setSelectedId(null)}>
                                Zamknij
                            </button>
                        </div>
                    </div>
                )}
            </div>
        </div>
    );
}