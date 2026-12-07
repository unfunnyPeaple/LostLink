package pk.wieik.ti.domain.port;

import java.util.Optional;


public interface PhotoStorage {

    /** Zawartość zdjęcia; pusty, gdy takiego pliku nie ma. */
    Optional<byte[]> read(String fileName);

    /** Zapisuje zdjęcie pod podaną nazwą pliku. */
    void save(String fileName, byte[] content);

    /** Usuwa plik zdjęcia; brak pliku to nie błąd. */
    void delete(String fileName);

}