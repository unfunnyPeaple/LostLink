package pk.wieik.ti.infrastructure.web;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import pk.wieik.ti.application.CategoryService;
import pk.wieik.ti.application.dto.CategoryDto;

import java.io.IOException;
import java.util.List;
import java.util.UUID;

public class CategoryServlet extends ApiServlet {

    public record CategoryRequest(String code, String name) {}
    public record CodeRequest(String code) {}

    private final BearerAuth auth;
    private final CategoryService categoryService;

    public CategoryServlet(BearerAuth auth, CategoryService categoryService) {
        this.auth = auth;
        this.categoryService = categoryService;
    }

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        switch (route(req)) {
            case "/" -> listCategories(resp);
            default  -> throw unknownEndpoint(req);
        }
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        switch (route(req)) {
            case "/create" -> create(req, resp);
            case "/rename" -> rename(req, resp);
            default        -> throw unknownEndpoint(req);
        }
    }

    @Override
    protected void doDelete(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        switch (route(req)) {
            case "/delete" -> delete(req, resp);
            default        -> throw unknownEndpoint(req);
        }
    }

    /** GET /api/categories (publiczne) */
    private void listCategories(HttpServletResponse resp) throws IOException {
        List<CategoryDto> categories = categoryService.findAll();

        ok(resp, categories);
    }

    /** POST /api/categories/create (admin) */
    private void create(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);
        CategoryRequest body = body(req, CategoryRequest.class);
        String code = required(body.code(), "code");
        String name = required(body.name(), "name");

        CategoryDto category = categoryService.create(currentUserId, code, name);

        created(resp, category);
    }

    /** POST /api/categories/rename (admin) */
    private void rename(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);
        CategoryRequest body = body(req, CategoryRequest.class);
        String code = required(body.code(), "code");
        String name = required(body.name(), "name");

        CategoryDto category = categoryService.rename(currentUserId, code, name);

        ok(resp, category);
    }

    /** DELETE /api/categories/delete (admin) */
    private void delete(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);
        CodeRequest body = body(req, CodeRequest.class);
        String code = required(body.code(), "code");

        categoryService.delete(currentUserId, code);

        noContent(resp);
    }
}