package pk.wieik.ti.infrastructure.storage;

import pk.wieik.ti.domain.exception.ValidationException;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;

public final class PhotoStorage {

    private static final int MAX_BYTES = 5 * 1024 * 1024;
    private static final Map<String, String> EXTENSIONS = Map.of(
            "image/jpeg", "jpg",
            "image/png", "png",
            "image/webp", "webp"
    );
    private static final Pattern FILE_NAME = Pattern.compile("^[0-9a-f-]{36}\\.(jpg|png|webp)$");

    private final Path directory;

    public PhotoStorage(Path directory) {
        this.directory = directory;
    }

    public String save(InputStream in, String contentType) throws IOException {
        String extension = EXTENSIONS.get(contentType);
        if (extension == null) {
            throw new ValidationException("Dozwolone formaty: JPG, PNG, WEBP");
        }

        byte[] bytes = in.readNBytes(MAX_BYTES + 1);
        if (bytes.length == 0) {
            throw new ValidationException("Pusty plik");
        }
        if (bytes.length > MAX_BYTES) {
            throw new ValidationException("Zdjęcie może mieć maksymalnie 5 MB");
        }

        Files.createDirectories(directory);
        String name = UUID.randomUUID() + "." + extension;
        Files.write(directory.resolve(name), bytes);
        return name;
    }

    public Optional<Path> find(String name) {
        if (name == null || !FILE_NAME.matcher(name).matches()) {
            return Optional.empty();
        }
        Path file = directory.resolve(name);
        return Files.isRegularFile(file) ? Optional.of(file) : Optional.empty();
    }

    public String contentTypeOf(Path file) {
        String name = file.getFileName().toString();
        String extension = name.substring(name.lastIndexOf('.') + 1);
        return EXTENSIONS.entrySet().stream()
                .filter(entry -> entry.getValue().equals(extension))
                .map(Map.Entry::getKey)
                .findFirst()
                .orElse("application/octet-stream");
    }
}