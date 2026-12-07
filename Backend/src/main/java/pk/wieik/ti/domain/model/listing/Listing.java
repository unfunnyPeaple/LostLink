package pk.wieik.ti.domain.model.listing;

import java.time.Instant;
import java.util.UUID;

public record Listing(
        UUID id,
        ListingType type,
        ListingStatus status,
        String category,
        String title,
        String location,
        Instant date,
        String description,
        UUID authorId,
        String photo,
        Double latitude,
        Double longitude,
        String contact,
        Instant createdAt,
        Instant updatedAt,
        boolean hiddenByAdmin
) {}
