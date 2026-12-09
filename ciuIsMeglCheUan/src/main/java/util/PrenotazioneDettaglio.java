package util;
 
public class PrenotazioneDettaglio {
    private final int id;
    private final String dataRitiro;
    private final String dataConsegna;
    private final float costoTotale;
    private final String clienteNome;
    private final String clienteCognome;
    private final String clienteEmail;
    private final String scooterTarga;
    private final int scooterCilindrata;
    private final String scooterTipologia;
    private final String scooterStato;
    private final String agenziaLocalita;
    private final String agenziaIndirizzo;
    private final String accessoriDescrizione;
 
    public PrenotazioneDettaglio(
            int id, String dataRitiro, String dataConsegna, float costoTotale,
            String clienteNome, String clienteCognome, String clienteEmail,
            String scooterTarga, int scooterCilindrata, String scooterTipologia, String scooterStato,
            String agenziaLocalita, String agenziaIndirizzo, String accessoriDescrizione) {
                
        this.id = id;
        this.dataRitiro = dataRitiro;
        this.dataConsegna = dataConsegna;
        this.costoTotale = costoTotale;
        this.clienteNome = clienteNome;
        this.clienteCognome = clienteCognome;
        this.clienteEmail = clienteEmail;
        this.scooterTarga = scooterTarga;
        this.scooterCilindrata = scooterCilindrata;
        this.scooterTipologia = scooterTipologia;
        this.scooterStato = scooterStato;
        this.agenziaLocalita = agenziaLocalita;
        this.agenziaIndirizzo = agenziaIndirizzo;
        this.accessoriDescrizione = (accessoriDescrizione != null && !accessoriDescrizione.isBlank())
                ? accessoriDescrizione
                : "Nessuno";
    }
 
    public int getId() { return id; }
    public String getDataRitiro() { return dataRitiro; }
    public String getDataConsegna() { return dataConsegna; }
    public float getCostoTotale() { return costoTotale; }
    public String getClienteNome() { return clienteNome; }
    public String getClienteCognome() { return clienteCognome; }
    public String getClienteEmail() { return clienteEmail; }
    public String getScooterTarga() { return scooterTarga; }
    public int getScooterCilindrata() { return scooterCilindrata; }
    public String getScooterTipologia() { return scooterTipologia; }
    public String getScooterStato() { return scooterStato; }
    public String getAgenziaLocalita() { return agenziaLocalita; }
    public String getAgenziaIndirizzo() { return agenziaIndirizzo; }
    public String getAccessoriDescrizione() { return accessoriDescrizione; }
}