#!/bin/sh
set -e

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
OUT_DIR="${BASE_DIR}/trivy_${TIMESTAMP}"
SUMMARY_FILE="${OUT_DIR}/00_SUMMARY_ALL_IMAGES.txt"
CACHE_DIR="/tmp/trivy-cache-$$"

cleanup() {
  rm -rf "$CACHE_DIR"
}
trap cleanup EXIT

mkdir -p "$OUT_DIR" "$CACHE_DIR"

echo "=== Vulnerability Assessment Trivy (${TIMESTAMP}) ===" | tee "$SUMMARY_FILE"

for IMG in $(docker ps --format "{{.Image}}" | sort -u); do
  SAFE_NAME=$(printf '%s' "$IMG" | tr '/:@' '___')
  REPORT_FILE="${OUT_DIR}/trivy_${SAFE_NAME}.txt"

  echo "" | tee -a "$SUMMARY_FILE"
  echo "============================================================" | tee -a "$SUMMARY_FILE"
  echo "IMMAGINE: $IMG" | tee -a "$SUMMARY_FILE"
  echo "============================================================" | tee -a "$SUMMARY_FILE"

  docker run --rm \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v "${OUT_DIR}:/reports" \
    -v "${CACHE_DIR}:/root/.cache" \
    aquasec/trivy:latest image \
    --severity HIGH,CRITICAL \
    --format table \
    -o "/reports/trivy_${SAFE_NAME}.txt" \
    "$IMG"

  cat "$REPORT_FILE" >> "$SUMMARY_FILE"
done

echo ""
echo "Scansione completata. File salvati in: $OUT_DIR"