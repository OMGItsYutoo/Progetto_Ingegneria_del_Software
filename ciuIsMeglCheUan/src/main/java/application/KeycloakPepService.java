package application;
 
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.*;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestTemplate;
import org.springframework.web.util.UriComponentsBuilder;
 
import java.time.Instant;
import java.util.*;
 
@Service
public class KeycloakPepService {
 
    private static final Logger logger = LoggerFactory.getLogger(KeycloakPepService.class);
    private static final String UMA_GRANT_TYPE = "urn:ietf:params:oauth:grant-type:uma-ticket";
 
    private final String clientId;
    private final String clientSecret;
    private final String tokenUri;
    private final String protectionUri;
    private final RestTemplate restTemplate;
 
    private String cachedPat;
    private Instant patExpiresAt = Instant.EPOCH;
 
    public KeycloakPepService(
            @Value("${spring.security.oauth2.client.registration.keycloak.client-id}") String clientId,
            @Value("${spring.security.oauth2.client.registration.keycloak.client-secret}") String clientSecret,
            @Value("${spring.security.oauth2.client.provider.keycloak.token-uri}") String tokenUri,
            @Value("${keycloak.authz.protection-uri}") String protectionUri) {
        this.clientId = clientId;
        this.clientSecret = clientSecret != null ? clientSecret.trim() : "";
        this.tokenUri = tokenUri;
        this.protectionUri = protectionUri;
 
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(5000);
        factory.setReadTimeout(5000);
        this.restTemplate = new RestTemplate(factory);
    }
 
    public boolean isAuthorized(String userAccessToken, String requestUri, String httpMethod) {
        if (userAccessToken == null || userAccessToken.isBlank()) {
            return false;
        }
        String normalizedMethod = httpMethod != null ? httpMethod.toUpperCase(Locale.ROOT) : "GET";
        try {
            List<String> resourceIds = findMatchingResourceIds(requestUri);
            if (resourceIds.isEmpty()) {
                logger.warn("PEP DENY (Default-Deny): nessuna risorsa in Keycloak per URI={}", requestUri);
                return false;
            }
            for (String resourceId : resourceIds) {
                if (evaluatePermission(userAccessToken, resourceId, normalizedMethod)) {
                    return true;
                }
            }
            return false;
        } catch (Exception e) {
            logger.error("PEP DENY (fail-closed) su URI={} method={}: {}", requestUri, normalizedMethod, e.getMessage());
            return false;
        }
    }
 
    /**
     * Restituisce i nomi (rsname) delle risorse su cui l'utente ha permesso GET.
     * Serve per mostrare dinamicamente i bottoni nella navbar senza mai nominare ruoli nell'HTML.
     */
    public Set<String> getPermittedGetResources(String userAccessToken) {
        Set<String> permitted = new HashSet<>();
        if (userAccessToken == null || userAccessToken.isBlank()) {
            return permitted;
        }
        try {
            HttpHeaders headers = new HttpHeaders();
            headers.setBearerAuth(userAccessToken);
            headers.setContentType(MediaType.APPLICATION_FORM_URLENCODED);
 
            MultiValueMap<String, String> body = new LinkedMultiValueMap<>();
            body.add("grant_type", UMA_GRANT_TYPE);
            body.add("audience", clientId);
            body.add("response_mode", "permissions");
 
            ResponseEntity<List<Map<String, Object>>> response = restTemplate.exchange(
                    tokenUri, HttpMethod.POST, new HttpEntity<>(body, headers),
                    new ParameterizedTypeReference<List<Map<String, Object>>>() {}
            );
 
            if (response.getStatusCode().is2xxSuccessful() && response.getBody() != null) {
                for (Map<String, Object> perm : response.getBody()) {
                    Object rsname = perm.get("rsname");
                    if (rsname == null) continue;
                    Object scopesObj = perm.get("scopes");
                    if (scopesObj instanceof Collection) {
                        Collection<?> scopes = (Collection<?>) scopesObj;
                        if (scopes.isEmpty() || scopes.contains("GET")) {
                            permitted.add(rsname.toString());
                        }
                    } else {
                        permitted.add(rsname.toString());
                    }
                }
            }
        } catch (HttpClientErrorException.Forbidden ignored) {
            // Nessuna risorsa autorizzata
        } catch (Exception e) {
            logger.warn("Errore lettura permessi UMA per navigazione: {}", e.getMessage());
        }
        return permitted;
    }
 
    private List<String> findMatchingResourceIds(String requestUri) {
        String pat = getProtectionApiToken(false);
        try {
            return queryMatchingResources(pat, requestUri);
        } catch (HttpClientErrorException.Unauthorized e) {
            return queryMatchingResources(getProtectionApiToken(true), requestUri);
        }
    }
 
    private List<String> queryMatchingResources(String pat, String requestUri) {
        String url = UriComponentsBuilder.fromHttpUrl(protectionUri)
                .queryParam("uri", requestUri)
                .queryParam("matchingUri", "true")
                .build()
                .toUriString();
 
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(pat);
        headers.setAccept(Collections.singletonList(MediaType.APPLICATION_JSON));
 
        ResponseEntity<List<String>> response = restTemplate.exchange(
                url, HttpMethod.GET, new HttpEntity<>(headers),
                new ParameterizedTypeReference<List<String>>() {}
        );
        return response.getBody() != null ? response.getBody() : Collections.emptyList();
    }
 
    private boolean evaluatePermission(String userAccessToken, String resourceId, String httpMethod) {
        String scopedPermission = resourceId + "#" + httpMethod;
        try {
            return callUmaDecision(userAccessToken, scopedPermission);
        } catch (HttpClientErrorException.Forbidden e) {
            return false;
        } catch (HttpClientErrorException.BadRequest e) {
            String respBody = e.getResponseBodyAsString();
            if (respBody != null && respBody.contains("invalid_scope")) {
                try {
                    return callUmaDecision(userAccessToken, resourceId);
                } catch (HttpClientErrorException.Forbidden ignored) {
                    return false;
                }
            }
            return false;
        }
    }
 
    private boolean callUmaDecision(String userAccessToken, String permission) {
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(userAccessToken);
        headers.setContentType(MediaType.APPLICATION_FORM_URLENCODED);
 
        MultiValueMap<String, String> body = new LinkedMultiValueMap<>();
        body.add("grant_type", UMA_GRANT_TYPE);
        body.add("audience", clientId);
        body.add("permission", permission);
        body.add("response_mode", "decision");
 
        ResponseEntity<Map<String, Object>> response = restTemplate.exchange(
                tokenUri, HttpMethod.POST, new HttpEntity<>(body, headers),
                new ParameterizedTypeReference<Map<String, Object>>() {}
        );
        return response.getStatusCode().is2xxSuccessful()
&& response.getBody() != null
&& Boolean.TRUE.equals(response.getBody().get("result"));
    }
 
    private synchronized String getProtectionApiToken(boolean forceRefresh) {
        if (!forceRefresh && cachedPat != null && Instant.now().isBefore(patExpiresAt)) {
            return cachedPat;
        }
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_FORM_URLENCODED);
 
        MultiValueMap<String, String> body = new LinkedMultiValueMap<>();
        body.add("grant_type", "client_credentials");
        body.add("client_id", clientId);
        body.add("client_secret", clientSecret);
 
        ResponseEntity<Map<String, Object>> response = restTemplate.exchange(
                tokenUri, HttpMethod.POST, new HttpEntity<>(body, headers),
                new ParameterizedTypeReference<Map<String, Object>>() {}
        );
        Map<String, Object> tokenBody = response.getBody();
        if (tokenBody == null || tokenBody.get("access_token") == null) {
            throw new IllegalStateException("Impossibile ottenere PAT da Keycloak");
        }
        this.cachedPat = tokenBody.get("access_token").toString();
        long expiresIn = (tokenBody.get("expires_in") instanceof Number)
                ? ((Number) tokenBody.get("expires_in")).longValue() : 60L;
        this.patExpiresAt = Instant.now().plusSeconds(Math.max(10L, expiresIn - 30L));
        return this.cachedPat;
    }
}