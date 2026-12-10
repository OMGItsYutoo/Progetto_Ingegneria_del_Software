package application;
 
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientManager;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientProvider;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientProviderBuilder;
import org.springframework.security.oauth2.client.registration.ClientRegistrationRepository;
import org.springframework.security.oauth2.client.web.DefaultOAuth2AuthorizationRequestResolver;
import org.springframework.security.oauth2.client.web.DefaultOAuth2AuthorizedClientManager;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizationRequestCustomizers;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizationRequestResolver;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizedClientRepository;
import org.springframework.security.oauth2.core.OAuth2AuthenticationException;
import org.springframework.security.oauth2.core.endpoint.OAuth2AuthorizationRequest;
import org.springframework.security.oauth2.core.oidc.user.OidcUser;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.access.intercept.AuthorizationFilter;
import org.springframework.web.util.UriComponentsBuilder;
 
import javax.servlet.http.HttpServletRequest;
 
@Configuration
@EnableWebSecurity
public class SecurityConfig {
 
    @Value("${spring.security.oauth2.client.provider.keycloak.end-session-uri}")
    private String endSessionUri;
 
    @Bean
    public OAuth2AuthorizedClientManager authorizedClientManager(
            ClientRegistrationRepository clientRegistrationRepository,
            OAuth2AuthorizedClientRepository authorizedClientRepository) {
 
        OAuth2AuthorizedClientProvider provider = OAuth2AuthorizedClientProviderBuilder.builder()
                .authorizationCode()
                .refreshToken()
                .build();
 
        DefaultOAuth2AuthorizedClientManager manager = new DefaultOAuth2AuthorizedClientManager(
                clientRegistrationRepository, authorizedClientRepository);
        manager.setAuthorizedClientProvider(provider);
        return manager;
    }
 
    @Bean
    public SecurityFilterChain securityFilterChain(
            HttpSecurity http,
            ClientRegistrationRepository clientRegistrationRepository,
            OAuth2AuthorizedClientManager authorizedClientManager,
            KeycloakPepService keycloakPepService) throws Exception {
 
        KeycloakPepFilter keycloakPepFilter =
                new KeycloakPepFilter(keycloakPepService, authorizedClientManager);
 
        DefaultOAuth2AuthorizationRequestResolver defaultResolver =
                new DefaultOAuth2AuthorizationRequestResolver(
                        clientRegistrationRepository, "/oauth2/authorization");
        defaultResolver.setAuthorizationRequestCustomizer(
                OAuth2AuthorizationRequestCustomizers.withPkce());
 
        OAuth2AuthorizationRequestResolver pkceResolver = new OAuth2AuthorizationRequestResolver() {
            @Override
            public OAuth2AuthorizationRequest resolve(HttpServletRequest request) {
                return customize(defaultResolver.resolve(request), request);
            }
 
            @Override
            public OAuth2AuthorizationRequest resolve(HttpServletRequest request, String clientRegistrationId) {
                return customize(defaultResolver.resolve(request, clientRegistrationId), request);
            }
 
            private OAuth2AuthorizationRequest customize(OAuth2AuthorizationRequest req, HttpServletRequest request) {
                if (req == null || !"register".equals(request.getParameter("action"))) {
                    return req;
                }
                String regUri = req.getAuthorizationUri()
                        .replace("/protocol/openid-connect/auth", "/protocol/openid-connect/registrations");
                String regRequestUri = req.getAuthorizationRequestUri()
                        .replace("/protocol/openid-connect/auth", "/protocol/openid-connect/registrations");
                return OAuth2AuthorizationRequest.from(req)
                        .authorizationUri(regUri)
                        .authorizationRequestUri(regRequestUri)
                        .build();
            }
        };
 
        http
            .authorizeHttpRequests(auth -> auth
                .antMatchers(
                    "/", "/home",
                    "/scooters", "/opzioniPrenotazione",
                    "/registrazione", "/register",
                    "/error", "/favicon.ico",
                    "/*.css", "/js/**", "/logo.png"
                ).permitAll()
                .anyRequest().authenticated()
            )
            .addFilterAfter(keycloakPepFilter, AuthorizationFilter.class)
            .oauth2Login(oauth2 -> oauth2
                .authorizationEndpoint(authorization -> authorization
                    .authorizationRequestResolver(pkceResolver)
                )
                .failureHandler((request, response, exception) -> {
                    if (exception instanceof OAuth2AuthenticationException) {
                        OAuth2AuthenticationException oauthEx = (OAuth2AuthenticationException) exception;
                        if ("authorization_request_not_found".equals(oauthEx.getError().getErrorCode())) {
                            response.sendRedirect("/");
                            return;
                        }
                    }
                    response.sendRedirect("/error");
                })
            )
            .logout(logout -> logout
                .logoutSuccessHandler((request, response, authentication) -> {
                    String baseUrl = request.getScheme() + "://" + request.getServerName()
                            + ((request.getServerPort() == 80 || request.getServerPort() == 443) ? "" : ":" + request.getServerPort());
                    UriComponentsBuilder uri = UriComponentsBuilder.fromHttpUrl(endSessionUri)
                            .queryParam("post_logout_redirect_uri", baseUrl + "/")
                            .queryParam("client_id", "springboot-app");
                    if (authentication != null && authentication.getPrincipal() instanceof OidcUser) {
                        OidcUser oidcUser = (OidcUser) authentication.getPrincipal();
                        uri.queryParam("id_token_hint", oidcUser.getIdToken().getTokenValue());
                    }
                    response.sendRedirect(uri.toUriString());
                })
                .invalidateHttpSession(true)
                .clearAuthentication(true)
                .deleteCookies("JSESSIONID")
            );
 
        return http.build();
    }
}