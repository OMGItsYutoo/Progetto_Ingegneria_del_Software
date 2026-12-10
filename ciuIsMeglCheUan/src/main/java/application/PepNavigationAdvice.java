package application;
 
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.client.OAuth2AuthorizeRequest;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientManager;
import org.springframework.security.oauth2.client.authentication.OAuth2AuthenticationToken;
import org.springframework.security.oauth2.core.oidc.user.OidcUser;
import org.springframework.web.bind.annotation.ControllerAdvice;
import org.springframework.web.bind.annotation.ModelAttribute;
 
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import java.util.Collections;
import java.util.Set;
 
@ControllerAdvice
public class PepNavigationAdvice {
 
    private final KeycloakPepService pepService;
    private final OAuth2AuthorizedClientManager authorizedClientManager;
 
    public PepNavigationAdvice(
            KeycloakPepService pepService,
            OAuth2AuthorizedClientManager authorizedClientManager) {
        this.pepService = pepService;
        this.authorizedClientManager = authorizedClientManager;
    }
 
    @ModelAttribute("pepPermissions")
    public Set<String> pepPermissions(
            Authentication authentication,
            HttpServletRequest request,
            HttpServletResponse response) {
        if (!(authentication instanceof OAuth2AuthenticationToken) || !authentication.isAuthenticated()) {
            return Collections.emptySet();
        }
        try {
            OAuth2AuthenticationToken oauthToken = (OAuth2AuthenticationToken) authentication;
            OAuth2AuthorizeRequest authorizeRequest = OAuth2AuthorizeRequest
                    .withClientRegistrationId(oauthToken.getAuthorizedClientRegistrationId())
                    .principal(oauthToken)
                    .attribute(HttpServletRequest.class.getName(), request)
                    .attribute(HttpServletResponse.class.getName(), response)
                    .build();
            OAuth2AuthorizedClient client = authorizedClientManager.authorize(authorizeRequest);
            if (client != null && client.getAccessToken() != null) {
                return pepService.getPermittedGetResources(client.getAccessToken().getTokenValue());
            }
        } catch (Exception ignored) {
            return Collections.emptySet();
        }
        return Collections.emptySet();
    }
 
    @ModelAttribute("loggedUserName")
    public String loggedUserName(Authentication authentication) {
        if (authentication != null && authentication.getPrincipal() instanceof OidcUser) {
            OidcUser user = (OidcUser) authentication.getPrincipal();
            if (user.getGivenName() != null && !user.getGivenName().isBlank()) return user.getGivenName();
            if (user.getEmail() != null && !user.getEmail().isBlank()) return user.getEmail();
            return user.getPreferredUsername();
        }
        return null;
    }
}