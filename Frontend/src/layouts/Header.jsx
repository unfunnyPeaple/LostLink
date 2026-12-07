import { useState } from "react";
import { Link } from "react-router-dom";
import { CloseIcon, LogoMark, MenuIcon, PlusIcon } from "../components/icons";
import { initials } from "../utils/format";

export default function Header({ me }) {
    const [menuOpen, setMenuOpen] = useState(false);

    return (
        <header className="site-header">
            <div className="container site-header__inner">
                <Link className="logo" to="/" onClick={() => setMenuOpen(false)}>
                    <LogoMark />
                    <span>LostLink</span>
                </Link>

                <nav
                    id="site-nav"
                    className={`site-nav ${menuOpen ? "is-open" : ""}`}
                    aria-label="Główna nawigacja"
                    onClick={() => setMenuOpen(false)}
                >
                    <Link to="/#ogloszenia">Ogłoszenia</Link>
                    <Link to="/mapa">Mapa</Link>
                    {me && <Link to="/myListings">Moje ogłoszenia</Link>}
                    {me?.role === "ADMIN" && <Link to="/admin">Administracja</Link>}
                </nav>

                <div className="site-header__actions">
                    {me ? (
                        <>
                            <Link className="btn btn--account" to="/account">
                                <span className="avatar avatar--sm">{initials(me.displayName)}</span>
                                <span className="btn--account__name">{me.displayName}</span>
                            </Link>
                            <Link
                                className="btn btn--primary site-header__add"
                                to="/listings/add"
                                aria-label="Dodaj ogłoszenie"
                            >
                                <PlusIcon size={16} />
                                <span className="btn__label">Dodaj ogłoszenie</span>
                            </Link>
                        </>
                    ) : (
                        <Link className="btn btn--ghost" to="/login">
                            Zaloguj się
                        </Link>
                    )}

                    <button
                        type="button"
                        className="menu-toggle"
                        aria-label={menuOpen ? "Zamknij menu" : "Otwórz menu"}
                        aria-expanded={menuOpen}
                        aria-controls="site-nav"
                        onClick={() => setMenuOpen((o) => !o)}
                    >
                        {menuOpen ? <CloseIcon size={18} /> : <MenuIcon size={18} />}
                    </button>
                </div>
            </div>
        </header>
    );
}