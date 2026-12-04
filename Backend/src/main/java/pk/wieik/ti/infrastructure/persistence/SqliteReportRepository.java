package pk.wieik.ti.infrastructure.persistence;

import pk.wieik.ti.domain.model.report.Report;
import pk.wieik.ti.domain.model.report.ReportReason;
import pk.wieik.ti.domain.model.report.ReportStatus;
import pk.wieik.ti.domain.port.ReportRepository;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public class SqliteReportRepository implements ReportRepository {

    private static final String COLUMNS =
            "id, listing_id, reporter_id, reason, comment, status, handled_by, handled_at, admin_note, created_at";

    private final Jdbc jdbc;

    public SqliteReportRepository(Jdbc jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public List<Report> findAll() {
        return jdbc.query("SELECT " + COLUMNS + " FROM abuse_reports ORDER BY created_at DESC", this::map);
    }

    @Override
    public List<Report> findAllByStatus(ReportStatus status) {
        return jdbc.query("SELECT " + COLUMNS + " FROM abuse_reports WHERE status = ? ORDER BY created_at DESC",
                this::map, status.name());
    }

    @Override
    public Optional<Report> findById(UUID id) {
        return jdbc.queryOne("SELECT " + COLUMNS + " FROM abuse_reports WHERE id = ?", this::map, id.toString());
    }

    @Override
    public boolean existsByListingAndReporter(UUID listingId, UUID reporterId) {
        return jdbc.queryOne("SELECT 1 FROM abuse_reports WHERE listing_id = ? AND reporter_id = ?",
                rs -> true, listingId.toString(), reporterId.toString()).isPresent();
    }

    @Override
    public void save(Report report) {
        jdbc.update("INSERT INTO abuse_reports (" + COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                report.id().toString(),
                report.listingId().toString(),
                report.reporterId().toString(),
                report.reason().name(),
                report.comment(),
                report.status().name(),
                report.handledBy() == null ? null : report.handledBy().toString(),
                report.handledAt() == null ? null : report.handledAt().toString(),
                report.adminNote(),
                report.createdAt().toString());
    }

    @Override
    public void update(Report report) {
        jdbc.update("UPDATE abuse_reports SET status = ?, handled_by = ?, handled_at = ?, admin_note = ? WHERE id = ?",
                report.status().name(),
                report.handledBy() == null ? null : report.handledBy().toString(),
                report.handledAt() == null ? null : report.handledAt().toString(),
                report.adminNote(),
                report.id().toString());
    }

    private Report map(ResultSet rs) throws SQLException {
        String handledBy = rs.getString("handled_by");
        String handledAt = rs.getString("handled_at");
        return new Report(
                UUID.fromString(rs.getString("id")),
                UUID.fromString(rs.getString("listing_id")),
                UUID.fromString(rs.getString("reporter_id")),
                ReportReason.valueOf(rs.getString("reason")),
                rs.getString("comment"),
                ReportStatus.valueOf(rs.getString("status")),
                handledBy == null ? null : UUID.fromString(handledBy),
                handledAt == null ? null : Instant.parse(handledAt),
                rs.getString("admin_note"),
                Instant.parse(rs.getString("created_at"))
        );
    }
}