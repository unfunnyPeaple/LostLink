package pk.wieik.ti.application;

import pk.wieik.ti.application.command.CreateListingParams;
import pk.wieik.ti.application.command.UpdateListingParams;
import pk.wieik.ti.application.dto.ListingDto;
import pk.wieik.ti.domain.exception.ForbiddenException;
import pk.wieik.ti.domain.exception.NotFoundException;
import pk.wieik.ti.domain.exception.ValidationException;
import pk.wieik.ti.domain.model.listing.Listing;
import pk.wieik.ti.domain.model.listing.ListingStatus;
import pk.wieik.ti.domain.port.ListingRepository;


import java.util.List;
import java.util.UUID;
import java.util.regex.Pattern;

public class ListingService {

    private static final Pattern PHOTO_URL =
            Pattern.compile("^/api/photos/[0-9a-f-]{36}\\.(jpg|png|webp)$");

    private final ListingRepository listingRepository;

    public ListingService(ListingRepository listingRepository) {
        this.listingRepository = listingRepository;
    }

    public List<ListingDto> findAllByAuthorId(UUID authorId) {
        return listingRepository.findAllByAuthorId(authorId).stream().map(ListingDto::toListingDto).toList();
    }

    public ListingDto addListing(CreateListingParams listingParams) {
        validateCoordinates(listingParams.latitude(), listingParams.longitude());

        Listing listing = new Listing(
                UUID.randomUUID(),
                listingParams.type(),
                ListingStatus.ACTIVE,
                listingParams.category(),
                listingParams.title(),
                listingParams.location(),
                listingParams.date(),
                listingParams.description(),
                listingParams.authorId(),
                listingParams.photo(),
                listingParams.latitude(),
                listingParams.longitude()
        );
        listingRepository.save(listing);

        return ListingDto.toListingDto(listing);
    }

    public ListingDto updateListing(UUID listingId, UUID userId, UpdateListingParams params) {
        Listing existingListing = requireOwnership(listingId, userId);

        String photo = params.photo() != null ? normalizePhoto(params.photo()) : existingListing.photo();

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
                params.category() != null ? params.category() : existingListing.category(),
                params.title() != null ? params.title() : existingListing.title(),
                params.location() != null ? params.location() : existingListing.location(),
                params.date() != null ? params.date() : existingListing.date(),
                params.description() != null ? params.description() : existingListing.description(),
                existingListing.authorId(),
                photo,
                latitude,
                longitude
        );

        if (!listingRepository.update(updatedListing)) {
            throw new NotFoundException("Nie ma listingu o podanym id");
        }

        return ListingDto.toListingDto(updatedListing);
    }

    public UUID deleteListing(UUID listingId, UUID userId) {
        requireOwnership(listingId, userId);
        if (!listingRepository.delete(listingId)) {
            throw new NotFoundException("Nie ma listingu o podanym id");
        }

        return listingId;
    }

    public List<ListingDto> findAll() {
        return listingRepository.findAll();
    }


    private Listing requireOwnership(UUID listingId, UUID userId) {
        Listing listing = listingRepository.findByListingId(listingId).orElseThrow(
                () -> new NotFoundException("Nie ma listingu o podanym id")
        );

        if (!listing.authorId().equals(userId)) {
            throw new ForbiddenException("Użytkownik nie posiada takiego listingu");
        }
        return listing;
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

}
