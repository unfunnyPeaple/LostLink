package pk.wieik.ti.application;

import pk.wieik.ti.domain.exception.ForbiddenException;
import pk.wieik.ti.domain.exception.UnauthorizedException;
import pk.wieik.ti.domain.model.User;
import pk.wieik.ti.domain.model.UserRole;
import pk.wieik.ti.domain.port.UserRepository;

import java.util.UUID;

public class AccessGuard {

    private final UserRepository userRepository;

    public AccessGuard(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    public User requireActiveUser(UUID userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new UnauthorizedException("Konto nie istnieje"));
        if (user.blocked()) {
            throw new ForbiddenException("Konto jest zablokowane");
        }
        return user;
    }

    public User requireAdmin(UUID userId) {
        User user = requireActiveUser(userId);
        if (user.role() != UserRole.ADMIN) {
            throw new ForbiddenException("Wymagane uprawnienia administratora");
        }
        return user;
    }
}