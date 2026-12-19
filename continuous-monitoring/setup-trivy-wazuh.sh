#!/usr/bin/env bash
# ==============================================================================
# Bootstrap Completo (8GB RAM): Trivy + NDJSON + Systemd Timer
# - Nessuna modifica all'agente Wazuh sull'host (output pronto per bind-mount)
# - Anti-DoS: MemoryMax=3500M (GOMEMLIMIT=1800MiB), CPUQuota=30%, I/O=idle
Environment="TMPDIR=/var/tmp"
# - Supporta immagini con tag, senza tag e container con immagine ricostruita
# ==============================================================================
set -euo pipefail

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
  echo "Errore: esegui lo script con sudo (es. sudo bash $0)" >&2
  exit 1
fi

LOG_FILE="/var/log/trivy-container-vuln.log"
SCAN_SCRIPT="/usr/local/bin/trivy-wazuh-scan.sh"

echo "==> [1/4] Verifica prerequisiti e pulizia processi..."
if ! command -v docker >/dev/null 2>&1; then
  echo "Errore: Docker non trovato." >&2
  exit 1
fi

systemctl kill --kill-who=all --signal=SIGKILL trivy-wazuh-scan.service 2>/dev/null || true
systemctl reset-failed trivy-wazuh-scan.service 2>/dev/null || true
rm -rf /root/.cache/trivy/fanal/* /var/tmp/trivy-* /var/lock/trivy-wazuh-scan.lock 2>/dev/null || true

export DEBIAN_FRONTEND=noninteractive
if ! command -v python3 >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1 || ! command -v gpg >/dev/null 2>&1; then
  ionice -c 3 nice -n 19 apt-get update -qq
  ionice -c 3 nice -n 19 apt-get install -y -qq python3 curl wget gnupg apt-transport-https ca-certificates
fi

echo "==> [2/4] Installazione / verifica Trivy..."
if ! command -v trivy >/dev/null 2>&1; then
  mkdir -p /usr/share/keyrings
  curl -fsSL https://aquasecurity.github.io/trivy-repo/deb/public.key \
    | gpg --dearmor --yes -o /usr/share/keyrings/trivy.gpg
  echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" \
    > /etc/apt/sources.list.d/trivy.list
  ionice -c 3 nice -n 19 apt-get update -qq && ionice -c 3 nice -n 19 apt-get install -y -qq trivy || {
    curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh \
      | sh -s -- -b /usr/local/bin
  }
else
  echo "    Trivy già installato: $(trivy --version | head -n1)"
fi

echo "==> [3/4] Creazione script di scansione NDJSON ($SCAN_SCRIPT)..."
getent group adm >/dev/null 2>&1 || groupadd adm

cat <<'EOF' > "$SCAN_SCRIPT"
#!/usr/bin/env bash
set -euo pipefail

# Evita esecuzioni sovrapposte
exec 9>/var/lock/trivy-wazuh-scan.lock
if ! flock -n 9; then
  echo "[INFO] Scansione già in corso, uscita."
  exit 0
fi

LOG_FILE="/var/log/trivy-container-vuln.log"
TMP_FILE="$(mktemp /var/tmp/trivy-scan.XXXXXX)"
TMP_TAG=""
# Esclude lo stack Wazuh per evitare spike I/O; imposta EXCLUDE_REGEX="" per includerlo
EXCLUDE_REGEX="${EXCLUDE_REGEX:-^(wazuh/|docker\.io/wazuh/)}"

cleanup() {
  if [ -n "${TMP_TAG:-}" ]; then
    docker rmi "$TMP_TAG" >/dev/null 2>&1 || true
  fi
  rm -f "${TMP_FILE:-}"
  rm -rf /root/.cache/trivy/fanal/* 2>/dev/null || true
}
trap cleanup EXIT

echo "[INFO] Aggiornamento database vulnerabilità Trivy..."
trivy image --download-db-only --quiet --timeout 5m

mapfile -t CONTAINERS < <(docker ps -q || true)
declare -A SEEN_IMAGES=()
SCANNED_COUNT=0

for cid in "${CONTAINERS[@]}"; do
  [ -z "$cid" ] && continue

  FULL_IMG_ID=$(docker inspect --format '{{.Image}}' "$cid" 2>/dev/null || true)
  [ -z "$FULL_IMG_ID" ] && continue

  if [[ -n "${SEEN_IMAGES[$FULL_IMG_ID]:-}" ]]; then
    continue
  fi
  SEEN_IMAGES["$FULL_IMG_ID"]=1

  IMAGE_EXISTS=0
  REPO_TAG=""
  if docker image inspect "$FULL_IMG_ID" >/dev/null 2>&1; then
    IMAGE_EXISTS=1
    REPO_TAG=$(docker image inspect --format '{{range .RepoTags}}{{println .}}{{end}}' "$FULL_IMG_ID" 2>/dev/null | grep -v '<none>' | head -n1 || true)
  fi

  CFG_IMG=$(docker inspect --format '{{.Config.Image}}' "$cid" 2>/dev/null || true)
  TARGET_REF="${REPO_TAG:-$CFG_IMG}"

  if [ -n "$EXCLUDE_REGEX" ] && echo "$TARGET_REF" | grep -Eq "$EXCLUDE_REGEX"; then
    echo "[INFO] Immagine infrastrutturale esclusa: $TARGET_REF"
    continue
  fi

  SHORT_ID="${FULL_IMG_ID#sha256:}"
  SHORT_ID="${SHORT_ID:0:12}"
  TMP_TAG=""

  if [ -n "$REPO_TAG" ]; then
    DISPLAY_NAME="$REPO_TAG"
    SCAN_TARGET="$REPO_TAG"
    echo "[INFO] Scansione immagine con tag: $DISPLAY_NAME"
  elif [ "$IMAGE_EXISTS" -eq 1 ]; then
    DISPLAY_NAME="${CFG_IMG:-untagged}@${SHORT_ID}"
    TMP_TAG="trivy-scan-tmp:${SHORT_ID}"
    docker tag "$FULL_IMG_ID" "$TMP_TAG"
    SCAN_TARGET="$TMP_TAG"
    echo "[INFO] Scansione immagine senza tag: $DISPLAY_NAME"
  else
    DISPLAY_NAME="${CFG_IMG:-orphan-container}@${SHORT_ID}"
    TMP_TAG="trivy-scan-tmp:${SHORT_ID}"
    echo "[INFO] Immagine originale non più presente nel daemon, snapshot container: $DISPLAY_NAME"
    if ! docker commit --pause=false "$cid" "$TMP_TAG" >/dev/null 2>&1; then
      echo "[WARN] Impossibile creare snapshot per $DISPLAY_NAME, container saltato." >&2
      TMP_TAG=""
      continue
    fi
    SCAN_TARGET="$TMP_TAG"
  fi

  if trivy image --image-src docker --quiet --skip-db-update \
       --scanners vuln --parallel 1 --timeout 5m --severity HIGH,CRITICAL \
       --format json "$SCAN_TARGET" | python3 -c '
import json, sys

image_name = sys.argv[1]
try:
    report = json.load(sys.stdin)
except Exception:
    sys.exit(0)

for result in report.get("Results") or []:
    target = result.get("Target", "unknown")
    for v in result.get("Vulnerabilities") or []:
        event = {
            "integration": "trivy-container-scan",
            "trivy": {
                "image": image_name,
                "target": target,
                "vuln_id": v.get("VulnerabilityID", "N/A"),
                "severity": v.get("Severity", "UNKNOWN"),
                "pkg_name": v.get("PkgName", "N/A"),
                "installed_version": v.get("InstalledVersion", "N/A"),
                "fixed_version": v.get("FixedVersion") or "none",
                "title": (v.get("Title") or v.get("Description") or "")[:180]
            }
        }
        print(json.dumps(event, separators=(",", ":")))
' "$DISPLAY_NAME" >> "$TMP_FILE"; then
    SCANNED_COUNT=$((SCANNED_COUNT + 1))
  else
    echo "[WARN] Scansione fallita per immagine: $DISPLAY_NAME" >&2
  fi

  if [ -n "$TMP_TAG" ]; then
    docker rmi "$TMP_TAG" >/dev/null 2>&1 || true
    TMP_TAG=""
  fi
  rm -rf /root/.cache/trivy/fanal/* 2>/dev/null || true
  sleep 2
done

# Preserva inode e permessi 0644 (compatibile con bind-mount nel container Wazuh)
if [ ! -f "$LOG_FILE" ]; then
  install -o root -g adm -m 0644 /dev/null "$LOG_FILE"
else
  chown root:adm "$LOG_FILE"
  chmod 0644 "$LOG_FILE"
fi
cat "$TMP_FILE" > "$LOG_FILE"

VULN_COUNT=$(wc -l < "$LOG_FILE" | tr -d ' ')
echo "[INFO] Scansione completata: ${SCANNED_COUNT} immagini analizzate, ${VULN_COUNT} vulnerabilità HIGH/CRITICAL registrate."
EOF

chmod 0750 "$SCAN_SCRIPT"
if [ ! -f "$LOG_FILE" ]; then
  install -o root -g adm -m 0644 /dev/null "$LOG_FILE"
else
  chown root:adm "$LOG_FILE"
  chmod 0644 "$LOG_FILE"
fi

echo "==> [4/4] Configurazione systemd (MemoryMax=3500M, CPU=30%, I/O=idle)..."
cat <<'EOF' > /etc/systemd/system/trivy-wazuh-scan.service
[Unit]
Description=Trivy Container Image Vulnerability Scan for Wazuh SIEM
After=docker.service
Requires=docker.service

[Service]
Type=oneshot
Environment="GOMAXPROCS=1"
Environment="GOMEMLIMIT=1800MiB"
Environment="TMPDIR=/var/tmp"
ExecStart=/usr/local/bin/trivy-wazuh-scan.sh
TimeoutStopSec=10s
Nice=19
IOSchedulingClass=idle
CPUQuota=30%
MemoryMax=3500M
OOMScoreAdjust=1000
NoNewPrivileges=true
ProtectSystem=full
EOF

cat <<'EOF' > /etc/systemd/system/trivy-wazuh-scan.timer
[Unit]
Description=Daily Trivy Container Vulnerability Scan (NIST RMF Monitor Phase)

[Timer]
OnCalendar=*-*-* 03:00:00
RandomizedDelaySec=15m
Persistent=true

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable --now trivy-wazuh-scan.timer

echo "Setup completato. File pronto per bind-mount: $LOG_FILE"
