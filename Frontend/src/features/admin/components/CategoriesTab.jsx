import { useEffect, useState } from "react";
import { PencilIcon, TrashIcon } from "../../../components/icons";
import { api } from "../../../lib/api";
import { invalidateCategories } from "../../listings/useCategories";

export default function CategoriesTab() {
    const [categories, setCategories] = useState([]);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");
    const [busy, setBusy] = useState(false);
    const [reloadKey, setReloadKey] = useState(0);

    const [newCode, setNewCode] = useState("");
    const [newName, setNewName] = useState("");
    const [editingCode, setEditingCode] = useState(null);
    const [editingName, setEditingName] = useState("");

    useEffect(() => {
        let active = true;

        api("GET", "/categories/")
            .then((response) => {
                if (active) setCategories(response);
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

    /** Wysyła akcję do API; zwraca true, gdy się udała (żeby wyczyścić formularz). */
    async function runAction(method, path, body) {
        setError("");
        setBusy(true);
        try {
            await api(method, path, body);
            invalidateCategories();
            setReloadKey((key) => key + 1);
            return true;
        } catch (requestError) {
            setError(requestError.message);
            return false;
        } finally {
            setBusy(false);
        }
    }

    async function addCategory(event) {
        event.preventDefault();
        const added = await runAction("POST", "/categories/create", { code: newCode, name: newName });
        if (added) {
            setNewCode("");
            setNewName("");
        }
    }

    function startEditing(category) {
        setEditingCode(category.code);
        setEditingName(category.name);
    }

    async function saveName(event) {
        event.preventDefault();
        const saved = await runAction("POST", "/categories/rename", { code: editingCode, name: editingName });
        if (saved) setEditingCode(null);
    }

    function removeCategory(category) {
        if (confirm(`Usunąć kategorię „${category.name}”?`)) {
            runAction("DELETE", "/categories/delete", { code: category.code });
        }
    }

    return (
        <section>
            <div className="admin-section__head">
                <h2 className="admin-section__title">Kategorie</h2>
            </div>

            <form className="admin-card admin-form" onSubmit={addCategory}>
                <label className="admin-form__field">
                    <span>Kod</span>
                    <input
                        className="admin-input"
                        placeholder="np. BIKES"
                        value={newCode}
                        onChange={(event) => setNewCode(event.target.value.toUpperCase())}
                        required
                    />
                </label>
                <label className="admin-form__field admin-form__field--grow">
                    <span>Nazwa wyświetlana</span>
                    <input
                        className="admin-input"
                        placeholder="np. Rowery i hulajnogi"
                        value={newName}
                        onChange={(event) => setNewName(event.target.value)}
                        required
                    />
                </label>
                <button type="submit" className="btn btn--primary" disabled={busy}>
                    Dodaj kategorię
                </button>
                <p className="admin-form__hint">
                    Kod to stały identyfikator: wielkie litery i znak _, nie da się go potem zmienić.
                </p>
            </form>

            {error && <p className="error" role="alert">{error}</p>}

            <div className="admin-card">
                {loading && <p className="admin-card__empty">Ładowanie kategorii...</p>}
                {!loading && categories.length === 0 && (
                    <p className="admin-card__empty">Brak kategorii.</p>
                )}
                {!loading && categories.length > 0 && (
                    <table className="admin-table">
                        <thead>
                            <tr>
                                <th>Nazwa</th>
                                <th>Kod</th>
                                <th><span className="sr-only">Akcje</span></th>
                            </tr>
                        </thead>
                        <tbody>
                            {categories.map((category) => (
                                <tr key={category.code}>
                                    <td>
                                        {editingCode === category.code ? (
                                            <form className="admin-inline-form" onSubmit={saveName}>
                                                <input
                                                    className="admin-input"
                                                    aria-label="Nowa nazwa kategorii"
                                                    value={editingName}
                                                    onChange={(event) => setEditingName(event.target.value)}
                                                    autoFocus
                                                    required
                                                />
                                                <button type="submit" className="btn btn--dark" disabled={busy}>
                                                    Zapisz
                                                </button>
                                                <button type="button" className="btn btn--outline" onClick={() => setEditingCode(null)}>
                                                    Anuluj
                                                </button>
                                            </form>
                                        ) : (
                                            <strong>{category.name}</strong>
                                        )}
                                    </td>
                                    <td><code className="admin-code">{category.code}</code></td>
                                    <td className="admin-table__actions">
                                        <button
                                            type="button"
                                            className="icon-btn"
                                            aria-label={`Zmień nazwę kategorii ${category.name}`}
                                            disabled={busy}
                                            onClick={() => startEditing(category)}
                                        >
                                            <PencilIcon size={14} />
                                        </button>
                                        <button
                                            type="button"
                                            className="icon-btn"
                                            aria-label={`Usuń kategorię ${category.name}`}
                                            disabled={busy}
                                            onClick={() => removeCategory(category)}
                                        >
                                            <TrashIcon size={14} />
                                        </button>
                                    </td>
                                </tr>
                            ))}
                        </tbody>
                    </table>
                )}
            </div>
        </section>
    );
}