package pk.wieik.ti.infrastructure.storage;

import pk.wieik.ti.domain.port.PhotoStorage;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Optional;


public final class FileSystemPhotoStorage implements PhotoStorage {

   private final Path directory;

   public FileSystemPhotoStorage(Path directory){
       this.directory=directory;
   }
    @Override
    public Optional<byte[]> read(String fileName){
       Path file = directory.resolve(fileName);
       if(!Files.isRegularFile(file)){
           return Optional.empty();
       }
       try{
           return Optional.of(Files.readAllBytes(file));
       } catch (IOException e){
           throw new UncheckedIOException("Nie udało się odczytać zdjęcia "+ fileName, e);
       }
    }


    @Override
    public void save(String fileName, byte[] content){
       try{
           Files.createDirectories(directory);
           Files.write(directory.resolve(fileName), content);
       } catch( IOException e){
           throw new UncheckedIOException("Nie udało się zapisać zdjęcia " + fileName, e);
       }
   }


}