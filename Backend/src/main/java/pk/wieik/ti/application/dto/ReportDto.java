package pk.wieik.ti.application.dto;

import pk.wieik.ti.domain.model.listing.Listing;
import pk.wieik.ti.domain.model.report.Report;
import pk.wieik.ti.domain.model.report.ReportReason;
import pk.wieik.ti.domain.model.report.ReportStatus;

import java.time.Instant;
import java.util.UUID;

public record ReportDto(
        UUID id,
        UUID listingId,
        String listingTitle,
        boolean listingHidden,
        UUID listingAuthorId,
        String listingAuthorName,
        UUID reporterId,
        String reporterName,
        ReportReason reason,
        String comment,
        ReportStatus status,
        UUID handledBy,
        Instant handledAt,
        String adminNote,
        Instant createdAt
) {
    public static ReportDto from(Report report, Listing listing, String listingAuthorName, String reporterName) {
        return new ReportDto(
                report.id(),
                report.listingId(),
                listing == null ? null : listing.title(),
                listing != null && listing.hiddenByAdmin(),
                listing == null ? null : listing.authorId(),
                listingAuthorName,
                report.reporterId(),
                reporterName,
                report.reason(),
                report.comment(),
                report.status(),
                report.handledBy(),
                report.handledAt(),
                report.adminNote(),
                report.createdAt()
        );
    }
}