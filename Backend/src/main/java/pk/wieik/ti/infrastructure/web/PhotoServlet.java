package pk.wieik.ti.infrastructure.web;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import pk.wieik.ti.application.PhotoService;
import pk.wieik.ti.application.dto.PhotoDto;
import pk.wieik.ti.application.dto.PhotoFileDto;

import java.io.IOException;
import java.util.Locale;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class PhotoServlet extends ApiServlet {

    private static final Pattern FILE_PATH = Pattern.compile("^/([^/]+)$");

    private final PhotoService photoService;
    private final BearerAuth auth;

    public PhotoServlet(PhotoService photoService, BearerAuth auth) {
        this.photoService = photoService;
        this.auth = auth;
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        switch (route(req)) {
            case "/" -> upload(req, resp);
            default -> throw unknownEndpoint(req);
        }
    }

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        Matcher fileMatch = FILE_PATH.matcher(route(req));
        if (fileMatch.matches()) {
            download(resp, fileMatch.group(1));
            return;
        }
        throw unknownEndpoint(req);
    }

    private void upload(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);
        byte[] content = req.getInputStream().readNBytes(PhotoService.MAX_BYTES + 1);

        PhotoDto photo = photoService.upload(currentUserId, content, mediaType(req));

        created(resp, photo);
    }

    private void download(HttpServletResponse resp, String fileName) throws IOException {
        PhotoFileDto photo = photoService.download(fileName);

        resp.setContentType(photo.contentType());
        resp.setContentLength(photo.content().length);
        resp.setHeader("Cache-Control", "public, max-age=31536000, immutable");
        resp.setHeader("X-Content-Type-Options", "nosniff");
        resp.getOutputStream().write(photo.content());
    }

    private static String mediaType(HttpServletRequest req) {
        String header = req.getContentType();
        return header == null ? null : header.split(";")[0].trim().toLowerCase(Locale.ROOT);
    }
}