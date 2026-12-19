package database;

import entity.Prenotazione;
import exception.DAOException;
import exception.DBConnectionException;
import exception.OperationException;
import util.PrenotazioneDettaglio;
import java.util.Collections; 
import java.util.Locale;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

public class PrenotazioneDAO {

    private static final String BASE_DETTAGLIO_SELECT =
        "SELECT p.id, p.dataRitiro, p.dataConsegna, p.costoTotale, " +
        "c.nome AS clienteNome, c.cognome AS clienteCognome, c.email AS clienteEmail, " +
        "s.targa AS scooterTarga, s.cilindrata AS scooterCilindrata, " +
        "s.tipologia AS scooterTipologia, s.stato AS scooterStato, " +
        "a.localita AS agenziaLocalita, a.indirizzo AS agenziaIndirizzo, " +
        "GROUP_CONCAT(acc.descrizione ORDER BY acc.descrizione SEPARATOR ', ') AS accessori " +
        "FROM Prenotazioni p " +
        "JOIN ClientiRegistrati c ON p.clienteRegistratoId = c.id " +
        "JOIN Scooter s ON p.scooterTarga = s.targa " +
        "JOIN Agenzie a ON s.agenziaId = a.id " +
        "LEFT JOIN Prenotazioni_Accessori pa ON pa.prenotazioneId = p.id " +
        "LEFT JOIN Accessori acc ON acc.id = pa.accessorioId ";

    private static final String BASE_DETTAGLIO_GROUP_ORDER =
        "GROUP BY p.id, p.dataRitiro, p.dataConsegna, p.costoTotale, " +
        "c.nome, c.cognome, c.email, s.targa, s.cilindrata, s.tipologia, s.stato, " +
        "a.localita, a.indirizzo " +
        "ORDER BY p.dataRitiro DESC, p.id DESC";

    public static int createPrenotazione(Prenotazione prenotazione) throws DAOException, DBConnectionException {
        try {
            Connection conn = DBManager.getConnection();

            String query = "INSERT INTO Prenotazioni(`dataRitiro`, `dataConsegna`, `costoTotale`, `clienteRegistratoId`, `scooterTarga`) VALUES (?, ?, ?, ?, ?);"; //l'id viene generato ad autoincremento dal database

            try {
                PreparedStatement ps = conn.prepareStatement(query, java.sql.Statement.RETURN_GENERATED_KEYS);

                ps.setString(1, prenotazione.getDataRitiro());
                ps.setString(2, prenotazione.getDataConsegna());
                ps.setFloat(3, prenotazione.getCostoTotale());
                ps.setInt(4, prenotazione.getClienteRegistratoId());
                ps.setString(5,prenotazione.getScooterTarga());

                ps.executeUpdate();

                try (ResultSet generatedKeys = ps.getGeneratedKeys()) {
                    if (generatedKeys.next()) {
                        return generatedKeys.getInt(1); // <-- QUESTO È L'ID GENERATO
                    } else {
                        throw new DAOException("Inserimento prenotazione riuscito ma nessun ID generato ottenuto.");
                    }
                }
            } catch (SQLException e) {
                throw new DAOException("Errore scrittura Prenotazione");
            }
            finally {
                DBManager.closeConnection();
            }
        } catch (SQLException e) {
            throw new DBConnectionException("Errore connessione al database");
        }
    }

    public static Prenotazione readPrenotazione(){
        return  null;
    }

    public static int updatePrenotazione(){
        return 0;
    }

    public static int deletePrenotazione(){
        return 0;
    }

    public static List<PrenotazioneDettaglio> readAllPrenotazioniDettaglio(String localitaFilter) throws DAOException, DBConnectionException {
        List<PrenotazioneDettaglio> result = new ArrayList<>();
        boolean hasFilter = localitaFilter != null && !localitaFilter.trim().isEmpty();

        String query = BASE_DETTAGLIO_SELECT
            + (hasFilter ? "WHERE a.localita = ? " : "")
            + BASE_DETTAGLIO_GROUP_ORDER;

        try {
        Connection conn = DBManager.getConnection();
        try (PreparedStatement ps = conn.prepareStatement(query)) {
            if (hasFilter) {
                ps.setString(1, localitaFilter.trim());
            }
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    result.add(new PrenotazioneDettaglio(
                            rs.getInt("id"),
                            rs.getString("dataRitiro"),
                            rs.getString("dataConsegna"),
                            rs.getFloat("costoTotale"),
                            rs.getString("clienteNome"),
                            rs.getString("clienteCognome"),
                            rs.getString("clienteEmail"),
                            rs.getString("scooterTarga"),
                            rs.getInt("scooterCilindrata"),
                            rs.getString("scooterTipologia"),
                            rs.getString("scooterStato"),
                            rs.getString("agenziaLocalita"),
                            rs.getString("agenziaIndirizzo"),
                            rs.getString("accessori")
                    ));
                }
            }
        } catch (SQLException e) {
            throw new DAOException("Errore lettura prenotazioni");
        } finally {
            DBManager.closeConnection();
        }
    } catch (SQLException e) {
        throw new DBConnectionException("Errore connessione al database");
    }
    return result;
}


    public static List<String> readLocalitaAgenzie() throws DAOException, DBConnectionException {
        List<String> localita = new ArrayList<>();
        String query = "SELECT DISTINCT localita FROM Agenzie ORDER BY localita ASC";

        try {
            Connection conn = DBManager.getConnection();
            try (PreparedStatement ps = conn.prepareStatement(query);
                ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    localita.add(rs.getString("localita"));
                }
            } catch (SQLException e) {
                throw new DAOException("Errore lettura localita agenzie");
            } finally {
                DBManager.closeConnection();
            }
        } catch (SQLException e) {
            throw new DBConnectionException("Errore connessione al database");
        }
        return localita;
    }

    public static int deletePrenotazioneById(int id) throws DAOException, DBConnectionException {
        String query = "DELETE FROM Prenotazioni WHERE id = ?";

        try {
            Connection conn = DBManager.getConnection();
            try (PreparedStatement ps = conn.prepareStatement(query)) {
                ps.setInt(1, id);
                return ps.executeUpdate();
            } catch (SQLException e) {
                throw new DAOException("Errore eliminazione prenotazione");
            } finally {
                DBManager.closeConnection();
            }
        } catch (SQLException e) {
            throw new DBConnectionException("Errore connessione al database");
        }
    }

    public static String readLocalitaByPrenotazioneId(int id) throws DAOException, DBConnectionException {
        String query = "SELECT a.localita " +
                       "FROM Prenotazioni p " +
                       "JOIN Scooter s ON p.scooterTarga = s.targa " +
                       "JOIN Agenzie a ON s.agenziaId = a.id " +
                       "WHERE p.id = ?";

        try {
            Connection conn = DBManager.getConnection();
            try (PreparedStatement ps = conn.prepareStatement(query)) {
                ps.setInt(1, id);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        return rs.getString("localita");
                    }
                    return null;
                }
            } catch (SQLException e) {
                throw new DAOException("Errore lettura località della prenotazione");
            } finally {
                DBManager.closeConnection();
            }
        } catch (SQLException e) {
            throw new DBConnectionException("Errore connessione al database");
        }
    }

    public static int deletePrenotazioneByIdAndLocalita(int id, String localita) throws DAOException, DBConnectionException {
        String query = "DELETE p FROM Prenotazioni p " +
                       "JOIN Scooter s ON p.scooterTarga = s.targa " +
                       "JOIN Agenzie a ON s.agenziaId = a.id " +
                       "WHERE p.id = ? AND LOWER(a.localita) = LOWER(?)";

        try {
            Connection conn = DBManager.getConnection();
            try (PreparedStatement ps = conn.prepareStatement(query)) {
                ps.setInt(1, id);
                ps.setString(2, localita.trim());
                return ps.executeUpdate();
            } catch (SQLException e) {
                throw new DAOException("Errore eliminazione prenotazione per località");
            } finally {
                DBManager.closeConnection();
            }
        } catch (SQLException e) {
            throw new DBConnectionException("Errore connessione al database");
        }
    }

    public static List<PrenotazioneDettaglio> readPrenotazioniDettaglioByLocalitaList(List<String> localitaList)
            throws DAOException, DBConnectionException {
        List<PrenotazioneDettaglio> result = new ArrayList<>();
        if (localitaList == null || localitaList.isEmpty()) {
            return result;
        }

        String placeholders = String.join(", ", Collections.nCopies(localitaList.size(), "?"));
        String query = BASE_DETTAGLIO_SELECT
                + "WHERE LOWER(a.localita) IN (" + placeholders + ") "
                + BASE_DETTAGLIO_GROUP_ORDER;

        try {
            Connection conn = DBManager.getConnection();
            try (PreparedStatement ps = conn.prepareStatement(query)) {
                for (int i = 0; i < localitaList.size(); i++) {
                    ps.setString(i + 1, localitaList.get(i).trim().toLowerCase(Locale.ROOT));
                }
                try (ResultSet rs = ps.executeQuery()) {
                    while (rs.next()) {
                        result.add(new PrenotazioneDettaglio(
                                rs.getInt("id"),
                                rs.getString("dataRitiro"),
                                rs.getString("dataConsegna"),
                                rs.getFloat("costoTotale"),
                                rs.getString("clienteNome"),
                                rs.getString("clienteCognome"),
                                rs.getString("clienteEmail"),
                                rs.getString("scooterTarga"),
                                rs.getInt("scooterCilindrata"),
                                rs.getString("scooterTipologia"),
                                rs.getString("scooterStato"),
                                rs.getString("agenziaLocalita"),
                                rs.getString("agenziaIndirizzo"),
                                rs.getString("accessori")
                        ));
                    }
                }
            } catch (SQLException e) {
                throw new DAOException("Errore lettura prenotazioni per elenco localitÃ");
            } finally {
                DBManager.closeConnection();
            }
        } catch (SQLException e) {
            throw new DBConnectionException("Errore connessione al database");
        }
        return result;
    }



}
