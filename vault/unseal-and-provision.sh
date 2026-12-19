#!/bin/sh
set -e

export VAULT_ADDR="http://vault:8200"

# Prepara automaticamente il volume condiviso AppRole per l'utente non-root 'vault' (UID 100)
mkdir -p /vault/approle
chown vault:vault /vault/approle
chmod 700 /vault/approle

until vault status >/dev/null 2>&1 || [ $? -eq 2 ]; do
  sleep 1
done

# Attende che ceremony.sh abbia scritto le credenziali AppRole nel volume dedicato
while [ ! -s /vault/approle/approle_role_id ] || [ ! -s /vault/approle/approle_secret_id ]; do
  echo "In attesa delle credenziali AppRole in /vault/approle..."
  sleep 2
done

# Autenticazione AppRole (privilegi minimi, nessun Root Token)
ROLE_ID=$(cat /vault/approle/approle_role_id)
SECRET_ID=$(cat /vault/approle/approle_secret_id)
CLIENT_TOKEN=$(vault write -field=token auth/approle/login role_id="$ROLE_ID" secret_id="$SECRET_ID")
export VAULT_TOKEN="$CLIENT_TOKEN"

# Iniezione password DB in RAM (/run/secrets)
vault kv get -field=db_password secret/ciuismeglchuan/db > /run/secrets/db_password
vault kv get -field=db_password secret/ciuismeglchuan/db > /run/secrets/spring.datasource.password
vault kv get -field=db_root_password secret/ciuismeglchuan/db > /run/secrets/db_root_password
chmod 444 /run/secrets/db_password /run/secrets/spring.datasource.password /run/secrets/db_root_password

# Iniezione password Keycloak in RAM (/run/secrets)
vault kv get -field=kc_db_password secret/ciuismeglchuan/keycloak > /run/secrets/kc_db_password
vault kv get -field=kc_admin_password secret/ciuismeglchuan/keycloak > /run/secrets/kc_admin_password
vault kv get -field=oidc_client_secret secret/ciuismeglchuan/keycloak > /run/secrets/oidc_client_secret
chmod 444 /run/secrets/kc_db_password /run/secrets/kc_admin_password /run/secrets/oidc_client_secret

# Emissione certificato server (RSA 3072, 180gg) -> solo fullchain.crt + server.key in /certs
CERT_JSON=$(vault write -format=json pki_int/issue/ciuismeglchuan-server \
  common_name="${DOMAIN_NAME}" \
  alt_names="localhost" \
  ip_sans="127.0.0.1" \
  ttl="4320h")

CERT_PEM=$(printf '%s\n' "$CERT_JSON" | awk -F'"' '/"certificate":/ {print $4}')
CA_PEM=$(printf '%s\n' "$CERT_JSON" | awk -F'"' '/"issuing_ca":/ {print $4}')
KEY_PEM=$(printf '%s\n' "$CERT_JSON" | awk -F'"' '/"private_key":/ {print $4}')

printf '%b\n%b\n' "$CERT_PEM" "$CA_PEM" | sed '/^$/d' > /certs/fullchain.crt
printf '%b\n' "$KEY_PEM" | sed '/^$/d' > /certs/server.key

chown 0:33 /certs /certs/server.key
chown 0:0 /certs/fullchain.crt
chmod 750 /certs
chmod 644 /certs/fullchain.crt
chmod 440 /certs/server.key

# Revoca immediata del token AppRole temporaneo
vault token revoke -self >/dev/null
echo "Segreti DB in RAM e certificati TLS pronti per ciuismeglchuan."

# Mantiene montato il volume tmpfs in RAM
exec tail -f /dev/null