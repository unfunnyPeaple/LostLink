package pk.wieik.ti.infrastructure.persistence;

import pk.wieik.ti.domain.model.Category;
import pk.wieik.ti.domain.port.CategoryRepository;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Optional;

public class SqliteCategoryRepository implements CategoryRepository {

    private final Jdbc jdbc;

    public SqliteCategoryRepository(Jdbc jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public List<Category> findAll() {
        return jdbc.query("SELECT code, name FROM categories ORDER BY name", this::map);
    }

    @Override
    public Optional<Category> findByCode(String code) {
        return jdbc.queryOne("SELECT code, name FROM categories WHERE code = ?", this::map, code);
    }

    @Override
    public Optional<Category> findByName(String name) {
        return jdbc.queryOne("SELECT code, name FROM categories WHERE name = ?", this::map, name);
    }

    @Override
    public boolean isUsed(String code) {
        return jdbc.queryOne("SELECT 1 FROM listings WHERE category = ? LIMIT 1", rs -> true, code)
                .isPresent();
    }

    @Override
    public void save(Category category) {
        jdbc.update("INSERT INTO categories (code, name) VALUES (?, ?)", category.code(), category.name());
    }

    @Override
    public void rename(String code, String name) {
        jdbc.update("UPDATE categories SET name = ? WHERE code = ?", name, code);
    }

    @Override
    public void delete(String code) {
        jdbc.update("DELETE FROM categories WHERE code = ?", code);
    }

    private Category map(ResultSet rs) throws SQLException {
        return new Category(rs.getString("code"), rs.getString("name"));
    }
}