package pk.wieik.ti.application;

import pk.wieik.ti.application.dto.UserDto;
import pk.wieik.ti.domain.exception.ForbiddenException;
import pk.wieik.ti.domain.exception.NotFoundException;
import pk.wieik.ti.domain.exception.UnauthorizedException;
import pk.wieik.ti.domain.model.User;
import pk.wieik.ti.domain.model.UserRole;
import pk.wieik.ti.domain.model.listing.Listing;
import pk.wieik.ti.domain.port.ListingRepository;
import pk.wieik.ti.domain.port.UserRepository;

import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.logging.Logger;

/** Dane użytkowników i akcje administratora. */
public class UserService {

    private static final Logger LOG = Logger.getLogger(UserService.class.getName());

    private final UserRepository userRepository;
    private final ListingRepository listingRepository;
    private final PhotoService photoService;
    private final AccessGuard accessGuard;

    public UserService(UserRepository userRepository, ListingRepository listingRepository, PhotoService photoService, AccessGuard accessGuard) {
        this.userRepository = userRepository;
        this.listingRepository = listingRepository;
        this.photoService = photoService;
        this.accessGuard = accessGuard;
    }

    public UserDto getCurrentUser(UUID currentUserId) {
        return UserDto.from(accessGuard.requireActiveUser(currentUserId));
    }

    public List<UserDto> findAll(UUID currentUserId) {
        accessGuard.requireAdmin(currentUserId);
        Map<UUID, Integer> listingCounts = listingRepository.countByAuthor();

        return userRepository.findAll().stream()
                .map(user -> UserDto.from(user, listingCounts.getOrDefault(user.id(), 0)))
                .toList();
    }

    public UserDto setBlocked(UUID currentUserId, UUID userId, boolean blocked) {
        accessGuard.requireAdmin(currentUserId);
        requireNotSelf(currentUserId, userId, "zablokować");
        requireExists(userId);

        userRepository.setBlocked(userId, blocked);
        LOG.info("Admin " + currentUserId + (blocked ? " zablokował" : " odblokował") + " użytkownika " + userId);
        return UserDto.from(findById(userId));
    }

    public UserDto changeRole(UUID currentUserId, UUID userId, UserRole role) {
        accessGuard.requireAdmin(currentUserId);
        requireNotSelf(currentUserId, userId, "zmienić roli");
        requireExists(userId);

        userRepository.setRole(userId, role);
        LOG.info("Admin " + currentUserId + " zmienił rolę użytkownika " + userId + " na " + role);
        return UserDto.from(findById(userId));
    }

    public void delete(UUID currentUserId, UUID userId) {
        accessGuard.requireAdmin(currentUserId);
        requireNotSelf(currentUserId, userId, "usunąć");
        requireExists(userId);

        List<String> photos = listingRepository.findAllByAuthorId(userId).stream()
                .map(Listing::photo)
                .filter(Objects::nonNull)
                .toList();

        userRepository.delete(userId);
        photos.forEach(photoService::deleteIfUnused);
        LOG.info("Admin " + currentUserId + " usunął użytkownika " + userId);
    }

    private static void requireNotSelf(UUID currentUserId, UUID userId, String action) {
        if (currentUserId.equals(userId)) {
            throw new ForbiddenException("Nie możesz " + action + " własnego konta");
        }
    }

    private void requireExists(UUID userId) {
        findById(userId);
    }

    private User findById(UUID userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new NotFoundException("Nie ma użytkownika o id " + userId));
    }
}