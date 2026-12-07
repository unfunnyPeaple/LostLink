import Profile from "../features/account/components/Profile";
import { useAuth } from "../app/providers/useAuth";

export default function AccountPage() {
    const { me, logout, error } = useAuth();

    return (
        <div className="container panel">
            {error && <p className="error" role="alert">{error}</p>}
            <Profile me={me} onLogout={logout} />
        </div>
    );
}