package pk.wieik.ti.infrastructure.web;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import pk.wieik.ti.application.ReportService;
import pk.wieik.ti.application.dto.ReportDto;
import pk.wieik.ti.domain.model.report.ReportReason;
import pk.wieik.ti.domain.model.report.ReportStatus;

import java.io.IOException;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

public class ReportServlet extends ApiServlet {

    public record CreateReportRequest(UUID listingId, ReportReason reason, String comment) {}
    public record ResolveReportRequest(UUID id, String adminNote) {}

    private final BearerAuth auth;
    private final ReportService reportService;

    public ReportServlet(BearerAuth auth, ReportService reportService) {
        this.auth = auth;
        this.reportService = reportService;
    }

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        switch (route(req)) {
            case "/" -> listReports(req, resp);
            default  -> throw unknownEndpoint(req);
        }
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        switch (route(req)) {
            case "/create" -> create(req, resp);
            case "/accept" -> accept(req, resp);
            case "/reject" -> reject(req, resp);
            default        -> throw unknownEndpoint(req);
        }
    }

    /** GET /api/reports?status=PENDING (admin, status opcjonalny) */
    private void listReports(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);
        ReportStatus status = statusParam(req);

        List<ReportDto> reports = reportService.findAll(currentUserId, status);

        ok(resp, reports);
    }

    /** POST /api/reports/create */
    private void create(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);
        CreateReportRequest body = body(req, CreateReportRequest.class);
        UUID listingId = required(body.listingId(), "listingId");
        ReportReason reason = required(body.reason(), "reason");

        ReportDto report = reportService.create(currentUserId, listingId, reason, body.comment());

        created(resp, report);
    }

    /** POST /api/reports/accept (admin) */
    private void accept(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);
        ResolveReportRequest body = body(req, ResolveReportRequest.class);
        UUID reportId = required(body.id(), "id");

        ReportDto report = reportService.accept(currentUserId, reportId, body.adminNote());

        ok(resp, report);
    }

    /** POST /api/reports/reject (admin) */
    private void reject(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);
        ResolveReportRequest body = body(req, ResolveReportRequest.class);
        UUID reportId = required(body.id(), "id");

        ReportDto report = reportService.reject(currentUserId, reportId, body.adminNote());

        ok(resp, report);
    }

    /** Filtr ?status=... z adresu; brak = wszystkie zgłoszenia. */
    private static ReportStatus statusParam(HttpServletRequest req) {
        String value = req.getParameter("status");
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return ReportStatus.valueOf(value.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException e) {
            throw HttpError.badRequest("Nieznany status: " + value);
        }
    }
}