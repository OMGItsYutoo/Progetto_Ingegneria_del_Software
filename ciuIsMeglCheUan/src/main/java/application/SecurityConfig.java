package application;

import java.util.Collection;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.authority.mapping.GrantedAuthoritiesMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.oauth2.core.oidc.user.OidcUser;
import org.springframework.web.util.UriComponentsBuilder;
import org.springframework.security.oauth2.client.registration.ClientRegistrationRepository;
import javax.servlet.http.HttpServletRequest;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizationRequestResolver;
import org.springframework.security.oauth2.core.OAuth2AuthenticationException;
import org.springframework.security.oauth2.core.endpoint.OAuth2AuthorizationRequest;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizationRequestCustomizers;
import org.springframework.security.oauth2.core.oidc.user.OidcUserAuthority;
import org.springframework.security.web.SecurityFilterChain;

@Configuration
@EnableWebSecurity
public class SecurityConfig {

    @Value("${spring.security.oauth2.client.provider.keycloak.end-session-uri}")
    private String endSessionUri;

    @Bean
    public SecurityFilterChain securityFilterChain(
            HttpSecurity http,
            ClientRegistrationRepository clientRegistrationRepository) throws Exception {

        org.springframework.security.oauth2.client.web.DefaultOAuth2AuthorizationRequestResolver defaultResolver =
                new org.springframework.security.oauth2.client.web.DefaultOAuth2AuthorizationRequestResolver(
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
                    "/registrazione", "/registrazione/**",
                    "/error", "/favicon.ico",
                    "/*.css", "/js/**", "/logo.png", "/dashboard/**"
                ).permitAll()
                .antMatchers("/admin/**").hasRole("ADMIN")
                .anyRequest().authenticated()
            )
            .oauth2Login(oauth2 -> oauth2
                .failureUrl("/error")
                .authorizationEndpoint(authorization -> authorization
                    .authorizationRequestResolver(pkceResolver)
                )
                .userInfoEndpoint(userInfo -> userInfo
                    .userAuthoritiesMapper(userAuthoritiesMapper())
                ).failureHandler((request, response, exception) -> {
                    if (exception instanceof OAuth2AuthenticationException) {
                        OAuth2AuthenticationException oauthEx = (OAuth2AuthenticationException) exception;
                        if ("authorization_request_not_found".equals(oauthEx.getError().getErrorCode())) {
                            // La nuova scheda ha già completato il login: reindirizza la vecchia alla home
                            response.sendRedirect("/");
                            return;
                        }
                    }
                    response.sendRedirect("/login?error");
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

    @Bean
    public GrantedAuthoritiesMapper userAuthoritiesMapper() {
        return authorities -> {
            Set<GrantedAuthority> mapped = new HashSet<>(authorities);
            for (GrantedAuthority authority : authorities) {
                if (authority instanceof OidcUserAuthority) {
                    OidcUserAuthority oidcAuth = (OidcUserAuthority) authority;
                    Map<String, Object> realmAccess = oidcAuth.getIdToken().getClaimAsMap("realm_access");
                    if (realmAccess != null && realmAccess.get("roles") instanceof Collection) {
                        for (Object role : (Collection<?>) realmAccess.get("roles")) {
                            mapped.add(new SimpleGrantedAuthority("ROLE_" + role.toString().toUpperCase()));
                        }
                    }
                }
            }
            return mapped;
        };
    }
}