package pk.wieik.ti.application;

import pk.wieik.ti.application.dto.CategoryDto;
import pk.wieik.ti.domain.exception.ConflictException;
import pk.wieik.ti.domain.exception.NotFoundException;
import pk.wieik.ti.domain.exception.ValidationException;
import pk.wieik.ti.domain.model.Category;
import pk.wieik.ti.domain.port.CategoryRepository;

import java.util.List;
import java.util.Locale;
import java.util.UUID;
import java.util.logging.Logger;
import java.util.regex.Pattern;

public class CategoryService {

    private static final Logger LOG = Logger.getLogger(CategoryService.class.getName());
    private static final Pattern CODE = Pattern.compile("^[A-Z_]{2,30}$");
    private static final int MAX_NAME = 50;

    private final CategoryRepository categoryRepository;
    private final AccessGuard accessGuard;

    public CategoryService(CategoryRepository categoryRepository, AccessGuard accessGuard) {
        this.categoryRepository = categoryRepository;
        this.accessGuard = accessGuard;
    }

    public List<CategoryDto> findAll() {
        return categoryRepository.findAll().stream().map(CategoryDto::from).toList();
    }

    public CategoryDto create(UUID currentUserId, String code, String name) {
        accessGuard.requireAdmin(currentUserId);
        String normalizedCode = normalizeCode(code);
        if (!CODE.matcher(normalizedCode).matches()) {
            throw new ValidationException("Kod kategorii: 2-30 wielkich liter lub _ (np. BIKES)");
        }
        String trimmedName = requireName(name);
        if (categoryRepository.findByCode(normalizedCode).isPresent()) {
            throw new ConflictException("Kategoria o kodzie " + normalizedCode + " już istnieje");
        }
        requireNameFree(trimmedName, normalizedCode);

        Category category = new Category(normalizedCode, trimmedName);
        categoryRepository.save(category);
        LOG.info("Admin " + currentUserId + " dodał kategorię " + normalizedCode);
        return CategoryDto.from(category);
    }

    public CategoryDto rename(UUID currentUserId, String code, String name) {
        accessGuard.requireAdmin(currentUserId);
        String normalizedCode = normalizeCode(code);
        requireExists(normalizedCode);
        String trimmedName = requireName(name);
        requireNameFree(trimmedName, normalizedCode);

        categoryRepository.rename(normalizedCode, trimmedName);
        LOG.info("Admin " + currentUserId + " zmienił nazwę kategorii " + normalizedCode + " na " + trimmedName);
        return new CategoryDto(normalizedCode, trimmedName);
    }

    public void delete(UUID currentUserId, String code) {
        accessGuard.requireAdmin(currentUserId);
        String normalizedCode = normalizeCode(code);
        requireExists(normalizedCode);
        if (categoryRepository.isUsed(normalizedCode)) {
            throw new ConflictException("Kategoria jest używana przez ogłoszenia - nie można jej usunąć");
        }

        categoryRepository.delete(normalizedCode);
        LOG.info("Admin " + currentUserId + " usunął kategorię " + normalizedCode);
    }

    private void requireExists(String code) {
        if (categoryRepository.findByCode(code).isEmpty()) {
            throw new NotFoundException("Nie ma kategorii " + code);
        }
    }

    private void requireNameFree(String name, String ownCode) {
        categoryRepository.findByName(name)
                .filter(existing -> !existing.code().equals(ownCode))
                .ifPresent(existing -> {
                    throw new ConflictException("Kategoria o nazwie „" + name + "” już istnieje");
                });
    }

    private static String normalizeCode(String code) {
        return code.trim().toUpperCase(Locale.ROOT);
    }

    private static String requireName(String name) {
        if (name == null || name.isBlank()) {
            throw new ValidationException("Nazwa kategorii nie może być pusta");
        }
        String trimmed = name.trim();
        if (trimmed.length() > MAX_NAME) {
            throw new ValidationException("Nazwa kategorii może mieć maksymalnie " + MAX_NAME + " znaków");
        }
        return trimmed;
    }
}