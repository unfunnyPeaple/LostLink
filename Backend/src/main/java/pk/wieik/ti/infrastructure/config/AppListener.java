package pk.wieik.ti.infrastructure.config;

import jakarta.servlet.ServletContext;
import jakarta.servlet.ServletContextEvent;
import jakarta.servlet.ServletContextListener;
import jakarta.servlet.annotation.WebListener;
import jakarta.servlet.http.HttpServlet;
import pk.wieik.ti.application.*;
import pk.wieik.ti.domain.port.*;
import pk.wieik.ti.infrastructure.persistence.*;
import pk.wieik.ti.infrastructure.security.JwtTokenService;
import pk.wieik.ti.infrastructure.security.Pbkdf2PasswordHasher;
import pk.wieik.ti.infrastructure.storage.FileSystemPhotoStorage;
import pk.wieik.ti.infrastructure.web.*;

import java.util.logging.Logger;

@WebListener
public class AppListener implements ServletContextListener {

    private static final Logger LOG = Logger.getLogger(AppListener.class.getName());

    @Override
    public void contextInitialized(ServletContextEvent sce) {
        AppConfig config = AppConfig.load();

        // Baza danych
        SqliteConnectionFactory connections = new SqliteConnectionFactory(config.dbPath());
        new DatabaseInitializer(connections).createSchema();
        Jdbc jdbc = new Jdbc(connections);

        // Porty
        UserRepository userRepository = new SqliteUserRepository(jdbc);
        PasswordHasher passwordHasher = new Pbkdf2PasswordHasher();
        TokenService tokenService = new JwtTokenService(config.jwtSecret(), config.jwtTtl());
        ListingRepository listingRepository = new SQliteListingRepository(jdbc);
        PhotoStorage photoStorage = new FileSystemPhotoStorage(config.dbPath().getParent().resolve("uploads"));
        CategoryRepository categoryRepository = new SqliteCategoryRepository(jdbc);
        ReportRepository reportRepository = new SqliteReportRepository(jdbc);

        // Serwisy
        AccessGuard accessGuard = new AccessGuard(userRepository);
        AuthService authService = new AuthService(userRepository, passwordHasher, tokenService);
        PhotoService photoService = new PhotoService(photoStorage, listingRepository, accessGuard);
        UserService userService = new UserService(userRepository, listingRepository, photoService, accessGuard);
        ListingService listingService = new ListingService(listingRepository, userRepository, categoryRepository, photoService, accessGuard);

        CategoryService categoryService = new CategoryService(categoryRepository, accessGuard);
        ReportService reportService = new ReportService(reportRepository, listingRepository, userRepository, accessGuard);

        authService.ensureAdminExists(config.adminEmail(), config.adminPassword());

        // Kontrolery
        BearerAuth bearerAuth = new BearerAuth(tokenService);
        ServletContext ctx = sce.getServletContext();
        mount(ctx, "/api/health", new HealthServlet());
        mount(ctx, "/api/auth/*", new AuthServlet(authService));
        mount(ctx, "/api/users/*", new UsersServlet(bearerAuth, userService));
        mount(ctx, "/api/listings/*", new ListingServlet(listingService, bearerAuth));
        mount(ctx, "/api/photos/*", new PhotoServlet(photoService, bearerAuth));
        mount(ctx, "/api/categories/*", new CategoryServlet(bearerAuth, categoryService));
        mount(ctx, "/api/reports/*", new ReportServlet(bearerAuth, reportService));

        LOG.info("LostLink uruchomiony. Baza: " + config.dbPath() + ", ważność tokenu: " + config.jwtTtl().toMinutes() + " min");
    }

    private static void mount(ServletContext ctx, String path, HttpServlet servlet) {
        ctx.addServlet(servlet.getClass().getSimpleName(), servlet).addMapping(path);
    }
}