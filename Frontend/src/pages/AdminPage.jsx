import { useSearchParams } from "react-router-dom";
import UsersTab from "../features/admin/components/UsersTab";
import CategoriesTab from "../features/admin/components/CategoriesTab";
import ReportsTab from "../features/admin/components/ReportsTab";
import ListingsTab from "../features/admin/components/ListingsTab";

const TABS = [
    { id: "reports", label: "Zgłoszenia moderacji" },
    { id: "listings", label: "Ogłoszenia" },
    { id: "users", label: "Użytkownicy" },
    { id: "categories", label: "Kategorie" },
];

export default function AdminPage() {
    const [searchParams, setSearchParams] = useSearchParams();
    const requestedTab = searchParams.get("tab");
    const activeTab = TABS.some((tab) => tab.id === requestedTab) ? requestedTab : "reports";

    return (
        <div className="admin-page">
            <header className="admin-head">
                <div className="container">
                    <h1 className="admin-head__title">Panel administratora</h1>
                    <nav className="admin-tabs" aria-label="Sekcje panelu administratora">
                        {TABS.map((tab) => (
                            <button
                                key={tab.id}
                                type="button"
                                className={`admin-tabs__tab${tab.id === activeTab ? " is-active" : ""}`}
                                aria-current={tab.id === activeTab ? "page" : undefined}
                                onClick={() => setSearchParams({ tab: tab.id })}
                            >
                                {tab.label}
                            </button>
                        ))}
                    </nav>
                </div>
            </header>

            <div className="container admin-body">
                {activeTab === "reports" && <ReportsTab />}
                {activeTab === "listings" && <ListingsTab />}
                {activeTab === "users" && <UsersTab />}
                {activeTab === "categories" && <CategoriesTab />}
            </div>
        </div>
    );
}