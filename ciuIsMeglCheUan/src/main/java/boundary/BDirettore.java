package boundary;

import control.GestioneSistemaPrenotazione;
import exception.OperationException;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.servlet.mvc.support.RedirectAttributes;
import util.PrenotazioneDettaglio;

import java.time.LocalDate;
import java.util.List;

@Controller
@RequestMapping("/dashboard/prenotazioni")
public class BDirettore {

    private final GestioneSistemaPrenotazione gestioneSistema;

    public BDirettore() {
        this.gestioneSistema = GestioneSistemaPrenotazione.getInstance();
    }

    @GetMapping
    public String mostraDashboardPrenotazioni(
            @RequestParam(value = "localita", required = false) String localita,
            @RequestParam(value = "deleted", required = false) Boolean deleted,
            Model model) {
        try {
            List<PrenotazioneDettaglio> prenotazioni = gestioneSistema.visualizzaTuttePrenotazioni(localita);
            List<String> localitaDisponibili = gestioneSistema.visualizzaLocalitaAgenzie();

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

            model.addAttribute("prenotazioni", prenotazioni);
            model.addAttribute("localitaDisponibili", localitaDisponibili);
            model.addAttribute("localitaSelezionata", localita != null ? localita : "");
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
    public String eliminaPrenotazione(@RequestParam("id") int id, @RequestParam(value = "localita", required = false) String localita,RedirectAttributes redirectAttributes,Model model) {
        try {
            gestioneSistema.eliminaPrenotazione(id);
            redirectAttributes.addAttribute("deleted", "true");
            if (localita != null && !localita.trim().isEmpty()) {
                redirectAttributes.addAttribute("localita", localita.trim());
            }
            return "redirect:/dashboard/prenotazioni";
        } catch (OperationException e) {
            model.addAttribute("error", e.getMessage());
            return "error";
        }
    }
}