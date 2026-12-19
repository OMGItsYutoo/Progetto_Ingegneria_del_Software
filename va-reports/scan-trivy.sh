#!/bin/sh
set -e

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
OUT_DIR="${BASE_DIR}/trivy_${TIMESTAMP}"
SUMMARY_FILE="${OUT_DIR}/00_SUMMARY_ALL_IMAGES.txt"
CACHE_DIR="/var/tmp/trivy-cache-$$"
DOCKER_GID="$(stat -c '%g' /var/run/docker.sock)"

cleanup() {
  rm -rf "$CACHE_DIR"
}
trap cleanup EXIT

mkdir -p "$OUT_DIR" "$CACHE_DIR"

echo "=== Vulnerability Assessment Trivy (${TIMESTAMP}) ===" | tee "$SUMMARY_FILE"

SEEN_IMGS=""

docker ps --format '{{.ID}} {{.Names}} {{.Image}}' | while IFS=' ' read -r CID CNAME RAW_IMG; do
  # Escludi i container dello stack Wazuh SIEM
  case "$RAW_IMG" in
    wazuh/*) continue ;;
  esac
  case "$CNAME" in
    *wazuh*) continue ;;
  esac

  # Recupera il riferimento reale dell'immagine anche se untagged/pruned
  REAL_IMG="$(docker inspect --format '{{.Config.Image}}' "$CID")"
  case "$REAL_IMG" in
    *:*) ;;
    *) REAL_IMG="${REAL_IMG}:latest" ;;
  esac

  # Evita scansioni duplicate se più container usano la stessa immagine
  case " $SEEN_IMGS " in
    *" $REAL_IMG "*) continue ;;
  esac
  SEEN_IMGS="$SEEN_IMGS $REAL_IMG"

  SNAP_IMG=""
  if docker image inspect "$RAW_IMG" >/dev/null 2>&1; then
    SCAN_TARGET="$RAW_IMG"
  else
    SNAP_IMG="trivy-snap-${CNAME}:latest"
    docker commit --pause=false "$CID" "$SNAP_IMG" >/dev/null
    SCAN_TARGET="$SNAP_IMG"
  fi

  SAFE_NAME=$(printf '%s' "$REAL_IMG" | tr '/:@' '___')
  JSON_FILE="${OUT_DIR}/trivy_${SAFE_NAME}.json"
  REPORT_FILE="${OUT_DIR}/trivy_${SAFE_NAME}.txt"

  echo "" | tee -a "$SUMMARY_FILE"
  echo "============================================================" | tee -a "$SUMMARY_FILE"
  echo "IMMAGINE: $REAL_IMG (container: $CNAME)" | tee -a "$SUMMARY_FILE"
  echo "============================================================" | tee -a "$SUMMARY_FILE"

  docker run --rm \
    --user "$(id -u):$(id -g)" \
    --group-add "$DOCKER_GID" \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v "${OUT_DIR}:/reports" \
    -e TMPDIR=/tmp/trivy-cache -v "${CACHE_DIR}:/tmp/trivy-cache" \
    aquasec/trivy:latest image \
    --cache-dir /tmp/trivy-cache --no-progress \
    --scanners vuln \
    --severity HIGH,CRITICAL \
    --format json \
    -o "/reports/trivy_${SAFE_NAME}.json" \
    "$SCAN_TARGET"

  if [ -n "$SNAP_IMG" ]; then
    docker rmi "$SNAP_IMG" >/dev/null 2>&1 || true
  fi

  # Normalizza il nome immagine nel JSON e genera il report testuale con descrizioni complete
  python3 - "$JSON_FILE" "$REPORT_FILE" "$REAL_IMG" << 'PYEOF'
import json, sys
from collections import Counter

json_path, txt_path, real_img = sys.argv[1], sys.argv[2], sys.argv[3]

with open(json_path, "r", encoding="utf-8") as f:
    data = json.load(f)

data["ArtifactName"] = real_img
with open(json_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)

vulns = []
for res in data.get("Results") or []:
    target = res.get("Target", "N/A")
    for v in res.get("Vulnerabilities") or []:
        v["_target"] = target
        vulns.append(v)

counts = Counter(v.get("Severity", "UNKNOWN") for v in vulns)
crit = counts.get("CRITICAL", 0)
high = counts.get("HIGH", 0)

out = [f"Totale HIGH/CRITICAL: {crit + high} (CRITICAL: {crit}, HIGH: {high})\n"]

if not vulns:
    out.append("Nessuna vulnerabilità HIGH o CRITICAL rilevata.\n")
else:
    sev_order = {"CRITICAL": 0, "HIGH": 1}
    vulns.sort(key=lambda x: (sev_order.get(x.get("Severity"), 9), x.get("VulnerabilityID", "")))
    for v in vulns:
        cve = v.get("VulnerabilityID", "N/A")
        sev = v.get("Severity", "N/A")
        pkg = v.get("PkgName", "N/A")
        inst = v.get("InstalledVersion", "N/A")
        fix = v.get("FixedVersion") or "Nessuna patch upstream disponibile"
        target = v.get("_target", "N/A")
        title = (v.get("Title") or "Titolo non disponibile").strip()
        desc = " ".join((v.get("Description") or "Descrizione non disponibile").split())
        url = v.get("PrimaryURL", "")

        out.append(f"[{sev}] {cve} | Pacchetto: {pkg} ({inst} -> {fix}) | Target: {target}")
        out.append(f"  Titolo:      {title}")
        out.append(f"  Descrizione: {desc}")
        if url:
            out.append(f"  URL:         {url}")
        out.append("")

with open(txt_path, "w", encoding="utf-8") as f:
    f.write("\n".join(out))
PYEOF

  cat "$REPORT_FILE" >> "$SUMMARY_FILE"
done

echo ""
echo "Scansione completata. File salvati in: $OUT_DIR"
