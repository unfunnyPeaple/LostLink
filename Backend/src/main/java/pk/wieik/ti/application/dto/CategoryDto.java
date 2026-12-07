package pk.wieik.ti.application.dto;

import pk.wieik.ti.domain.model.Category;

public record CategoryDto(String code, String name) {
    public static CategoryDto from(Category category) {
        return new CategoryDto(category.code(), category.name());
    }
}