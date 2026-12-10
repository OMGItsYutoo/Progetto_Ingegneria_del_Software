package application;
 
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.client.ClientAuthorizationException;
import org.springframework.security.oauth2.client.OAuth2AuthorizeRequest;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientManager;
import org.springframework.security.oauth2.client.authentication.OAuth2AuthenticationToken;
import org.springframework.security.web.util.matcher.AntPathRequestMatcher;
import org.springframework.security.web.util.matcher.OrRequestMatcher;
import org.springframework.security.web.util.matcher.RequestMatcher;
import org.springframework.web.filter.OncePerRequestFilter;
 
import javax.servlet.FilterChain;
import javax.servlet.ServletException;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;
import java.io.IOException;
 
public class KeycloakPepFilter extends OncePerRequestFilter {
 
    private static final Logger logger = LoggerFactory.getLogger(KeycloakPepFilter.class);
 
    private final KeycloakPepService pepService;
    private final OAuth2AuthorizedClientManager authorizedClientManager;
    private final RequestMatcher bypassedPaths;
 
    public KeycloakPepFilter(
            KeycloakPepService pepService,
            OAuth2AuthorizedClientManager authorizedClientManager) {
        this.pepService = pepService;
        this.authorizedClientManager = authorizedClientManager;
        this.bypassedPaths = new OrRequestMatcher(
                new AntPathRequestMatcher("/"),
                new AntPathRequestMatcher("/home"),
                new AntPathRequestMatcher("/scooters"),
                new AntPathRequestMatcher("/opzioniPrenotazione"),
                new AntPathRequestMatcher("/error"),
                new AntPathRequestMatcher("/favicon.ico"),
                new AntPathRequestMatcher("/*.css"),
                new AntPathRequestMatcher("/js/**"),
                new AntPathRequestMatcher("/logo.png"),
                new AntPathRequestMatcher("/oauth2/**"),
                new AntPathRequestMatcher("/login/**"),
                new AntPathRequestMatcher("/logout")
        );
    }
 
    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        return bypassedPaths.matches(request);
    }
 
    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain) throws ServletException, IOException {
 
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (!(authentication instanceof OAuth2AuthenticationToken) || !authentication.isAuthenticated()) {
            filterChain.doFilter(request, response);
            return;
        }
 
        OAuth2AuthenticationToken oauthToken = (OAuth2AuthenticationToken) authentication;
        OAuth2AuthorizedClient authorizedClient;
        try {
            OAuth2AuthorizeRequest authorizeRequest = OAuth2AuthorizeRequest
                    .withClientRegistrationId(oauthToken.getAuthorizedClientRegistrationId())
                    .principal(oauthToken)
                    .attribute(HttpServletRequest.class.getName(), request)
                    .attribute(HttpServletResponse.class.getName(), response)
                    .build();
            authorizedClient = authorizedClientManager.authorize(authorizeRequest);
        } catch (ClientAuthorizationException ex) {
            logger.info("Sessione OIDC scaduta/revocata per {}: redirect al login Keycloak", oauthToken.getName());
            invalidateAndRedirectToLogin(request, response);
            return;
        }
 
        if (authorizedClient == null || authorizedClient.getAccessToken() == null) {
            invalidateAndRedirectToLogin(request, response);
            return;
        }
 
        String accessToken = authorizedClient.getAccessToken().getTokenValue();
        String path = request.getRequestURI();
        if (path.length() > 1 && path.endsWith("/")) {
            path = path.substring(0, path.length() - 1);
        }
        String method = request.getMethod();
 
        if (!pepService.isAuthorized(accessToken, path, method)) {
            logger.warn("PEP_ACCESS_DENIED user={} method={} uri={} remoteAddr={}", //deve essere mandato al SIEM come evento
                    oauthToken.getName(), method, path, request.getRemoteAddr());
            response.sendError(HttpServletResponse.SC_FORBIDDEN,
                    "Accesso negato dalle policy di autorizzazione Keycloak.");
            return;
        }
 
        filterChain.doFilter(request, response);
    }
 
    private void invalidateAndRedirectToLogin(HttpServletRequest request, HttpServletResponse response) throws IOException {
        SecurityContextHolder.clearContext();
        HttpSession session = request.getSession(false);
        if (session != null) {
            session.invalidate();
        }
        response.sendRedirect("/oauth2/authorization/keycloak");
    }
}