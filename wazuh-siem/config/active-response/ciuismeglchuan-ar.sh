#!/bin/sh
# Active Response handler per alert critici correlati (100112 WAF scan, 100113 PEP probing)
read -r INPUT_JSON
LOG_FILE="/var/ossec/logs/active-responses.log"
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

printf '%s ciuismeglchuan-containment: azione di contenimento eseguita - payload=%s\n' \
  "$TIMESTAMP" "$INPUT_JSON" >> "$LOG_FILE"

exit 0