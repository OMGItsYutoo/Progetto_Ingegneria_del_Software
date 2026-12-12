#!/usr/bin/env bash
set -u

# ==================== CONFIGURAZIONE ====================
BASE_URL="${BASE_URL:-https://ciuismeglchuan.it}"
REALM="${REALM:-ciuismeglchuan}"
CLIENT_ID="${CLIENT_ID:-spring-pep}"

# Opzionali (puoi passarli anche da riga di comando: JSESS=... REAL_KC_USER=... ./test-siem-rules.sh)
REAL_KC_USER="${REAL_KC_USER:-}"       # Username reale in Keycloak (necessario per 100102 Brute Force lock)
JSESS="${JSESS:-}"                     # Cookie JSESSIONID di un utente base loggato (per 100107-100113)
PROTECTED_PATH="${PROTECTED_PATH:-/agencies}"  # Rotta protetta da UMA PEP (per 100109/100111)
ADMIN_PATH="${ADMIN_PATH:-/admin}"             # Rotta riservata admin che dà 403 al ruolo base (per 100107/100113)
VAULT_TOKEN="${VAULT_TOKEN:-}"         # Root/admin token Vault (solo se l'audit su stdout non è ancora attivo)
# ========================================================

cleanup() {
  docker unpause ciuismeglchuan-keycloak ciuismeglchuan >/dev/null 2>&1 || true
}
trap cleanup EXIT INT TERM

START_LINE=$(docker exec wazuh-manager sh -c 'wc -l < /var/ossec/logs/alerts/alerts.json 2>/dev/null || echo 0' | tr -d ' ')
echo "=== Avvio suite test SIEM (baseline alerts.json riga: $START_LINE) ==="

# --------------------------------------------------------
echo "[1/5] Test Apache CIS Hardening (100116), WAF (100101, 100112) e 404 Busting (100118, 100119)..."
curl -k -s -o /dev/null "$BASE_URL/.env"
curl -k -s -o /dev/null -X TRACE "$BASE_URL/"

for i in $(seq 1 6); do
  curl -k -s -o /dev/null "$BASE_URL/?q=%27%20OR%201%3D1--"
done

for i in $(seq 1 9); do
  curl -k -s -o /dev/null "$BASE_URL/static/inesistente-siem-$i.js"
done

# --------------------------------------------------------
echo "[2/5] Test Keycloak Login Error (100103), Password Spraying (100114) e Brute Force (100102)..."
KC_TEST_USER="${REAL_KC_USER:-utente_finto_siem}"
for i in $(seq 1 7); do
  curl -k -s -o /dev/null \
    -d "client_id=$CLIENT_ID" \
    -d "username=$KC_TEST_USER" \
    -d "password=PasswordErrata_$i" \
    -d "grant_type=password" \
    "$BASE_URL/auth/realms/$REALM/protocol/openid-connect/token"
done
if [ -z "$REAL_KC_USER" ]; then
  echo "      (Nota: REAL_KC_USER non impostato -> 100102 richiede un username esistente nel realm)"
fi

# --------------------------------------------------------
echo "[3/5] Test HashiCorp Vault Audit (100104, 100105) e Database Auth Failure (100106)..."
if [ -n "$VAULT_TOKEN" ]; then
  docker exec -e VAULT_ADDR='http://127.0.0.1:8200' -e VAULT_TOKEN="$VAULT_TOKEN" \
    ciuismeglchuan-vault vault audit enable -path=stdout_siem file file_path=stdout >/dev/null 2>&1 || true
fi
docker exec -e VAULT_ADDR='http://127.0.0.1:8200' -e VAULT_TOKEN='hvs.token-finto-siem' \
  ciuismeglchuan-vault vault kv get secret/data/db >/dev/null 2>&1 || true

docker exec -e PGPASSWORD=password_sbagliata ciuismeglchuan-keycloak-db \
  psql -U postgres -c "SELECT 1;" >/dev/null 2>&1 || true
docker exec ciuismeglchuan-mysql \
  mysql -u root -ppassword_sbagliata -e "SELECT 1;" >/dev/null 2>&1 || true

# --------------------------------------------------------
echo "[4/5] Test Spring Boot PEP (100107-100111, 100113, 100115)..."
COOKIE_HDR=()
[ -n "$JSESS" ] && COOKIE_HDR=(-H "Cookie: JSESSIONID=$JSESS")

# 100108 (Default-Deny) + 100115 (5 hit in 30s -> Forced Browsing)
for i in $(seq 1 6); do
  curl -k -s -o /dev/null "${COOKIE_HDR[@]}" "$BASE_URL/api/risorsa-non-censita-siem-$i"
done

if [ -n "$JSESS" ]; then
  # 100107 (UMA Access Denied) + 100113 (4 hit in 60s -> Probing + Active Response)
  for i in $(seq 1 5); do
    curl -k -s -o /dev/null "${COOKIE_HDR[@]}" "$BASE_URL$ADMIN_PATH"
  done

  # 100109 (Fail-Closed UMA) + 100111 (Errore navbar UMA)
  docker pause ciuismeglchuan-keycloak >/dev/null
  curl -k -s -o /dev/null "${COOKIE_HDR[@]}" "$BASE_URL$PROTECTED_PATH"
  docker unpause ciuismeglchuan-keycloak >/dev/null
else
  echo "      (Nota: JSESS non impostato -> saltati test autenticati 100107, 100109, 100111, 100113)"
fi

# --------------------------------------------------------
echo "[5/5] Test Apache Upstream 502/503 (100117)..."
docker pause ciuismeglchuan >/dev/null
curl -k -s -o /dev/null "$BASE_URL/"
docker unpause ciuismeglchuan >/dev/null

# --------------------------------------------------------
echo ""
echo "Attendo 5 secondi che Wazuh indicizzi gli ultimi eventi..."
sleep 5

echo "==================== RISULTATI TEST SIEM ===================="
FIRED_IDS=$(docker exec wazuh-manager tail -n +"$((START_LINE + 1))" /var/ossec/logs/alerts/alerts.json \
  | grep -oE '"id":"1001[0-9]{2}"' | sort -u)

RULES=(
  "100101:WAF ModSecurity blocco 403"
  "100102:Keycloak Brute Force lock"
  "100103:Keycloak LOGIN_ERROR"
  "100104:Vault Audit response"
  "100105:Vault permission denied"
  "100106:Database authentication failed"
  "100107:Spring PEP UMA Access Denied"
  "100108:Spring PEP Default-Deny"
  "100109:Spring PEP Fail-Closed"
  "100110:Spring OIDC sessione revocata (richiede logout da Keycloak)"
  "100111:Spring PEP errore navbar UMA"
  "100112:Correlazione WAF scan (5x 100101) + SOAR"
  "100113:Correlazione PEP probing (4x 100107) + SOAR"
  "100114:Correlazione Password Spraying (6x 100103)"
  "100115:Correlazione Forced Browsing (5x 100108)"
  "100116:Apache CIS Hardening 403"
  "100117:Apache Upstream 502/503"
  "100118:Apache Access Log 404"
  "100119:Correlazione Directory Busting (8x 100118)"
)

for entry in "${RULES[@]}"; do
  id="${entry%%:*}"
  desc="${entry#*:}"
  if echo "$FIRED_IDS" | grep -q "\"$id\""; then
    printf "  [OK]       %s - %s\n" "$id" "$desc"
  else
    printf "  [MANCANTE] %s - %s\n" "$id" "$desc"
  fi
done

echo ""
echo "=== Ultime righe Active Response / SOAR ==="
docker exec wazuh-manager tail -n 5 /var/ossec/logs/active-responses.log 2>/dev/null || true
