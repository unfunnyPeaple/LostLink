package pk.wieik.ti.domain.port;

import pk.wieik.ti.domain.model.report.Report;
import pk.wieik.ti.domain.model.report.ReportStatus;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ReportRepository {
    List<Report> findAll();
    List<Report> findAllByStatus(ReportStatus status);
    Optional<Report> findById(UUID id);
    boolean existsByListingAndReporter(UUID listingId, UUID reporterId);

    void save(Report report);
    void update(Report report);
}