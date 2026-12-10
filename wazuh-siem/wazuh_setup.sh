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

# 6. Pre-inizializza ar.conf nel volume wazuh_etc
echo "[*] Inizializzazione volumi e file ar.conf..."
docker compose up --build --no-start
docker compose run --rm --no-deps --entrypoint sh -u 0 wazuh.manager -c \
  "mkdir -p /var/ossec/etc/shared && touch /var/ossec/etc/shared/ar.conf && chown -R wazuh:wazuh /var/ossec/etc/shared"

# 7. Avvia l'intero stack SIEM
echo "[*] Avvio stack Wazuh SIEM..."
docker compose up -d

echo "[OK] Wazuh SIEM attivo su https://localhost:5601 (utente: ${INDEXER_USERNAME})"