#!/bin/sh
set -e

# Script per generare una Root CA esterna allo stack Docker.

OUT_DIR="${1:-../rootCA}"
mkdir -p "$OUT_DIR"

if [ ! -f "$OUT_DIR/rootCA.key" ]; then
  echo "=== Generazione Root CA (RSA 4096) in $OUT_DIR ==="
  openssl genrsa -out "$OUT_DIR/rootCA.key" 4096
  chmod 600 "$OUT_DIR/rootCA.key"

  openssl req -x509 -new -nodes \
    -key "$OUT_DIR/rootCA.key" \
    -sha256 -days 3650 \
    -subj "/C=IT/O=CiuismeglchuanProject/CN=Ciuismeglchuan Root CA" \
    -out "$OUT_DIR/rootCA.crt"
  echo "Root CA creata: $OUT_DIR/rootCA.crt (chiave privata: $OUT_DIR/rootCA.key)"
else
  echo "Root CA già presente in $OUT_DIR."
fi
