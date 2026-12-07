#!/bin/sh
set -e

export VAULT_ADDR="http://127.0.0.1:8200"

echo "=== 1. INIZIALIZZAZIONE SHAMIR (3 SHARES, SOGLIA 2) ==="
INIT_OUT=$(vault operator init -key-shares=3 -key-threshold=2)

KEY1=$(printf '%s\n' "$INIT_OUT" | grep 'Unseal Key 1:' | awk '{print $NF}')
KEY2=$(printf '%s\n' "$INIT_OUT" | grep 'Unseal Key 2:' | awk '{print $NF}')
KEY3=$(printf '%s\n' "$INIT_OUT" | grep 'Unseal Key 3:' | awk '{print $NF}')
ROOT_TOKEN=$(printf '%s\n' "$INIT_OUT" | grep 'Initial Root Token:' | awk '{print $NF}')

echo ""
echo "Distribuite subito queste 3 chiavi (una a testa, NON salvatele nel repo):"
echo "  Membro 1 -> $KEY1"
echo "  Membro 2 -> $KEY2"
echo "  Membro 3 -> $KEY3"
echo ""

# Unseal temporaneo per configurare PKI, KV e AppRole
vault operator unseal "$KEY1" >/dev/null
vault operator unseal "$KEY2" >/dev/null
vault login "$ROOT_TOKEN" >/dev/null

echo "=== 2. CONFIGURAZIONE KV v2 (CREDENZIALI DB CIUISMEGLCHUAN) ==="
vault secrets enable -path=secret kv-v2
DB_PASS=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24)
DB_ROOT_PASS=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24)
vault kv put secret/ciuismeglchuan/db \
  db_password="$DB_PASS" \
  db_root_password="$DB_ROOT_PASS"

KC_DB_PASS=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24)
KC_ADMIN_PASS=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24)
OIDC_SECRET=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32)

vault kv put secret/ciuismeglchuan/keycloak \
  kc_db_password="$KC_DB_PASS" \
  kc_admin_password="$KC_ADMIN_PASS" \
  oidc_client_secret="$OIDC_SECRET"

echo "=== 3. CONFIGURAZIONE PKI (SOLO INTERMEDIATE CA 4096 -> LEAF 3072) ==="
echo "Nota: la Root CA è esterna/offline e NON viene generata né salvata in Vault."
vault secrets enable -path=pki_int pki
vault secrets tune -max-lease-ttl=26280h pki_int
vault write -field=csr pki_int/intermediate/generate/internal \
  common_name="Ciuismeglchuan Intermediate CA" \
  organization="CiuismeglchuanProject" \
  country="IT" \
  key_type="rsa" \
  key_bits=4096 > /vault/file/pki_int.csr

if [ ! -f /vault/file/intermediate.cert.pem ]; then
  echo ""
  echo ">>> AZIONE RICHIESTA (OFFLINE ROOT CA) <<<"
  echo "1. Copia /vault/file/pki_int.csr sulla macchina offline della Root CA."
  echo "2. Firma il CSR con la Root CA esterna, ad esempio:"
  echo "   openssl x509 -req -in pki_int.csr -CA rootCA.crt -CAkey rootCA.key -CAcreateserial -out intermediate.cert.pem -days 1095 -sha256 -extfile <(printf 'basicConstraints=critical,CA:TRUE,pathlen:0\nkeyUsage=critical,keyCertSign,cRLSign')"
  echo "3. Concatena la catena (cat intermediate.cert.pem rootCA.crt > intermediate-bundle.pem) e copiala in /vault/file/intermediate.cert.pem."
  echo ""
  while [ ! -f /vault/file/intermediate.cert.pem ]; do
    sleep 3
  done
fi

vault write pki_int/intermediate/set-signed certificate=@/vault/file/intermediate.cert.pem
rm -f /vault/file/pki_int.csr

vault write pki_int/roles/ciuismeglchuan-server \
  allowed_domains="${DOMAIN_NAME}" \
  allow_bare_domains=true \
  allow_subdomains=true \
  allow_localhost=true \
  allow_ip_sans=true \
  key_type="rsa" \
  key_bits=3072 \
  max_ttl="4320h" \
  server_flag=true \
  client_flag=false

echo "=== 4. CREAZIONE POLICY E APPROLE (LEAST PRIVILEGE) ==="
cat << 'POLICY' | vault policy write runtime-provisioner -
path "secret/data/ciuismeglchuan/db" {
  capabilities = ["read"]
}
path "pki_int/issue/ciuismeglchuan-server" {
  capabilities = ["create", "update"]
}
path "secret/data/ciuismeglchuan/keycloak" {
  capabilities = ["read"]
}
POLICY

vault auth enable approle
vault write auth/approle/role/provisioner \
  token_policies="runtime-provisioner" \
  token_ttl="10m" \
  token_max_ttl="15m"

ROLE_ID=$(vault read -field=role_id auth/approle/role/provisioner/role-id)
SECRET_ID=$(vault write -f -field=secret_id auth/approle/role/provisioner/secret-id)

printf '%s' "$ROLE_ID" > /vault/file/approle_role_id
printf '%s' "$SECRET_ID" > /vault/file/approle_secret_id
chmod 600 /vault/file/approle_role_id /vault/file/approle_secret_id

echo "=== 5. REVOCA DEL ROOT TOKEN ==="
vault token revoke -self
echo "Cerimonia completata. Root Token revocato."