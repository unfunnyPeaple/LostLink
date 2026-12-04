package pk.wieik.ti.infrastructure.persistence;

import pk.wieik.ti.application.dto.ListingDto;
import pk.wieik.ti.domain.model.listing.Listing;
import pk.wieik.ti.domain.model.listing.ListingStatus;
import pk.wieik.ti.domain.model.listing.ListingType;
import pk.wieik.ti.domain.port.ListingRepository;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;

public class SQliteListingRepository implements ListingRepository {
    private static final String TABLE_NAME = "listings";
    private static final String COLUMNS =
            "id, type, status, category, title, location, date, description, author_id, photo, latitude, longitude, contact, created_at, updated_at, hidden_by_admin";

    private final Jdbc jdbc;

    public SQliteListingRepository(Jdbc jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public List<Listing> findAllByAuthorId(UUID authorId) {
        return jdbc.query(
                "SELECT " + COLUMNS + " FROM " + TABLE_NAME + " WHERE author_id = ?",
                this::map,
                authorId.toString()
        );
    }

    @Override
    public void save(Listing listing) {
        jdbc.update(
                "INSERT INTO " + TABLE_NAME + " (" + COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                listing.id().toString(),
                listing.type().name(),
                listing.status().name(),
                listing.category(),
                listing.title(),
                listing.location(),
                listing.date().toString(),
                listing.description(),
                listing.authorId().toString(),
                listing.photo(),
                listing.latitude(),
                listing.longitude(),
                listing.contact(),
                listing.createdAt().toString(),
                listing.updatedAt().toString(),
                listing.hiddenByAdmin() ? 1 : 0
        );
    }

    @Override
    public boolean update(Listing listing) {
        int updatedRows = jdbc.update(
                "UPDATE " + TABLE_NAME + " SET type = ?, status = ?, category = ?, title = ?, "
                        + "location = ?, date = ?, description = ?, author_id = ?, photo = ?, "
                        + "latitude = ?, longitude = ?, contact = ?, updated_at = ? WHERE id = ?",
                listing.type().name(),
                listing.status().name(),
                listing.category(),
                listing.title(),
                listing.location(),
                listing.date().toString(),
                listing.description(),
                listing.authorId().toString(),
                listing.photo(),
                listing.latitude(),
                listing.longitude(),
                listing.contact(),
                listing.updatedAt().toString(),
                listing.id().toString()
        );
        return updatedRows == 1;
    }

    @Override
    public boolean delete(UUID listingId) {
        int updatedRows = jdbc.update("DELETE FROM " + TABLE_NAME + " WHERE id = ?", listingId.toString());
        return updatedRows == 1;
    }

    @Override
    public Optional<Listing> findByListingId(UUID listingId) {
        return jdbc.queryOne(
                "SELECT " + COLUMNS + " FROM " + TABLE_NAME + " WHERE id = ?",
                this::map,
                listingId.toString()
        );
    }

    @Override
    public List<Listing> findAll() {
        return jdbc.query("SELECT " + COLUMNS + " FROM " + TABLE_NAME + " WHERE hidden_by_admin = 0", this::map);
    }

    @Override
    public List<Listing> findAllHidden() {
        return jdbc.query("SELECT " + COLUMNS + " FROM " + TABLE_NAME + " WHERE hidden_by_admin = 1", this::map);
    }

    @Override
    public boolean setHidden(UUID listingId, boolean hidden) {
        int updatedRows = jdbc.update("UPDATE " + TABLE_NAME + " SET hidden_by_admin = ? WHERE id = ?",
                hidden ? 1 : 0, listingId.toString());
        return updatedRows == 1;
    }

    private Listing map(ResultSet rs) throws SQLException {
        return new Listing(
                UUID.fromString(rs.getString("id")),
                ListingType.valueOf(rs.getString("type")),
                ListingStatus.valueOf(rs.getString("status")),
                rs.getString("category"),
                rs.getString("title"),
                rs.getString("location"),
                Instant.parse(rs.getString("date")),
                rs.getString("description"),
                UUID.fromString(rs.getString("author_id")),
                rs.getString("photo"),
                nullableDouble(rs, "latitude"),
                nullableDouble(rs, "longitude"),
                rs.getString("contact"),
                Instant.parse(rs.getString("created_at")),
                Instant.parse(rs.getString("updated_at")),
                rs.getInt("hidden_by_admin") == 1
        );
    }

    private static Double nullableDouble(ResultSet rs, String column) throws SQLException {
        double value = rs.getDouble(column);
        return rs.wasNull() ? null : value;
    }

    @Override
    public boolean isPhotoUsed(String photoUrl) {
        return jdbc.queryOne("SELECT 1 FROM " + TABLE_NAME + " WHERE photo = ? LIMIT 1", rs -> true, photoUrl)
                .isPresent();
    }

    @Override
    public Map<UUID, Integer> countByAuthor() {
        return jdbc.query(
                "SELECT author_id, COUNT(*) AS listing_count FROM " + TABLE_NAME + " GROUP BY author_id",
                rs -> Map.entry(UUID.fromString(rs.getString("author_id")), rs.getInt("listing_count"))
        ).stream().collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }
}
