package pk.wieik.ti.domain.port;

import pk.wieik.ti.domain.model.Category;

import java.util.List;
import java.util.Optional;

public interface CategoryRepository {
    List<Category> findAll();
    Optional<Category> findByCode(String code);
    Optional<Category> findByName(String name);
    boolean isUsed(String code);

    void save(Category category);
    void rename(String code, String name);
    void delete(String code);
}