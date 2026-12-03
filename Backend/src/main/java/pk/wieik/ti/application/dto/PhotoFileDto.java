package pk.wieik.ti.application.dto;

/** Zawartość zdjęcia do wysłania klientowi. */
public record PhotoFileDto(byte[] content, String contentType) {}