#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

# 1. Verifica che esista .env
if [ ! -f .env ]; then
  cp .env.example .env
  echo "[!] Creato .env da .env.example. Personalizza le password in .env e rilancia il script."
  exit 1
fi

set -a
. ./.env
set +a

# Fail-fast se mancano le variabili SMTP in .env
: "${SMTP_HOST:?Variabile SMTP_HOST mancante in .env}"
: "${SMTP_PORT:=465}"
: "${SMTP_USER:?Variabile SMTP_USER mancante in .env}"
: "${SMTP_PASS:?Variabile SMTP_PASS mancante in .env}"
: "${ALERT_TO:=${SMTP_USER}}"

# 2. Parametro kernel per OpenSearch / Wazuh Indexer
CURRENT_MAP_COUNT=$(sysctl -n vm.max_map_count 2>/dev/null || echo 0)
if [ "$CURRENT_MAP_COUNT" -lt 262144 ]; then
  echo "[*] Impostazione vm.max_map_count=262144..."
  sudo sysctl -w vm.max_map_count=262144
fi

# 3. Genera i certificati TLS se assenti
if [ ! -d config/wazuh_indexer_ssl_certs ]; then
  echo "[*] Generazione certificati TLS..."
  docker compose -f generate-indexer-certs.yml run --rm generator
fi

# 4. Pre-popola i file dai template PRIMA di qualsiasi docker compose run
sed -e "s|\${API_USERNAME}|${API_USERNAME}|g" \
    -e "s|\${API_PASSWORD}|${API_PASSWORD}|g" \
    config/wazuh_dashboard/wazuh.yml.template > config/wazuh_dashboard/wazuh.yml

cp config/wazuh_indexer/internal_users.yml.template config/wazuh_indexer/internal_users.yml

# 5. Calcola gli hash bcrypt e sovrascrive internal_users.yml con i valori reali
echo "[*] Calcolo hash bcrypt per Indexer e Dashboard..."
INDEXER_HASH=$(docker compose run --rm --no-deps --entrypoint sh wazuh.indexer -c \
  "JAVA_HOME=/usr/share/wazuh-indexer/jdk /usr/share/wazuh-indexer/plugins/opensearch-security/tools/hash.sh -p '${INDEXER_PASSWORD}'" | tail -n 1 | tr -d '\r')

DASHBOARD_HASH=$(docker compose run --rm --no-deps --entrypoint sh wazuh.indexer -c \
  "JAVA_HOME=/usr/share/wazuh-indexer/jdk /usr/share/wazuh-indexer/plugins/opensearch-security/tools/hash.sh -p '${DASHBOARD_PASSWORD}'" | tail -n 1 | tr -d '\r')

sed -e "s|\${INDEXER_PASSWORD_HASH}|${INDEXER_HASH}|g" \
    -e "s|\${DASHBOARD_PASSWORD_HASH}|${DASHBOARD_HASH}|g" \
    config/wazuh_indexer/internal_users.yml.template > config/wazuh_indexer/internal_users.yml

# 6. Pre-inizializza ar.conf e allinea i permessi di custom-email al GID wazuh
if [ ! -f config/wazuh_manager/integrations/custom-email ]; then
  echo "[ERRORE] File regolare mancante: config/wazuh_manager/integrations/custom-email" >&2
  exit 1
fi

echo "[*] Inizializzazione volumi, ar.conf e permessi integrazione email..."
docker compose up --build --no-start
docker compose run --rm --no-deps --entrypoint sh -u 0 wazuh.manager -c \
  "mkdir -p /var/ossec/etc/shared && touch /var/ossec/etc/shared/ar.conf && chown -R wazuh:wazuh /var/ossec/etc/shared"

WAZUH_IMG=$(docker compose config --images | grep manager | head -n 1)
WAZUH_GID=$(docker run --rm --entrypoint id "$WAZUH_IMG" -g wazuh | tr -d '\r')
sudo chown "root:${WAZUH_GID}" config/wazuh_manager/integrations/custom-email
sudo chmod 0750 config/wazuh_manager/integrations/custom-email

# 7. Avvia l'intero stack SIEM
echo "[*] Avvio stack Wazuh SIEM..."
docker compose up -d

# Test opzionale invio email con flag --test
if [ "${1:-}" = "--test" ]; then
  echo "[*] Invio alert di test a ${ALERT_TO}..."
  docker compose exec -T wazuh.manager bash -c '
    set -e
    TMP_ALERT=$(mktemp /tmp/wazuh_alert_XXXXXX.json)
    trap "rm -f \"${TMP_ALERT}\"" EXIT
    cat > "${TMP_ALERT}" <<JSON
{"timestamp":"2026-12-13T20:35:00Z","rule":{"id":"100210","level":12,"description":"Test Outbound Anomaly Alert","mitre":{"id":["T1041"]}},"agent":{"name":"aws-ec2-host"},"data":{"srcip":"172.20.0.5","dstip":"8.8.8.8","dstport":"4444"},"full_log":"OUTBOUND_ANOMALY_BLOCKED DST=8.8.8.8 DPT=4444"}
JSON
    /var/ossec/integrations/custom-email "${TMP_ALERT}"
  '
fi

echo "[OK] Wazuh SIEM attivo su https://localhost:5601 (utente: ${INDEXER_USERNAME})"