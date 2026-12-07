import { useEffect, useRef, useState } from "react";
import { api } from "../../../lib/api";
import { REPORT_REASONS } from "../reasons";

const MAX_COMMENT = 500;

export default function ReportDialog({ listing, onClose, onReported }) {
    const dialogRef = useRef(null);
    const [reason, setReason] = useState("");
    const [comment, setComment] = useState("");
    const [busy, setBusy] = useState(false);
    const [error, setError] = useState("");

    useEffect(() => {
        dialogRef.current.showModal();
    }, []);

    const commentRequired = reason === "OTHER";

    async function submit(event) {
        event.preventDefault();
        setError("");
        setBusy(true);
        try {
            await api("POST", "/reports/create", {
                listingId: listing.id,
                reason,
                comment: comment.trim() || undefined,
            });
            onReported();
        } catch (requestError) {
            setError(requestError.message);
            setBusy(false);
        }
    }

    return (
        <dialog ref={dialogRef} className="report-dialog" onClose={onClose} aria-labelledby="report-dialog-title">
            <form onSubmit={submit}>
                <h2 id="report-dialog-title">Zgłoś ogłoszenie do moderacji</h2>
                <p className="report-dialog__lead">
                    „{listing.title}” – napisz, co jest nie tak. Zgłoszenie zobaczą tylko administratorzy.
                </p>

                <fieldset className="report-dialog__reasons">
                    <legend>Powód</legend>
                    {REPORT_REASONS.map(({ id, label }) => (
                        <label key={id} className={`report-dialog__reason${reason === id ? " is-active" : ""}`}>
                            <input
                                type="radio"
                                name="reason"
                                value={id}
                                checked={reason === id}
                                onChange={() => setReason(id)}
                                required
                            />
                            {label}
                        </label>
                    ))}
                </fieldset>

                <label className="report-dialog__field">
                    <span>Komentarz {commentRequired ? "(wymagany)" : "(opcjonalnie)"}</span>
                    <textarea
                        placeholder="np. na zdjęciu widać numer dowodu"
                        maxLength={MAX_COMMENT}
                        required={commentRequired}
                        value={comment}
                        onChange={(event) => setComment(event.target.value)}
                    />
                    <small>{comment.length}/{MAX_COMMENT}</small>
                </label>

                {error && <p className="error" role="alert">{error}</p>}

                <div className="report-dialog__actions">
                    <button type="button" className="btn btn--outline" disabled={busy} onClick={onClose}>
                        Anuluj
                    </button>
                    <button type="submit" className="btn btn--dark" disabled={busy}>
                        Wyślij zgłoszenie
                    </button>
                </div>
            </form>
        </dialog>
    );
}