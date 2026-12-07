import { useEffect, useMemo, useState } from "react";
import { useAuth } from "../../../app/providers/useAuth";
import { SearchIcon, TrashIcon } from "../../../components/icons";
import { api } from "../../../lib/api";
import { initials } from "../../../utils/format";

function formatJoined(iso) {
    return new Date(iso).toLocaleDateString("pl-PL", { month: "short", year: "numeric" });
}

export default function UsersTab() {
    const { me } = useAuth();
    const [users, setUsers] = useState([]);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");
    const [query, setQuery] = useState("");
    const [busyId, setBusyId] = useState(null);
    const [reloadKey, setReloadKey] = useState(0);

    useEffect(() => {
        let active = true;

        api("GET", "/users")
            .then((response) => {
                if (active) setUsers(response);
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

    const visibleUsers = useMemo(() => {
        const phrase = query.trim().toLowerCase();
        if (!phrase) return users;
        return users.filter(
            (user) =>
                user.displayName.toLowerCase().includes(phrase) ||
                user.email.toLowerCase().includes(phrase),
        );
    }, [users, query]);

    async function runAction(user, method, path, body) {
        setError("");
        setBusyId(user.id);
        try {
            await api(method, path, body);
            setReloadKey((key) => key + 1);
        } catch (requestError) {
            setError(requestError.message);
        } finally {
            setBusyId(null);
        }
    }

    function removeUser(user) {
        if (confirm(`Usunąć konto ${user.email} razem z jego ogłoszeniami?`)) {
            runAction(user, "DELETE", "/users/delete", { id: user.id });
        }
    }

    return (
        <section>
            <div className="admin-section__head">
                <h2 className="admin-section__title">Użytkownicy</h2>
                <label className="admin-search">
                    <SearchIcon size={16} />
                    <span className="sr-only">Szukaj użytkownika</span>
                    <input
                        type="search"
                        placeholder="Nazwa lub e-mail"
                        value={query}
                        onChange={(event) => setQuery(event.target.value)}
                    />
                </label>
            </div>

            {error && <p className="error" role="alert">{error}</p>}

            <div className="admin-card">
                {loading && <p className="admin-card__empty">Ładowanie użytkowników...</p>}
                {!loading && visibleUsers.length === 0 && (
                    <p className="admin-card__empty">Brak użytkowników pasujących do wyszukiwania.</p>
                )}
                {!loading && visibleUsers.length > 0 && (
                    <table className="admin-table">
                        <thead>
                            <tr>
                                <th>Użytkownik</th>
                                <th>Ogłoszenia</th>
                                <th>Dołączył(a)</th>
                                <th>Rola</th>
                                <th><span className="sr-only">Akcje</span></th>
                            </tr>
                        </thead>
                        <tbody>
                            {visibleUsers.map((user) => {
                                const isMe = user.id === me.id;
                                const busy = busyId === user.id;

                                return (
                                    <tr key={user.id}>
                                        <td>
                                            <div className="admin-user">
                                                <span className="avatar">{initials(user.displayName)}</span>
                                                <div>
                                                    <strong>
                                                        {user.displayName}
                                                        {user.blocked && <span className="badge badge--blocked">Zablokowany</span>}
                                                    </strong>
                                                    <small>{user.email}</small>
                                                </div>
                                            </div>
                                        </td>
                                        <td>{user.listingCount}</td>
                                        <td>{formatJoined(user.createdAt)}</td>
                                        <td>
                                            <select
                                                className="admin-select"
                                                aria-label={`Rola użytkownika ${user.displayName}`}
                                                value={user.role}
                                                disabled={isMe || busy}
                                                onChange={(event) =>
                                                    runAction(user, "POST", "/users/role", { id: user.id, role: event.target.value })
                                                }
                                            >
                                                <option value="USER">Użytkownik</option>
                                                <option value="ADMIN">Administrator</option>
                                            </select>
                                        </td>
                                        <td className="admin-table__actions">
                                            {isMe ? (
                                                <small>To Ty</small>
                                            ) : (
                                                <>
                                                    <button
                                                        type="button"
                                                        className={`btn ${user.blocked ? "btn--outline" : "btn--danger"}`}
                                                        disabled={busy}
                                                        onClick={() =>
                                                            runAction(user, "POST", "/users/block", { id: user.id, blocked: !user.blocked })
                                                        }
                                                    >
                                                        {user.blocked ? "Odblokuj" : "Zablokuj"}
                                                    </button>
                                                    <button
                                                        type="button"
                                                        className="icon-btn"
                                                        aria-label={`Usuń użytkownika ${user.displayName}`}
                                                        disabled={busy}
                                                        onClick={() => removeUser(user)}
                                                    >
                                                        <TrashIcon size={14} />
                                                    </button>
                                                </>
                                            )}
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