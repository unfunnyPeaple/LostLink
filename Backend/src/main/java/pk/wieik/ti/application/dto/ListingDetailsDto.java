package pk.wieik.ti.application.dto;

import pk.wieik.ti.domain.model.listing.ListingCategory;
import pk.wieik.ti.domain.model.listing.ListingStatus;
import pk.wieik.ti.domain.model.listing.ListingType;

import java.time.Instant;
import java.util.UUID;

public record ListingDetailsDto(
        UUID id,
        ListingType type,
        ListingStatus status,
        ListingCategory category,
        String title,
        String location,
        Instant date,
        Instant createdAt,
        Instant updatedAt,
        String description,
        String photo,
        Double latitude,
        Double longitude,
        String contact,
        String authorName,
        Instant authorSince,
        boolean mine
) {}