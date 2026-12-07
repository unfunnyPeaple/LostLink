import { useEffect, useMemo, useState } from "react";
import { Link } from "react-router-dom";
import { ArrowRightIcon, SearchIcon, TrashIcon } from "../../../components/icons";
import { api } from "../../../lib/api";
import { formatListingDate } from "../../../utils/format";
import { badgeFor } from "../../listings/badges";
import { useCategories } from "../../listings/useCategories";

const VISIBILITY_FILTERS = [
    { id: "ALL", label: "Wszystkie" },
    { id: "VISIBLE", label: "Widoczne" },
    { id: "HIDDEN", label: "Ukryte" },
];

const TYPE_LABELS = { LOST: "Zgubione", FOUND: "Znalezione" };

export default function ListingsTab() {
    const { labelOf } = useCategories();
    const [listings, setListings] = useState([]);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");
    const [query, setQuery] = useState("");
    const [visibility, setVisibility] = useState("ALL");
    const [busyId, setBusyId] = useState(null);
    const [reloadKey, setReloadKey] = useState(0);

    useEffect(() => {
        let active = true;

        Promise.all([api("GET", "/listings/"), api("GET", "/listings/hidden")])
            .then(([visibleListings, hiddenListings]) => {
                if (!active) return;
                const all = [...visibleListings, ...hiddenListings];
                all.sort((a, b) => new Date(b.date) - new Date(a.date));
                setListings(all);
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
    }, [reloadKey]);

    const filteredListings = useMemo(() => {
        const phrase = query.trim().toLowerCase();
        return listings
            .filter((listing) => visibility === "ALL" || (visibility === "HIDDEN") === listing.hiddenByAdmin)
            .filter(
                (listing) =>
                    !phrase ||
                    listing.title.toLowerCase().includes(phrase) ||
                    (listing.displayName ?? "").toLowerCase().includes(phrase),
            );
    }, [listings, query, visibility]);

    async function runAction(listing, method, path, body) {
        setError("");
        setBusyId(listing.id);
        try {
            await api(method, path, body);
            setReloadKey((key) => key + 1);
        } catch (requestError) {
            setError(requestError.message);
        } finally {
            setBusyId(null);
        }
    }

    function toggleHidden(listing) {
        runAction(listing, "POST", "/listings/hide", { id: listing.id, hidden: !listing.hiddenByAdmin });
    }

    function removeListing(listing) {
        if (confirm(`Usunąć ogłoszenie „${listing.title}”? Tego nie da się cofnąć.`)) {
            runAction(listing, "DELETE", "/listings/delete", { id: listing.id });
        }
    }

    return (
        <section>
            <div className="admin-section__head">
                <h2 className="admin-section__title">
                    Ogłoszenia <small className="admin-section__count">{filteredListings.length} z {listings.length}</small>
                </h2>
                <div className="admin-section__tools">
                    <label className="admin-search">
                        <SearchIcon size={16} />
                        <span className="sr-only">Szukaj ogłoszenia</span>
                        <input
                            type="search"
                            placeholder="Tytuł lub autor"
                            value={query}
                            onChange={(event) => setQuery(event.target.value)}
                        />
                    </label>
                    <select
                        className="admin-select"
                        aria-label="Widoczność ogłoszeń"
                        value={visibility}
                        onChange={(event) => setVisibility(event.target.value)}
                    >
                        {VISIBILITY_FILTERS.map(({ id, label }) => (
                            <option key={id} value={id}>{label}</option>
                        ))}
                    </select>
                </div>
            </div>

            {error && <p className="error" role="alert">{error}</p>}

            <div className="admin-card">
                {loading && <p className="admin-card__empty">Ładowanie ogłoszeń...</p>}
                {!loading && filteredListings.length === 0 && (
                    <p className="admin-card__empty">Brak ogłoszeń pasujących do filtrów.</p>
                )}
                {!loading && filteredListings.length > 0 && (
                    <table className="admin-table">
                        <thead>
                            <tr>
                                <th>Ogłoszenie</th>
                                <th>Autor</th>
                                <th>Data</th>
                                <th>Status</th>
                                <th><span className="sr-only">Akcje</span></th>
                            </tr>
                        </thead>
                        <tbody>
                            {filteredListings.map((listing) => {
                                const badge = badgeFor(listing);
                                const busy = busyId === listing.id;

                                return (
                                    <tr key={listing.id}>
                                        <td>
                                            <strong>{listing.title}</strong>
                                            <small className="admin-cell__sub">
                                                {labelOf(listing.category)} · {TYPE_LABELS[listing.type]}
                                            </small>
                                        </td>
                                        <td>{listing.displayName}</td>
                                        <td>{formatListingDate(listing.date)}</td>
                                        <td>
                                            <div className="admin-badges">
                                                <span className={`badge badge--${badge.mod}`}>{badge.label}</span>
                                                {listing.hiddenByAdmin && <span className="badge badge--blocked">Ukryte</span>}
                                            </div>
                                        </td>
                                        <td className="admin-table__actions">
                                            <button
                                                type="button"
                                                className={`btn ${listing.hiddenByAdmin ? "btn--outline" : "btn--danger"}`}
                                                disabled={busy}
                                                onClick={() => toggleHidden(listing)}
                                            >
                                                {listing.hiddenByAdmin ? "Odkryj" : "Ukryj"}
                                            </button>
                                            <Link
                                                className="icon-btn"
                                                to={`/listings/${listing.id}`}
                                                aria-label={`Otwórz ogłoszenie ${listing.title}`}
                                            >
                                                <ArrowRightIcon size={14} />
                                            </Link>
                                            <button
                                                type="button"
                                                className="icon-btn"
                                                aria-label={`Usuń ogłoszenie ${listing.title}`}
                                                disabled={busy}
                                                onClick={() => removeListing(listing)}
                                            >
                                                <TrashIcon size={14} />
                                            </button>
                                        </td>
                                    </tr>
                                );
                            })}
                        </tbody>
                    </table>
                )}
            </div>
        </section>
    );
}