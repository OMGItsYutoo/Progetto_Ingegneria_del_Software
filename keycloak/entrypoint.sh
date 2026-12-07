#!/bin/sh
set -e

[ -f /run/secrets/kc_db_password ] && export KC_DB_PASSWORD="$(tr -d '\r' < /run/secrets/kc_db_password)"
[ -f /run/secrets/kc_admin_password ] && export KC_BOOTSTRAP_ADMIN_PASSWORD="$(tr -d '\r' < /run/secrets/kc_admin_password)"

if [ ! -f /opt/keycloak/realm-template.json ]; then
  echo "WARN: /opt/keycloak/realm-template.json non trovato, salto import realm" >&2
elif [ ! -f /run/secrets/oidc_client_secret ]; then
  echo "WARN: /run/secrets/oidc_client_secret non trovato, salto import realm" >&2
else
  OIDC_SECRET="$(tr -d '\r' < /run/secrets/oidc_client_secret)"
  APP_PASS="$(tr -d '\r\n' < /run/secrets/app_test_password)"
  DOMAIN="${DOMAIN_NAME:-localhost}"

  while IFS= read -r line || [ -n "$line" ]; do
    line="$(printf '%s' "$line" | tr -d '\r')"
    case "$line" in
      *__OIDC_CLIENT_SECRET__*)
        line="${line%%__OIDC_CLIENT_SECRET__*}${OIDC_SECRET}${line#*__OIDC_CLIENT_SECRET__}"
        ;;
      *__APP_TEST_PASSWORD__*)
        line="${line%%__APP_TEST_PASSWORD__*}${APP_PASS}${line#*__APP_TEST_PASSWORD__}"
        ;;
      *__DOMAIN_NAME__*)
        line="${line%%__DOMAIN_NAME__*}${DOMAIN}${line#*__DOMAIN_NAME__}"
        ;;
    esac
    printf '%s\n' "$line"
  done < /opt/keycloak/realm-template.json > /opt/keycloak/data/import/ciuismeglchuan-realm.json

  chmod 600 /opt/keycloak/data/import/ciuismeglchuan-realm.json
  echo "INFO: Generato /opt/keycloak/data/import/ciuismeglchuan-realm.json" >&2
fi

exec /opt/keycloak/bin/kc.sh "$@"