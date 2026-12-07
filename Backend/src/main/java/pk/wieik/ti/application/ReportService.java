package pk.wieik.ti.application;

import pk.wieik.ti.application.dto.ReportDto;
import pk.wieik.ti.domain.exception.ConflictException;
import pk.wieik.ti.domain.exception.ForbiddenException;
import pk.wieik.ti.domain.exception.NotFoundException;
import pk.wieik.ti.domain.exception.ValidationException;
import pk.wieik.ti.domain.model.User;
import pk.wieik.ti.domain.model.listing.Listing;
import pk.wieik.ti.domain.model.report.Report;
import pk.wieik.ti.domain.model.report.ReportReason;
import pk.wieik.ti.domain.model.report.ReportStatus;
import pk.wieik.ti.domain.port.ListingRepository;
import pk.wieik.ti.domain.port.ReportRepository;
import pk.wieik.ti.domain.port.UserRepository;

import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.logging.Logger;

public class ReportService {

    private static final Logger LOG = Logger.getLogger(ReportService.class.getName());
    private static final int MAX_COMMENT = 500;
    private static final int MAX_ADMIN_NOTE = 500;

    private final ReportRepository reportRepository;
    private final ListingRepository listingRepository;
    private final UserRepository userRepository;
    private final AccessGuard accessGuard;

    public ReportService(ReportRepository reportRepository, ListingRepository listingRepository,
                         UserRepository userRepository, AccessGuard accessGuard) {
        this.reportRepository = reportRepository;
        this.listingRepository = listingRepository;
        this.userRepository = userRepository;
        this.accessGuard = accessGuard;
    }

    public ReportDto create(UUID reporterId, UUID listingId, ReportReason reason, String comment) {
        accessGuard.requireActiveUser(reporterId);
        Listing listing = listingRepository.findByListingId(listingId)
                .filter(found -> !found.hiddenByAdmin())
                .orElseThrow(() -> new NotFoundException("Nie ma ogłoszenia o podanym id"));
        if (listing.authorId().equals(reporterId)) {
            throw new ForbiddenException("Nie możesz zgłosić własnego ogłoszenia");
        }
        if (reportRepository.existsByListingAndReporter(listingId, reporterId)) {
            throw new ConflictException("To ogłoszenie zostało już przez Ciebie zgłoszone");
        }
        String trimmedComment = optionalText(comment, MAX_COMMENT, "Komentarz");
        if (reason == ReportReason.OTHER && trimmedComment == null) {
            throw new ValidationException("Przy powodzie OTHER opisz problem w komentarzu");
        }

        Report report = new Report(UUID.randomUUID(), listingId, reporterId, reason, trimmedComment,
                ReportStatus.PENDING, null, null, null, Instant.now());
        reportRepository.save(report);
        LOG.info("Użytkownik " + reporterId + " zgłosił ogłoszenie " + listingId + " (" + reason + ")");
        return toDto(report);
    }

    public List<ReportDto> findAll(UUID currentUserId, ReportStatus status) {
        accessGuard.requireAdmin(currentUserId);
        List<Report> reports = status == null
                ? reportRepository.findAll()
                : reportRepository.findAllByStatus(status);
        return reports.stream().map(this::toDto).toList();
    }

    /** Przyjęcie zgłoszenia = ogłoszenie zostaje ukryte. */
    public ReportDto accept(UUID currentUserId, UUID reportId, String adminNote) {
        Report report = resolve(currentUserId, reportId, ReportStatus.ACCEPTED, adminNote);
        listingRepository.setHidden(report.listingId(), true);
        return toDto(report);
    }

    public ReportDto reject(UUID currentUserId, UUID reportId, String adminNote) {
        Report report = resolve(currentUserId, reportId, ReportStatus.REJECTED, adminNote);
        return toDto(report);
    }

    private Report resolve(UUID adminId, UUID reportId, ReportStatus status, String adminNote) {
        accessGuard.requireAdmin(adminId);
        Report report = reportRepository.findById(reportId)
                .orElseThrow(() -> new NotFoundException("Nie ma zgłoszenia o podanym id"));
        if (report.status() != ReportStatus.PENDING) {
            throw new ConflictException("Zgłoszenie zostało już rozpatrzone");
        }

        Report resolved = new Report(report.id(), report.listingId(), report.reporterId(), report.reason(),
                report.comment(), status, adminId, Instant.now(),
                optionalText(adminNote, MAX_ADMIN_NOTE, "Notatka"), report.createdAt());
        reportRepository.update(resolved);
        LOG.info("Admin " + adminId + (status == ReportStatus.ACCEPTED ? " przyjął" : " odrzucił")
                + " zgłoszenie " + reportId);
        return resolved;
    }

    private ReportDto toDto(Report report) {
        Listing listing = listingRepository.findByListingId(report.listingId()).orElse(null);
        String listingAuthorName = listing == null ? null : displayNameOf(listing.authorId());

        String reporterName = displayNameOf(report.reporterId());
        return ReportDto.from(report, listing, listingAuthorName, reporterName);
    }

    private static String optionalText(String value, int maxLength, String fieldLabel) {
        if (value == null || value.isBlank()) {
            return null;
        }
        String trimmed = value.trim();
        if (trimmed.length() > maxLength) {
            throw new ValidationException("Pole „" + fieldLabel + "” może mieć maksymalnie " + maxLength + " znaków");
        }
        return trimmed;
    }

    private String displayNameOf(UUID userId) {
        return userRepository.findById(userId).map(User::displayName).orElse(null);
    }
}