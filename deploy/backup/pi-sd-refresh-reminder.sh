#!/usr/bin/env bash

set -euo pipefail

MAIL_CONFIG_FILE="${MAIL_CONFIG_FILE:-/etc/pi-backup/mail.env}"
HOST_SHORTNAME="$(hostname -s)"
DATE_STAMP="$(date '+%Y-%m-%d %H:%M:%S %Z')"
ROOT_SOURCE="$(findmnt -n -o SOURCE / 2>/dev/null || true)"
ROOT_DEVICE="${ROOT_SOURCE%%[*}"
ROOT_PKNAME="$(lsblk -no PKNAME "$ROOT_DEVICE" 2>/dev/null || true)"
ROOT_DISK="${ROOT_PKNAME:+/dev/$ROOT_PKNAME}"
SD_PRESENT="no"

if [[ -b /dev/mmcblk0 ]]; then
  SD_PRESENT="yes"
fi

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Fehlender Befehl: $1" >&2
    exit 1
  fi
}

require_command curl
require_command lsblk
require_command findmnt

if [[ ! -f "$MAIL_CONFIG_FILE" ]]; then
  echo "Mail-Konfigurationsdatei fehlt: $MAIL_CONFIG_FILE" >&2
  exit 1
fi

# shellcheck disable=SC1090
source "$MAIL_CONFIG_FILE"

: "${MAIL_TO:?MAIL_TO fehlt}"
: "${MAIL_FROM:?MAIL_FROM fehlt}"
: "${SMTP_HOST:?SMTP_HOST fehlt}"
: "${SMTP_PORT:?SMTP_PORT fehlt}"
: "${SMTP_USER:?SMTP_USER fehlt}"
: "${SMTP_PASSWORD:?SMTP_PASSWORD fehlt}"

SMTP_SCHEME="${SMTP_SCHEME:-}"
if [[ -z "$SMTP_SCHEME" ]]; then
  if [[ "$SMTP_PORT" == "465" ]]; then
    SMTP_SCHEME="smtps"
  else
    SMTP_SCHEME="smtp"
  fi
fi

mail_subject="pi sd refresh reminder | ${HOST_SHORTNAME} | ${DATE_STAMP}"
mail_body="To: ${MAIL_TO}
From: ${MAIL_FROM}
Subject: ${mail_subject}
Content-Type: text/plain; charset=UTF-8

Monatliche Erinnerung: SD-Fallback auffrischen

Host: ${HOST_SHORTNAME}
Zeitpunkt: ${DATE_STAMP}
Aktuelle Root-Disk: ${ROOT_DISK:-unknown}
SD eingesteckt: ${SD_PRESENT}

Ziel:
- SD-Karte kurz einstecken
- mit sudo /usr/local/bin/pi-sync-ssd-to-sd.sh auf den aktuellen SSD-Stand bringen
- Pi sauber herunterfahren
- SD wieder entfernen und als kaltes Fallback aufbewahren

Hinweis:
- Das Refresh-Skript darf nur ausgefuehrt werden, wenn der Pi aktuell von der SSD laeuft.
- Wenn die SD bereits eingesteckt ist, kannst Du den Refresh jetzt direkt ausfuehren.
"

printf '%s' "$mail_body" | curl --silent --show-error --fail \
  --url "${SMTP_SCHEME}://${SMTP_HOST}:${SMTP_PORT}" \
  --ssl-reqd \
  --mail-from "$MAIL_FROM" \
  --mail-rcpt "$MAIL_TO" \
  --user "${SMTP_USER}:${SMTP_PASSWORD}" \
  --upload-file -