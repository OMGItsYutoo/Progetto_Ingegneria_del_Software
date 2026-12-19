#!/bin/sh
set -e

WORKDIR="${1:-../rootCA}"
CONTAINER="${VAULT_CONTAINER:-ciuismeglchuan-vault}"

if [ ! -f "$WORKDIR/rootCA.crt" ] || [ ! -f "$WORKDIR/rootCA.key" ]; then
  echo "Errore: Root CA non trovata in '$WORKDIR'."
  echo "Esegui prima: ./vault/create-root-ca.sh \"$WORKDIR\""
  exit 1
fi

echo "=== 1. Copia del CSR da $CONTAINER ==="
docker exec -u vault "$CONTAINER" cat /tmp/pki_int.csr > "$WORKDIR/pki_int.csr"

echo "=== 2. Firma dell'Intermediate CA con la Root CA in $WORKDIR ==="
EXT_FILE="$WORKDIR/intermediate_ext.cnf"
printf 'basicConstraints=critical,CA:TRUE,pathlen:0\nkeyUsage=critical,keyCertSign,cRLSign\n' > "$EXT_FILE"

openssl x509 -req \
  -in "$WORKDIR/pki_int.csr" \
  -CA "$WORKDIR/rootCA.crt" \
  -CAkey "$WORKDIR/rootCA.key" \
  -CAcreateserial \
  -out "$WORKDIR/intermediate.cert.pem" \
  -days 1095 \
  -sha256 \
  -extfile "$EXT_FILE"

rm -f "$EXT_FILE"

echo "=== 3. Creazione bundle e caricamento in $CONTAINER ==="
cat "$WORKDIR/intermediate.cert.pem" "$WORKDIR/rootCA.crt" > "$WORKDIR/intermediate-bundle.pem"
docker exec -i -u vault "$CONTAINER" sh -c 'cat > /tmp/intermediate.cert.pem && chmod 600 /tmp/intermediate.cert.pem' < "$WORKDIR/intermediate-bundle.pem"

echo "Fatto! Intermediate CA firmata e caricata in $CONTAINER:/tmp/intermediate.cert.pem."
