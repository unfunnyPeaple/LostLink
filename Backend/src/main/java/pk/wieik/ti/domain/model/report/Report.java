package pk.wieik.ti.domain.model.report;

import java.time.Instant;
import java.util.UUID;

public record Report(
        UUID id,
        UUID listingId,
        UUID reporterId,
        ReportReason reason,
        String comment,
        ReportStatus status,
        UUID handledBy,
        Instant handledAt,
        String adminNote,
        Instant createdAt
) {}