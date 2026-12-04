import { useEffect, useState } from "react";
import { api } from "../../../lib/api";
import { timeAgo } from "../../../utils/format";
import { reasonLabel } from "../../reports/reasons";
import ReportReview from "./ReportReview";

const STATUS_FILTERS = [
    { id: "PENDING", label: "Oczekujące" },
    { id: "ACCEPTED", label: "Przyjęte" },
    { id: "REJECTED", label: "Odrzucone" },
    { id: "ALL", label: "Wszystkie" },
];

export default function ReportsTab() {
    const [status, setStatus] = useState("PENDING");
    const [reports, setReports] = useState([]);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");
    const [selectedId, setSelectedId] = useState(null);
    const [reloadKey, setReloadKey] = useState(0);

    useEffect(() => {
        let active = true;
        const query = status === "ALL" ? "" : `?status=${status}`;

        api("GET", `/reports/${query}`)
            .then((response) => {
                if (active) setReports(response);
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
    }, [status, reloadKey]);

    const selectedReport = reports.find((report) => report.id === selectedId) ?? null;

    function changeStatus(newStatus) {
        setLoading(true);
        setError("");
        setSelectedId(null);
        setStatus(newStatus);
    }

    function handleResolved() {
        setSelectedId(null);
        setReloadKey((key) => key + 1);
    }

    return (
        <section>
            <div className="admin-section__head">
                <h2 className="admin-section__title">Zgłoszenia moderacji</h2>
                <select
                    className="admin-select"
                    aria-label="Pokaż zgłoszenia o statusie"
                    value={status}
                    onChange={(event) => changeStatus(event.target.value)}
                >
                    {STATUS_FILTERS.map(({ id, label }) => (
                        <option key={id} value={id}>{label}</option>
                    ))}
                </select>
            </div>

            {error && <p className="error" role="alert">{error}</p>}

            <div className="admin-card">
                {loading && <p className="admin-card__empty">Ładowanie zgłoszeń...</p>}
                {!loading && reports.length === 0 && (
                    <p className="admin-card__empty">Brak zgłoszeń w tej kategorii.</p>
                )}
                {!loading && reports.length > 0 && (
                    <table className="admin-table">
                        <thead>
                            <tr>
                                <th>Ogłoszenie</th>
                                <th>Powód</th>
                                <th>Komentarz</th>
                                <th>Zgłaszający</th>
                                <th><span className="sr-only">Akcje</span></th>
                            </tr>
                        </thead>
                        <tbody>
                            {reports.map((report) => (
                                <tr key={report.id} className={report.id === selectedId ? "is-selected" : undefined}>
                                    <td>
                                        <strong>{report.listingTitle}</strong>
                                        <small className="admin-cell__sub">autor: {report.listingAuthorName}</small>
                                    </td>
                                    <td>
                                        <span className="badge badge--reason">{reasonLabel(report.reason)}</span>
                                    </td>
                                    <td className="admin-cell__comment">{report.comment ?? "–"}</td>
                                    <td>
                                        {report.reporterName}
                                        <small className="admin-cell__sub">{timeAgo(report.createdAt)}</small>
                                    </td>
                                    <td className="admin-table__actions">
                                        <button
                                            type="button"
                                            className="btn btn--outline"
                                            onClick={() => setSelectedId(report.id)}
                                        >
                                            {report.status === "PENDING" ? "Rozpatrz" : "Szczegóły"}
                                        </button>
                                    </td>
                                </tr>
                            ))}
                        </tbody>
                    </table>
                )}
            </div>

            {selectedReport && (
                <ReportReview
                    key={selectedReport.id}
                    report={selectedReport}
                    onResolved={handleResolved}
                    onClose={() => setSelectedId(null)}
                />
            )}
        </section>
    );
}