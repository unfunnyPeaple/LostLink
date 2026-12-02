import { useEffect, useState } from "react";
import { Link, useLocation, useParams } from "react-router-dom";
import { useAuth } from "../app/providers/useAuth";
import { CalendarIcon, CATEGORY_ICONS, FlagIcon, PencilIcon, PinIcon, ShareIcon } from "../components/icons";
import { badgeFor } from "../features/listings/badges";
import ListingMap from "../features/listings/components/ListingMap";
import { CATEGORIES } from "../features/listings/constants";
import { api } from "../lib/api";
import { formatDayMonth, formatMonthYear, formatTimeOfDay, initials, timeAgo } from "../utils/format";

const CATEGORY_LABELS = Object.fromEntries(CATEGORIES.map((c) => [c.id, c.label]));
const EDITED_AFTER_MS = 60 * 1000;

function ContactBox({ listing, me, returnTo }) {
    const title = listing.type === "FOUND" ? "Odbiór i kontakt" : "Kontakt";

    if (listing.mine) {
        return (
            <div className="details-contact">
                <h2>To Twoje ogłoszenie</h2>
                <p>{listing.contact}</p>
                <Link className="btn btn--primary details-contact__btn" to={`/listings/${listing.id}/edit`}>
                    <PencilIcon size={16} />
                    Edytuj ogłoszenie
                </Link>
            </div>
        );
    }

    if (!me || listing.contact == null) {
        return (
            <div className="details-contact">
                <h2>{title}</h2>
                <p>Kontakt do autora widzą tylko zalogowani użytkownicy.</p>
                <Link className="btn btn--primary details-contact__btn" to="/login" state={{ from: returnTo }}>
                    Zaloguj się, aby zobaczyć
                </Link>
            </div>
        );
    }

    return (
        <div className="details-contact">
            <h2>{title}</h2>
            <p>{listing.contact}</p>
        </div>
    );
}

export default function ListingDetailsPage() {
    const { id } = useParams();
    const location = useLocation();
    const { me } = useAuth();
    const [listing, setListing] = useState(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");
    const [shareInfo, setShareInfo] = useState("");

    useEffect(() => {
        let active = true;

        api("GET", `/listings/${id}`)
            .then((response) => {
                if (!active) return;
                setListing(response);
                setError("");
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
    }, [id, me?.id]);

    async function share() {
        const url = window.location.href;

        if (navigator.share) {
            try {
                await navigator.share({ title: listing.title, url });
            } catch {
                // użytkownik zamknął okno udostępniania – nic nie robimy
            }
            return;
        }

        try {
            await navigator.clipboard.writeText(url);
            setShareInfo("Link skopiowany do schowka");
        } catch {
            setShareInfo("Nie udało się skopiować linku");
        }
        setTimeout(() => setShareInfo(""), 2500);
    }

    if (loading) {
        return (
            <div className="container details-page" aria-live="polite">
                Ładowanie ogłoszenia...
            </div>
        );
    }

    if (!listing) {
        return (
            <div className="container details-page">
                <div className="empty">
                    <p className="error" role="alert">{error || "Nie znaleziono ogłoszenia."}</p>
                    <Link className="btn btn--outline" to="/">Wróć do ogłoszeń</Link>
                </div>
            </div>
        );
    }

    const badge = badgeFor(listing);
    const CategoryIcon = CATEGORY_ICONS[listing.category] ?? CATEGORY_ICONS.OTHER;
    const categoryLabel = CATEGORY_LABELS[listing.category];
    const timeOfDay = formatTimeOfDay(listing.date);
    const edited = new Date(listing.updatedAt) - new Date(listing.createdAt) > EDITED_AFTER_MS;

    return (
        <div className="container details-page">
            <nav className="breadcrumbs" aria-label="Okruszki">
                <Link to="/#ogloszenia">Ogłoszenia</Link>
                <span aria-hidden="true">/</span>
                <span>{categoryLabel}</span>
                <span aria-hidden="true">/</span>
                <strong aria-current="page">{listing.title}</strong>
            </nav>

            <div className="details-layout">
                <article className="details-card details-main">
                    {listing.photo && (
                        <img className="details-main__photo" src={listing.photo} alt={listing.title} />
                    )}

                    <header className="details-main__head">
                        {!listing.photo && (
                            <span className={`details-main__icon details-main__icon--${listing.type.toLowerCase()}`}>
                                <CategoryIcon size={36} />
                            </span>
                        )}
                        <div className="details-main__titles">
                            <p className="details-main__meta">
                                <span className={`badge badge--${badge.mod}`}>{badge.label}</span>
                                <span>
                                    {categoryLabel} · dodano {timeAgo(listing.createdAt)}
                                    {edited && ` · edytowano ${timeAgo(listing.updatedAt)}`}
                                </span>
                            </p>
                            <h1 className="details-main__title">{listing.title}</h1>
                        </div>
                        <button
                            type="button"
                            className="icon-btn details-main__share"
                            aria-label="Udostępnij ogłoszenie"
                            onClick={share}
                        >
                            <ShareIcon size={16} />
                        </button>
                    </header>

                    {shareInfo && <p className="details-main__info" role="status">{shareInfo}</p>}
                    {listing.status === "RETURNED" && (
                        <p className="details-main__notice">Ta rzecz wróciła już do właściciela.</p>
                    )}

                    <dl className="details-facts">
                        <div className="details-fact">
                            <span className="details-fact__icon"><PinIcon size={18} /></span>
                            <div>
                                <dt>{listing.type === "LOST" ? "Gdzie zgubiono" : "Gdzie znaleziono"}</dt>
                                <dd>{listing.location}</dd>
                            </div>
                        </div>
                        <div className="details-fact">
                            <span className="details-fact__icon"><CalendarIcon size={18} /></span>
                            <div>
                                <dt>Kiedy</dt>
                                <dd>
                                    {formatDayMonth(listing.date)}
                                    {timeOfDay && <small>{timeOfDay}</small>}
                                </dd>
                            </div>
                        </div>
                    </dl>

                    <section className="details-main__desc">
                        <h2>Opis</h2>
                        <p>{listing.description}</p>
                    </section>
                </article>

                <aside className="details-side">
                    <div className="details-card details-author">
                        <div className="details-author__person">
                            <span className="avatar avatar--lg">{initials(listing.authorName)}</span>
                            <div>
                                <strong>{listing.authorName}</strong>
                                <small>Na LostLink od {formatMonthYear(listing.authorSince)}</small>
                            </div>
                        </div>
                        <ContactBox listing={listing} me={me} returnTo={location.pathname} />
                    </div>

                    {!listing.mine && (
                        <button
                            type="button"
                            className="details-report"
                            onClick={() => {
                                // TODO: zgłoszenia – otworzyć formularz zgłoszenia ogłoszenia do moderacji
                            }}
                        >
                            <FlagIcon size={16} />
                            Zgłoś ogłoszenie do moderacji
                        </button>
                    )}
                </aside>

                {listing.latitude != null && (
                    <section className="details-card details-map">
                        <header className="details-map__head">
                            <h2>Lokalizacja</h2>
                            <span>Obszar w promieniu ok. 300 m</span>
                        </header>
                        <ListingMap
                            latitude={listing.latitude}
                            longitude={listing.longitude}
                            type={listing.type}
                        />
                    </section>
                )}
            </div>
        </div>
    );
}