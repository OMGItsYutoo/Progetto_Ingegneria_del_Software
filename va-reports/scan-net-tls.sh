#!/usr/bin/env bash
set -euo pipefail

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$BASE_DIR")"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
OUT_DIR="${BASE_DIR}/net_tls_${TIMESTAMP}"
mkdir -p "$OUT_DIR"

DOMAIN_NAME="ciuismeglchuan.it"
if [ -f "${PROJECT_DIR}/.env" ]; then
  ENV_DOMAIN=$(grep -E '^DOMAIN_NAME=' "${PROJECT_DIR}/.env" | cut -d'=' -f2- | tr -d '"' | tr -d "'" || true)
  [ -n "$ENV_DOMAIN" ] && DOMAIN_NAME="$ENV_DOMAIN"
fi

# 1. Rileva rete Docker e IP interno di Apache
APACHE_CONTAINER="ciuismeglchuan-apache"
APACHE_NET=$(docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}}{{"\n"}}{{end}}' "$APACHE_CONTAINER" | head -n 1)
APACHE_IP=$(docker inspect -f "{{(index .NetworkSettings.Networks \"${APACHE_NET}\").IPAddress}}" "$APACHE_CONTAINER")

if [ -z "$APACHE_NET" ] || [ -z "$APACHE_IP" ]; then
  echo "Errore: impossibile rilevare rete o IP di ${APACHE_CONTAINER}." >&2
  exit 1
fi

echo "=== [1/2] Avvio testssl.sh su ${DOMAIN_NAME} (${APACHE_IP}:8443 via ${APACHE_NET}) ==="
docker run --rm \
  --network "$APACHE_NET" \
  --add-host "${DOMAIN_NAME}:${APACHE_IP}" \
  -v "${OUT_DIR}:/reports" \
  ghcr.io/testssl/testssl.sh:latest \
  --logfile "/reports/testssl_${TIMESTAMP}.txt" \
  --htmlfile "/reports/testssl_${TIMESTAMP}.html" \
  "https://${DOMAIN_NAME}:8443" || true

# 2. Determina l'IP pubblico target per Nmap
TARGET_IP="${1:-}"
if [ -z "$TARGET_IP" ]; then
  TARGET_IP=$(getent ahostsv4 "$DOMAIN_NAME" 2>/dev/null | awk 'NR==1{print $1}' || true)
fi
if [ -z "$TARGET_IP" ]; then
  TARGET_IP=$(curl -s --max-time 5 https://checkip.amazonaws.com || true)
fi

if [ -z "$TARGET_IP" ]; then
  echo "Errore: impossibile determinare l'IP pubblico. Passalo come argomento: $0 <EC2_PUBLIC_IP>" >&2
  exit 1
fi

echo ""
echo "=== [2/2] Avvio Nmap su IP pubblico ${TARGET_IP} (${DOMAIN_NAME}) ==="
NMAP_OUT="${OUT_DIR}/nmap_surface_${TIMESTAMP}.txt"
NMAP_PORTS="21,22,25,53,80,110,143,443,445,3306,3389,5432,5601,6379,8080,8200,8443,9200,27017"

if command -v nmap >/dev/null 2>&1; then
  nmap -Pn -sV --version-light -sC -p "$NMAP_PORTS" "$TARGET_IP" -oN "$NMAP_OUT"
else
  docker run --rm \
    -v "${OUT_DIR}:/reports" \
    instrumentisto/nmap \
    -Pn -sV --version-light -sC -p "$NMAP_PORTS" "$TARGET_IP" \
    -oN "/reports/nmap_surface_${TIMESTAMP}.txt"
fi

echo ""
echo "Scansione completata. Report salvati in: ${OUT_DIR}"
ls -lh "$OUT_DIR"
