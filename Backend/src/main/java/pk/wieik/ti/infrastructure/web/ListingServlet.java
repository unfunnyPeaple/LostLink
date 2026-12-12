package pk.wieik.ti.infrastructure.web;

import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import pk.wieik.ti.application.ListingService;
import pk.wieik.ti.application.command.CreateListingParams;
import pk.wieik.ti.application.command.UpdateListingParams;
import pk.wieik.ti.application.dto.ListingDto;
import pk.wieik.ti.domain.model.listing.ListingStatus;
import pk.wieik.ti.domain.model.listing.ListingType;

import java.io.IOException;
import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class ListingServlet extends ApiServlet {
    private final ListingService listingService;
    private final BearerAuth auth;

    private static final Pattern ID_PATH = Pattern.compile(
            "^/([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})$");

    private record AddListingRequest(
            ListingType type,
            String category,
            String title,
            String location,
            String date,
            String description,
            String photo,
            Double latitude,
            Double longitude,
            String contact
    ) {}
    private record UpdateListingRequest(
            UUID id,
            ListingType type,
            ListingStatus status,
            String category,
            String title,
            String location,
            String date,
            String description,
            String photo,
            Double latitude,
            Double longitude,
            Boolean removeLocation,
            String contact
    ) {}
    private record DeleteListingRequest(UUID id) {};

    private record HideListingRequest(UUID id, Boolean hidden) {}

    public ListingServlet(ListingService listingService, BearerAuth auth) {
        this.listingService = listingService;
        this.auth = auth;
    }

    @Override
    protected void doGet(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        String path = route(req);

        Matcher idMatch = ID_PATH.matcher(path);
        if (idMatch.matches()) {
            getListingDetails(req, resp, UUID.fromString(idMatch.group(1)));
            return;
        }

        switch (path) {
            case "/" -> getAllListings(req, resp);
            case "/my" -> getAllUserListings(req, resp);
            case "/hidden" -> getHiddenListings(req, resp);
            default -> throw unknownEndpoint(req);
        }
    }

    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        switch (route(req)) {
            case "/add" -> addListing(req, resp);
            case "/hide" -> hideListing(req, resp);
            default -> throw unknownEndpoint(req);
        }
    }

    @Override
    protected void doPut(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        switch (route(req)) {
            case "/update" -> updateListing(req, resp);
            default -> throw unknownEndpoint(req);
        }
    }

    @Override
    protected void doDelete(HttpServletRequest req, HttpServletResponse resp) throws ServletException, IOException {
        switch (route(req)) {
            case "/delete" -> deleteListing(req, resp);
            default -> throw unknownEndpoint(req);
        }
    }

    private void deleteListing(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        DeleteListingRequest requestId = body(req, DeleteListingRequest.class);

        UUID listingId = listingService.deleteListing(
                required(requestId.id(), "id"),
                auth.requireUserId(req)
        );

        ok(resp, listingId);
    }

    private void addListing(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        AddListingRequest request = body(req, AddListingRequest.class);
        UUID userId = auth.requireUserId(req);

        created(resp, listingService.addListing(toCreateListingParams(request, userId)));
    }

    private void updateListing(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UpdateListingRequest request = body(req, UpdateListingRequest.class);
        validateUpdateRequest(request);
        UUID userId = auth.requireUserId(req);
        var updatedListing = listingService.updateListing(
                request.id(),
                userId,
                toUpdateListingParams(request)
        );
        ok(resp, updatedListing);
    }

    // No authenticaition needed
    private void getAllListings(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        ok(resp, listingService.findAll());
    }

    private void getAllUserListings(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID userId = auth.requireUserId(req);
        ok(resp, listingService.findAllByAuthorId(userId));
    }

    // details - contact only for logged users
    private void getListingDetails(HttpServletRequest req, HttpServletResponse resp, UUID listingId) throws IOException {


        UUID viewerId = auth.optionalUserId(req).orElse(null);
        ok(resp, listingService.getDetails(listingId, viewerId));
    }

    // Helpers
    private CreateListingParams toCreateListingParams(AddListingRequest request, UUID userID) {
        Instant date;
        try {
            date = Instant.parse(required(request.date(), "date"));
        } catch (DateTimeParseException e) {
            throw HttpError.badRequest("Nieprawidłowa data; oczekiwany format ISO-8601");
        }

        return new CreateListingParams(
                required(request.type(), "type"),
                required(request.category(), "category"),
                required(request.title(), "title"),
                required(request.location(), "location"),
                date,
                required(request.description(), "description"),
                required(userID, "authorId"),
                request.photo(),
                request.latitude(),
                request.longitude(),
                request.contact()
        );
    }

    private UpdateListingParams toUpdateListingParams(UpdateListingRequest request) {
        Instant date = null;
        if (request.date() != null) {
            try {
                date = Instant.parse(request.date());
            } catch (DateTimeParseException e) {
                throw HttpError.badRequest("Nieprawidłowa data; oczekiwany format ISO-8601");
            }
        }

        return new UpdateListingParams(
                request.type(),
                request.status(),
                request.category(),
                request.title(),
                request.location(),
                date,
                request.description(),
                request.photo(),
                request.latitude(),
                request.longitude(),
                Boolean.TRUE.equals(request.removeLocation()),
                request.contact()
        );
    }

    private void validateUpdateRequest(UpdateListingRequest request) {
        if (request.id() == null) {
            throw HttpError.badRequest("Wymagane pole: id");
        }
        if (request.type() == null
                && request.status() == null
                && request.category() == null
                && request.title() == null
                && request.location() == null
                && request.date() == null
                && request.description() == null
                && request.photo() == null
                && request.latitude() == null
                && request.longitude() == null
                && request.removeLocation() == null
                && request.contact() == null) {
            throw HttpError.badRequest("Podaj co najmniej jedno pole do zmiany");
        }
    }

    /** GET /api/listings/hidden (admin) */
    private void getHiddenListings(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);

        List<ListingDto> listings = listingService.findAllHidden(currentUserId);

        ok(resp, listings);
    }

    /** POST /api/listings/hide (admin) */
    private void hideListing(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        UUID currentUserId = auth.requireUserId(req);
        HideListingRequest body = body(req, HideListingRequest.class);
        UUID listingId = required(body.id(), "id");
        boolean hidden = required(body.hidden(), "hidden");

        ListingDto listing = listingService.setHidden(currentUserId, listingId, hidden);

        ok(resp, listing);
    }
}