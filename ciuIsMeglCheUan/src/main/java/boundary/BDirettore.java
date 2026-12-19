package boundary;

import control.GestioneSistemaPrenotazione;
import exception.OperationException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.core.oidc.user.OidcUser;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.servlet.mvc.support.RedirectAttributes;
import util.PrenotazioneDettaglio;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;

@Controller
@RequestMapping("/dashboard/prenotazioni")
public class BDirettore {

    private static final Logger logger = LoggerFactory.getLogger(BDirettore.class);
    private final GestioneSistemaPrenotazione gestioneSistema;

    public BDirettore() {
        this.gestioneSistema = GestioneSistemaPrenotazione.getInstance();
    }

    @GetMapping
    public String mostraDashboardPrenotazioni(
            @RequestParam(value = "localita", required = false) String localita,
            @RequestParam(value = "deleted", required = false) Boolean deleted,
            @AuthenticationPrincipal OidcUser oidcUser,
            Model model) {

        List<String> localitaVincolate = extractLocalitaVincolate(oidcUser);
        String filtroRichiesto = (localita != null && !localita.trim().isEmpty()) ? localita.trim() : null;

        if (localitaVincolate != null && filtroRichiesto != null
                && !containsIgnoreCase(localitaVincolate, filtroRichiesto)) {
            logger.warn("PEP_ACCESS_DENIED (ABAC_LOCALITA) user={} action=GET_DASHBOARD requestedLocalita={} allowedLocalita={}",
                    extractUsername(oidcUser), filtroRichiesto, localitaVincolate);
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                    "Accesso negato: non sei autorizzato a consultare la sede di " + filtroRichiesto + ".");
        }

        try {
            List<PrenotazioneDettaglio> prenotazioni;
            List<String> localitaDisponibili;
            String localitaSelezionata;

            if (localitaVincolate == null) {
                // Accesso globale (es. Direttore con claim vuoto o ALL)
                prenotazioni = gestioneSistema.visualizzaTuttePrenotazioni(filtroRichiesto);
                localitaDisponibili = gestioneSistema.visualizzaLocalitaAgenzie();
                localitaSelezionata = filtroRichiesto != null ? filtroRichiesto : "";
            } else if (filtroRichiesto != null) {
                // Utente multi-sede che ha selezionato una delle SUE sedi autorizzate
                prenotazioni = gestioneSistema.visualizzaTuttePrenotazioni(filtroRichiesto);
                localitaDisponibili = localitaVincolate;
                localitaSelezionata = filtroRichiesto;
            } else if (localitaVincolate.size() == 1) {
                // Utente vincolato a 1 sola sede (es. ["Napoli"])
                String unica = localitaVincolate.get(0);
                prenotazioni = gestioneSistema.visualizzaTuttePrenotazioni(unica);
                localitaDisponibili = localitaVincolate;
                localitaSelezionata = unica;
            } else {
                // Utente vincolato a 2+ sedi (es. ["Napoli", "Roma"]) senza filtro singolo
                prenotazioni = gestioneSistema.visualizzaPrenotazioniPerLocalita(localitaVincolate);
                localitaDisponibili = localitaVincolate;
                localitaSelezionata = "";
            }

            double ricavoTotale = 0.0;
            long attiveOFuture = 0;
            LocalDate oggi = LocalDate.now();
            for (PrenotazioneDettaglio p : prenotazioni) {
                ricavoTotale += p.getCostoTotale();
                try {
                    if (!LocalDate.parse(p.getDataConsegna()).isBefore(oggi)) {
                        attiveOFuture++;
                    }
                } catch (Exception ignored) {}
            }

            String localitaVincolataUnica = (localitaVincolate != null && localitaVincolate.size() == 1)
                    ? localitaVincolate.get(0) : null;

            model.addAttribute("prenotazioni", prenotazioni);
            model.addAttribute("localitaDisponibili", localitaDisponibili);
            model.addAttribute("localitaSelezionata", localitaSelezionata);
            model.addAttribute("localitaVincolata", localitaVincolataUnica);
            model.addAttribute("totalePrenotazioni", prenotazioni.size());
            model.addAttribute("ricavoTotale", ricavoTotale);
            model.addAttribute("prenotazioniAttive", attiveOFuture);
            model.addAttribute("deleted", Boolean.TRUE.equals(deleted));
            return "direttore-prenotazioni";
        } catch (OperationException e) {
            model.addAttribute("error", e.getMessage());
            return "error";
        }
    }

    @PostMapping("/elimina")
    public String eliminaPrenotazione(
            @RequestParam("id") int id,
            @RequestParam(value = "localita", required = false) String localita,
            @AuthenticationPrincipal OidcUser oidcUser,
            RedirectAttributes redirectAttributes,
            Model model) {

        List<String> localitaVincolate = extractLocalitaVincolate(oidcUser);

        try {
            if (localitaVincolate != null) {
                String localitaPrenotazione = gestioneSistema.getLocalitaPrenotazione(id);
                if (localitaPrenotazione != null && !containsIgnoreCase(localitaVincolate, localitaPrenotazione)) {
                    logger.warn("PEP_ACCESS_DENIED (ABAC_LOCALITA) user={} action=DELETE_PRENOTAZIONE prenotazioneId={} targetLocalita={} allowedLocalita={}",
                            extractUsername(oidcUser), id, localitaPrenotazione, localitaVincolate);
                    throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                            "Accesso negato: non puoi eliminare prenotazioni della sede di " + localitaPrenotazione + ".");
                }
                if (localitaPrenotazione == null) {
                    throw new OperationException("Prenotazione non trovata.");
                }
                gestioneSistema.eliminaPrenotazionePerLocalita(id, localitaPrenotazione);
            } else {
                gestioneSistema.eliminaPrenotazione(id);
            }

            redirectAttributes.addAttribute("deleted", "true");
            if (localita != null && !localita.trim().isEmpty()
                    && (localitaVincolate == null
                        || (localitaVincolate.size() > 1 && containsIgnoreCase(localitaVincolate, localita.trim())))) {
                redirectAttributes.addAttribute("localita", localita.trim());
            }
            return "redirect:/dashboard/prenotazioni";
        } catch (OperationException e) {
            model.addAttribute("error", e.getMessage());
            return "error";
        }
    }

    private List<String> extractLocalitaVincolate(OidcUser oidcUser) {
        if (oidcUser == null) {
            return null;
        }
        Object rawClaim = oidcUser.getClaims().get("localita");
        if (rawClaim == null) {
            return null;
        }

        List<String> result = new ArrayList<>();
        if (rawClaim instanceof Collection<?>) {
            for (Object item : (Collection<?>) rawClaim) {
                if (item != null) {
                    String s = item.toString().trim();
                    if (!s.isEmpty()) {
                        if ("ALL".equalsIgnoreCase(s) || "*".equals(s)) {
                            return null;
                        }
                        result.add(s);
                    }
                }
            }
        } else {
            String s = rawClaim.toString().trim();
            if (!s.isEmpty()) {
                if ("ALL".equalsIgnoreCase(s) || "*".equals(s)) {
                    return null;
                }
                result.add(s);
            }
        }

        return result.isEmpty() ? null : result;
    }

    private boolean containsIgnoreCase(List<String> list, String target) {
        for (String item : list) {
            if (item.equalsIgnoreCase(target)) {
                return true;
            }
        }
        return false;
    }

    private String extractUsername(OidcUser oidcUser) {
        if (oidcUser == null) {
            return "anonymous";
        }
        String preferred = oidcUser.getPreferredUsername();
        return (preferred != null && !preferred.isBlank()) ? preferred : oidcUser.getName();
    }
}