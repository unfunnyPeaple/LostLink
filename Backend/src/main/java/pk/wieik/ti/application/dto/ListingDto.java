package pk.wieik.ti.application.dto;

import pk.wieik.ti.domain.model.listing.Listing;
import pk.wieik.ti.domain.model.listing.ListingStatus;
import pk.wieik.ti.domain.model.listing.ListingType;

import java.time.Instant;
import java.util.UUID;

public record ListingDto(
    UUID id,
    ListingType type,
    ListingStatus status,
    String category,
    String title,
    String location,
    Instant date,
    String description,
    String photo,
    Double latitude,
    Double longitude,
    String displayName,
    boolean hiddenByAdmin
) {
    public static ListingDto toListingDto(Listing listing) {
        return toListingDto(listing, null);
    }

    public static ListingDto toListingDto(Listing listing, String displayName) {
        return new ListingDto(
                listing.id(),
                listing.type(),
                listing.status(),
                listing.category(),
                listing.title(),
                listing.location(),
                listing.date(),
                listing.description(),
                listing.photo(),
                listing.latitude(),
                listing.longitude(),
                displayName,
                listing.hiddenByAdmin()
        );
    }
}
