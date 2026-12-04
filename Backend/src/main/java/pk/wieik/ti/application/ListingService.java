package pk.wieik.ti.application;

import pk.wieik.ti.application.command.CreateListingParams;
import pk.wieik.ti.application.command.UpdateListingParams;
import pk.wieik.ti.application.dto.ListingDto;
import pk.wieik.ti.application.dto.ListingDetailsDto;
import pk.wieik.ti.domain.exception.ForbiddenException;
import pk.wieik.ti.domain.exception.NotFoundException;
import pk.wieik.ti.domain.exception.ValidationException;
import pk.wieik.ti.domain.model.UserRole;
import pk.wieik.ti.domain.model.listing.Listing;
import pk.wieik.ti.domain.model.listing.ListingStatus;
import pk.wieik.ti.domain.model.User;
import pk.wieik.ti.domain.port.CategoryRepository;
import pk.wieik.ti.domain.port.ListingRepository;
import pk.wieik.ti.domain.port.UserRepository;
import java.time.Instant;
import java.time.Duration;


import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.logging.Logger;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

public class ListingService {

    private static final Logger LOG = Logger.getLogger(ListingService.class.getName());

    private static final Pattern PHOTO_URL =
            Pattern.compile("^/api/photos/[0-9a-f-]{36}\\.(jpg|png|webp)$");

    private static final int MAX_TITLE = 120;
    private static final int MAX_LOCATION = 200;
    private static final int MAX_DESCRIPTION = 2000;
    private static final int MAX_CONTACT = 300;
    private static final Duration CLOCK_TOLERANCE = Duration.ofMinutes(5);

    private final ListingRepository listingRepository;
    private final UserRepository userRepository;
    private final CategoryRepository categoryRepository;
    private final PhotoService photoService;
    private final AccessGuard accessGuard;

    public ListingService(ListingRepository listingRepository, UserRepository userRepository, CategoryRepository categoryRepository, PhotoService photoService, AccessGuard accessGuard) {
        this.listingRepository = listingRepository;
        this.userRepository = userRepository;
        this.categoryRepository = categoryRepository;
        this.photoService = photoService;
        this.accessGuard = accessGuard;
    }

    public List<ListingDto> findAllByAuthorId(UUID authorId) {
        return listingRepository.findAllByAuthorId(authorId).stream().map(ListingDto::toListingDto).toList();
    }

    public ListingDto addListing(CreateListingParams listingParams) {
        accessGuard.requireActiveUser(listingParams.authorId());
        validateCoordinates(listingParams.latitude(), listingParams.longitude());
        Instant now = Instant.now();

        Listing listing = new Listing(
                UUID.randomUUID(),
                listingParams.type(),
                ListingStatus.ACTIVE,
                requireCategory(listingParams.category()),
                requireText(listingParams.title(), MAX_TITLE, "Tytuł"),
                requireText(listingParams.location(), MAX_LOCATION, "Miejsce"),
                requirePastDate(listingParams.date()),
                requireText(listingParams.description(), MAX_DESCRIPTION, "Opis"),
                listingParams.authorId(),
                normalizePhoto(listingParams.photo()),
                listingParams.latitude(),
                listingParams.longitude(),
                requireText(listingParams.contact(), MAX_CONTACT, "Kontakt"),
                now,
                now,
                false
        );
        listingRepository.save(listing);

        return ListingDto.toListingDto(listing);
    }

    public ListingDto updateListing(UUID listingId, UUID userId, UpdateListingParams params) {
        Listing existingListing = requireOwnership(listingId, userId);

        String photo = params.photo() != null ? normalizePhoto(params.photo()) : existingListing.photo();

        String title = params.title() != null
                ? requireText(params.title(), MAX_TITLE, "Tytuł") : existingListing.title();
        String location = params.location() != null
                ? requireText(params.location(), MAX_LOCATION, "Miejsce") : existingListing.location();
        String description = params.description() != null
                ? requireText(params.description(), MAX_DESCRIPTION, "Opis") : existingListing.description();
        String contact = params.contact() != null
                ? requireText(params.contact(), MAX_CONTACT, "Kontakt") : existingListing.contact();

        Instant date = params.date() != null ? requirePastDate(params.date()) : existingListing.date();

        boolean coordinatesChanged = params.latitude() != null || params.longitude() != null;
        if (params.removeLocation() && coordinatesChanged) {
            throw new ValidationException("Nie można jednocześnie ustawić i usunąć punktu");
        }

        Double latitude = params.removeLocation() ? null
                : coordinatesChanged ? params.latitude() : existingListing.latitude();
        Double longitude = params.removeLocation() ? null
                : coordinatesChanged ? params.longitude() : existingListing.longitude();
        validateCoordinates(latitude, longitude);

        Listing updatedListing = new Listing(
                existingListing.id(),
                params.type() != null ? params.type() : existingListing.type(),
                params.status() != null ? params.status() : existingListing.status(),
                params.category() != null ? requireCategory(params.category()) : existingListing.category(),
                title,
                location,
                date,
                description,
                existingListing.authorId(),
                photo,
                latitude,
                longitude,
                contact,
                existingListing.createdAt(),
                Instant.now(),
                existingListing.hiddenByAdmin()
        );

        if (!listingRepository.update(updatedListing)) {
            throw new NotFoundException("Nie ma listingu o podanym id");
        }

        if (existingListing.photo() != null && !existingListing.photo().equals(photo)) {
            photoService.deleteIfUnused(existingListing.photo());
        }

        return ListingDto.toListingDto(updatedListing);
    }

    public UUID deleteListing(UUID listingId, UUID userId) {
        Listing listing = requireOwnerOrAdmin(listingId, userId);
        if (!listingRepository.delete(listingId)) {
            throw new NotFoundException("Nie ma listingu o podanym id");
        }
        photoService.deleteIfUnused(listing.photo());

        return listing.id();
    }

    public List<ListingDto> findAll() {
        return withAuthorNames(listingRepository.findAll());
    }

    public List<ListingDto> findAllHidden(UUID currentUserId) {
        accessGuard.requireAdmin(currentUserId);
        return withAuthorNames(listingRepository.findAllHidden());
    }

    public ListingDto setHidden(UUID currentUserId, UUID listingId, boolean hidden) {
        accessGuard.requireAdmin(currentUserId);
        requireListing(listingId);

        listingRepository.setHidden(listingId, hidden);
        LOG.info("Admin " + currentUserId + (hidden ? " ukrył" : " odkrył") + " ogłoszenie " + listingId);
        return ListingDto.toListingDto(requireListing(listingId));
    }

    public ListingDetailsDto getDetails(UUID listingId, UUID viewerId){
        Listing listing = listingRepository.findByListingId(listingId)
                .orElseThrow(() -> new NotFoundException("Nie ma ogłoszenia o podanym id"));
        if (listing.hiddenByAdmin() && !listing.authorId().equals(viewerId) && !isAdmin(viewerId)) {
            throw new NotFoundException("Nie ma ogłoszenia o podanym id");
        }
        User author = userRepository.findById(listing.authorId())
                .orElseThrow(() -> new NotFoundException("Autor ogłoszenia nie istnieje"));

        boolean loggedIn = viewerId != null;
        boolean mine = listing.authorId().equals(viewerId);

        return new ListingDetailsDto(
                listing.id(),
                listing.type(),
                listing.status(),
                listing.category(),
                listing.title(),
                listing.location(),
                listing.date(),
                listing.createdAt(),
                listing.updatedAt(),
                listing.description(),
                listing.photo(),
                listing.latitude(),
                listing.longitude(),
                loggedIn ? listing.contact() : null,
                author.displayName(),
                author.createdAt(),
                mine,
                listing.hiddenByAdmin()
        );
    }

    private Listing requireOwnership(UUID listingId, UUID userId) {
        accessGuard.requireActiveUser(userId);

        Listing listing = listingRepository.findByListingId(listingId).orElseThrow(
                () -> new NotFoundException("Nie ma listingu o podanym id")
        );

        if (!listing.authorId().equals(userId)) {
            throw new ForbiddenException("Użytkownik nie posiada takiego listingu");
        }
        return listing;
    }

    private Listing requireOwnerOrAdmin(UUID listingId, UUID userId) {
        User user = accessGuard.requireActiveUser(userId);
        Listing listing = requireListing(listingId);
        boolean owner = listing.authorId().equals(userId);
        if (!owner && user.role() != UserRole.ADMIN) {
            throw new ForbiddenException("Możesz usunąć tylko swoje ogłoszenie");
        }
        if (!owner) {
            LOG.info("Admin " + userId + " usuwa cudze ogłoszenie " + listingId);
        }
        return listing;
    }

    private Listing requireListing(UUID listingId) {
        return listingRepository.findByListingId(listingId)
                .orElseThrow(() -> new NotFoundException("Nie ma ogłoszenia o podanym id"));
    }

    private List<ListingDto> withAuthorNames(List<Listing> listings) {
        Map<UUID, String> authorNames = userRepository.findAll().stream()
                .collect(Collectors.toMap(User::id, User::displayName));
        return listings.stream()
                .map(listing -> ListingDto.toListingDto(listing, authorNames.get(listing.authorId())))
                .toList();
    }

    private boolean isAdmin(UUID userId) {
        return userId != null && userRepository.findById(userId)
                .map(user -> user.role() == UserRole.ADMIN)
                .orElse(false);
    }


    private static String normalizePhoto(String photo) {
        if (photo == null || photo.isBlank()) return null;
        if (!PHOTO_URL.matcher(photo).matches()) {
            throw new ValidationException("Nieprawidłowy adres zdjęcia");
        }
        return photo;
    }

    private static void validateCoordinates(Double latitude, Double longitude) {
        if (latitude == null && longitude == null) return;
        if (latitude == null || longitude == null) {
            throw new ValidationException("Podaj obie współrzędne albo żadnej");
        }
        if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
            throw new ValidationException("Współrzędne poza zakresem");
        }
    }

    private static String requireText(String value, int maxLength, String fieldLabel) {
        if (value == null || value.isBlank()) {
            throw new ValidationException("Pole „" + fieldLabel + "” nie może być puste");
        }
        String trimmed = value.trim();
        if (trimmed.length() > maxLength) {
            throw new ValidationException(
                    "Pole „" + fieldLabel + "” może mieć maksymalnie " + maxLength + " znaków");
        }
        return trimmed;
    }

    private String requireCategory(String code) {
        String normalizedCode = code.trim().toUpperCase(Locale.ROOT);
        if (categoryRepository.findByCode(normalizedCode).isEmpty()) {
            throw new ValidationException("Nieznana kategoria: " + code);
        }
        return normalizedCode;
    }

    private static Instant requirePastDate(Instant date) {
        if (date.isAfter(Instant.now().plus(CLOCK_TOLERANCE))) {
            throw new ValidationException("Data zgubienia lub znalezienia nie może być z przyszłości");
        }
        return date;
    }

}
