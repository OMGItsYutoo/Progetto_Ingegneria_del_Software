#!/usr/bin/env bash
set -euo pipefail

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$BASE_DIR")"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
OUT_DIR="${BASE_DIR}/zap_${TIMESTAMP}"
mkdir -p "$OUT_DIR"

DOMAIN_NAME="ciuismeglchuan.it"
if [ -f "${PROJECT_DIR}/.env" ]; then
  ENV_DOMAIN=$(grep -E '^DOMAIN_NAME=' "${PROJECT_DIR}/.env" | cut -d'=' -f2- | tr -d '"' | tr -d "'" || true)
  [ -n "$ENV_DOMAIN" ] && DOMAIN_NAME="$ENV_DOMAIN"
fi

TARGET_URL="https://${DOMAIN_NAME}"
echo "=== Avvio OWASP ZAP Baseline Scan su ${TARGET_URL} ==="

# zap-baseline.py esce con codice 2 in presenza di WARN: '|| true' evita l'interruzione dello script
docker run --rm \
  -v "${OUT_DIR}:/zap/wrk:rw" \
  ghcr.io/zaproxy/zaproxy:stable zap-baseline.py \
  -t "$TARGET_URL" \
  -m 3 \
  -r "zap_baseline_${TIMESTAMP}.html" \
  -J "zap_baseline_${TIMESTAMP}.json" \
  -w "zap_baseline_${TIMESTAMP}.md" || true

echo ""
echo "Scansione ZAP completata. Report salvati in: ${OUT_DIR}"
ls -lh "$OUT_DIR"
