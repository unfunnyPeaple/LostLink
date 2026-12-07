package pk.wieik.ti.application;

import pk.wieik.ti.application.dto.PhotoDto;
import pk.wieik.ti.application.dto.PhotoFileDto;
import pk.wieik.ti.domain.exception.NotFoundException;
import pk.wieik.ti.domain.exception.ValidationException;
import pk.wieik.ti.domain.port.ListingRepository;
import pk.wieik.ti.domain.port.PhotoStorage;

import java.util.Map;
import java.util.UUID;
import java.util.regex.Pattern;

public class PhotoService {

    public static final int MAX_BYTES = 5 * 1024 * 1024;
    private static final String URL_PREFIX = "/api/photos/";
    private static final Map<String, String> EXTENSIONS = Map.of(
            "image/jpeg", "jpg",
            "image/png", "png",
            "image/webp", "webp"
    );
    private static final Pattern FILE_NAME = Pattern.compile("^[0-9a-f-]{36}\\.(jpg|png|webp)$");

    private final PhotoStorage photoStorage;
    private final ListingRepository listingRepository;
    private final AccessGuard accessGuard;

    public PhotoService (PhotoStorage photoStorage, ListingRepository listingRepository, AccessGuard accessGuard){
        this.photoStorage= photoStorage;
        this.listingRepository = listingRepository;
        this.accessGuard = accessGuard;
    }

    public PhotoDto upload(UUID currentUserId, byte[] content, String contentType) {
        accessGuard.requireActiveUser(currentUserId);
        String extension = contentType == null ? null : EXTENSIONS.get(contentType);
        if (extension == null) {
            throw new ValidationException("Dozwolone formaty: JPG, PNG, WEBP");
        }
        if (content.length == 0) {
            throw new ValidationException("Pusty plik");
        }
        if (content.length > MAX_BYTES) {
            throw new ValidationException("Zdjęcie może mieć maksymalnie 5 MB");
        }

        String fileName = UUID.randomUUID() + "." + extension;
        photoStorage.save(fileName, content);
        return new PhotoDto(URL_PREFIX + fileName);
    }

    public PhotoFileDto download(String fileName) {
        if (!FILE_NAME.matcher(fileName).matches()) {
            throw new NotFoundException("Nie ma takiego zdjęcia");
        }
        byte[] content = photoStorage.read(fileName)
                .orElseThrow(() -> new NotFoundException("Nie ma takiego zdjęcia"));

        return new PhotoFileDto(content, contentTypeOf(fileName));
    }

    private static String contentTypeOf(String fileName) {
        String extension = fileName.substring(fileName.lastIndexOf('.') + 1);
        return EXTENSIONS.entrySet().stream()
                .filter(entry -> entry.getValue().equals(extension))
                .map(Map.Entry::getKey)
                .findFirst()
                .orElseThrow();
    }

    public void deleteIfUnused(String photoUrl) {
        if (photoUrl == null || !photoUrl.startsWith(URL_PREFIX)) {
            return;
        }
        String fileName = photoUrl.substring(URL_PREFIX.length());
        if (!FILE_NAME.matcher(fileName).matches() || listingRepository.isPhotoUsed(photoUrl)) {
            return;
        }
        photoStorage.delete(fileName);
    }
}
