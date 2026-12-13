#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

UNIT_SRC="./systemd/docker-egress-filter.service"
RSYSLOG_SRC="./rsyslog/10-outbound-anomaly.conf"
LOG_FILE="/var/log/outbound-anomaly.log"

# 1. Fail-fast se mancano gli asset dichiarativi nel repository
if [ ! -f "${UNIT_SRC}" ] || [ ! -f "${RSYSLOG_SRC}" ]; then
  echo "[ERRORE] File dichiarativi mancanti (${UNIT_SRC} o ${RSYSLOG_SRC})." >&2
  exit 1
fi

# 2. Installa i file dichiarativi con permessi restrittivi (root:root 0644)
echo "[*] Installazione unit systemd e regola rsyslog..."
sudo install -o root -g root -m 0644 "${UNIT_SRC}" /etc/systemd/system/docker-egress-filter.service
sudo install -o root -g root -m 0644 "${RSYSLOG_SRC}" /etc/rsyslog.d/10-outbound-anomaly.conf

# 3. Prepara il file di log letto in sola lettura da Wazuh
if [ ! -f "${LOG_FILE}" ]; then
  sudo install -o root -g root -m 0644 /dev/null "${LOG_FILE}"
fi

# 4. Applica e attiva il filtro DOCKER-USER e rsyslog (idempotente)
echo "[*] Attivazione docker-egress-filter.service e riavvio rsyslog..."
sudo systemctl daemon-reload
sudo systemctl enable docker-egress-filter.service
sudo systemctl restart docker-egress-filter.service
sudo systemctl restart rsyslog

echo "[OK] Regole attive nella catena DOCKER-USER:"
sudo iptables -L DOCKER-USER -v -n

# 5. Test opzionale end-to-end del DROP con flag --test
if [ "${1:-}" = "--test" ]; then
  echo "[*] Test reale del DROP (connessione in uscita non autorizzata verso 1.1.1.1:8080)..."
  TARGET_CID=$(docker ps --format '{{.Names}}' | grep -E '^(app|ciuismeglchuan-app)$' | head -n 1 || true)
  if [ -z "${TARGET_CID}" ]; then
    echo "[!] Container app non in esecuzione, avvio container effimero per il test..."
    docker run --rm curlimages/curl:8.11.1 -m 3 http://1.1.1.1:8080 >/dev/null 2>&1 || true
  else
    docker exec "${TARGET_CID}" curl -m 3 http://1.1.1.1:8080 >/dev/null 2>&1 || true
  fi
  sleep 1
  echo "[*] Ultime righe in ${LOG_FILE}:"
  sudo tail -n 3 "${LOG_FILE}"
fi