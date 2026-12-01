package pk.wieik.ti.infrastructure.web;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import pk.wieik.ti.infrastructure.storage.PhotoStorage;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Locale;

public class PhotoServlet extends ApiServlet {

    public record UploadResponse(String url) {}

    private final PhotoStorage storage;
    private final BearerAuth auth;

    public PhotoServlet(PhotoStorage storage, BearerAuth auth) {
        this.storage = storage;
        this.auth = auth;
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        if (!route(req).equals("/")) throw unknownEndpoint(req);
        auth.requireUserId(req);

        String contentType = req.getContentType() == null
                ? null
                : req.getContentType().split(";")[0].trim().toLowerCase(Locale.ROOT);

        String name = storage.save(req.getInputStream(), contentType);

        created(resp, new UploadResponse("/api/photos/" + name));
    }

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        String name = route(req).substring(1);
        Path file = storage.find(name).orElseThrow(() -> HttpError.notFound("Nie ma takiego zdjęcia"));

        resp.setContentType(storage.contentTypeOf(file));
        resp.setContentLengthLong(Files.size(file));
        resp.setHeader("Cache-Control", "public, max-age=31536000, immutable");
        resp.setHeader("X-Content-Type-Options", "nosniff");
        Files.copy(file, resp.getOutputStream());
    }

}