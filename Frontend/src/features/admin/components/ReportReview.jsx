import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { api } from "../../../lib/api";
import { timeAgo } from "../../../utils/format";
import { badgeFor } from "../../listings/badges";
import { useCategories } from "../../listings/useCategories";
import { reasonLabel } from "../../reports/reasons";

const STATUS_LABELS = {
    ACCEPTED: "przyjęte (ogłoszenie ukryte)",
    REJECTED: "odrzucone",
};

export default function ReportReview({ report, onResolved, onClose }) {
    const { labelOf } = useCategories();
    const [listing, setListing] = useState(null);
    const [listingError, setListingError] = useState("");
    const [adminNote, setAdminNote] = useState("");
    const [blockAuthor, setBlockAuthor] = useState(false);
    const [busy, setBusy] = useState(false);
    const [error, setError] = useState("");

    useEffect(() => {
        let active = true;

        api("GET", `/listings/${report.listingId}`)
            .then((response) => {
                if (active) setListing(response);
            })
            .catch((requestError) => {
                if (active) setListingError(requestError.message);
            });

        return () => {
            active = false;
        };
    }, [report.listingId]);

    async function resolve(action) {
        setError("");
        setBusy(true);
        try {
            await api("POST", `/reports/${action}`, { id: report.id, adminNote });
            if (action === "accept" && blockAuthor) {
                await api("POST", "/users/block", { id: report.listingAuthorId, blocked: true });
            }
            onResolved();
        } catch (requestError) {
            setError(requestError.message);
            setBusy(false);
        }
    }

    const pending = report.status === "PENDING";
    const badge = listing ? badgeFor(listing) : null;

    return (
        <section className="admin-card admin-review" aria-label="Rozpatrywanie zgłoszenia">
            <header className="admin-review__head">
                <h3>Rozpatrujesz: {report.listingTitle}</h3>
                <span>
                    {reasonLabel(report.reason)} · zgłosił(a) {report.reporterName}
                    <button type="button" className="link-btn admin-review__close" onClick={onClose}>
                        Zamknij
                    </button>
                </span>
            </header>

            <div className="admin-review__listing">
                {listingError && <p className="error" role="alert">{listingError}</p>}
                {!listing && !listingError && <p>Ładowanie ogłoszenia...</p>}
                {listing && (
                    <>
                        <p className="admin-review__meta">
                            <span className={`badge badge--${badge.mod}`}>{badge.label}</span>
                            <span>
                                {labelOf(listing.category)} · autor: {listing.authorName} · dodano {timeAgo(listing.createdAt)}
                            </span>
                            {listing.hiddenByAdmin && <span className="badge badge--blocked">Ukryte</span>}
                        </p>
                        <dl className="admin-review__facts">
                            <div>
                                <dt>Miejsce:</dt>
                                <dd>{listing.location}</dd>
                            </div>
                            <div>
                                <dt>Opis:</dt>
                                <dd>{listing.description}</dd>
                            </div>
                            <div>
                                <dt>Odbiór i kontakt:</dt>
                                <dd>{listing.contact}</dd>
                            </div>
                        </dl>
                        <Link className="link-btn" to={`/listings/${listing.id}`}>
                            Otwórz pełne ogłoszenie
                        </Link>
                    </>
                )}
            </div>

            {report.comment && (
                <p className="admin-review__comment">
                    <strong>Komentarz zgłaszającego:</strong> {report.comment}
                </p>
            )}

            {pending ? (
                <>
                    <label className="admin-form__field">
                        <span>Notatka administratora (opcjonalnie)</span>
                        <textarea
                            className="admin-textarea"
                            placeholder="np. widoczny numer dowodu na zdjęciu"
                            maxLength={500}
                            value={adminNote}
                            onChange={(event) => setAdminNote(event.target.value)}
                        />
                    </label>

                    {error && <p className="error" role="alert">{error}</p>}

                    <div className="admin-review__actions">
                        <button type="button" className="btn btn--dark" disabled={busy} onClick={() => resolve("accept")}>
                            Przyjmij i ukryj ogłoszenie
                        </button>
                        <button type="button" className="btn btn--outline" disabled={busy} onClick={() => resolve("reject")}>
                            Odrzuć zgłoszenie
                        </button>
                        <label className="admin-review__block">
                            <input
                                type="checkbox"
                                checked={blockAuthor}
                                disabled={busy}
                                onChange={(event) => setBlockAuthor(event.target.checked)}
                            />
                            Zablokuj też autora
                        </label>
                    </div>
                </>
            ) : (
                <p className="admin-review__resolved">
                    Zgłoszenie <strong>{STATUS_LABELS[report.status]}</strong> {timeAgo(report.handledAt)}
                    {report.adminNote && <> · notatka: {report.adminNote}</>}
                </p>
            )}
        </section>
    );
}