#!/usr/bin/env bash

set -euo pipefail

MAIL_CONFIG_FILE="${MAIL_CONFIG_FILE:-/etc/pi-backup/mail.env}"
RESTORE_CHECK_SCRIPT="${RESTORE_CHECK_SCRIPT:-/usr/local/bin/pi-restore-check.sh}"
HOST_SHORTNAME="$(hostname -s)"
DATE_STAMP="$(date '+%Y-%m-%d %H:%M:%S %Z')"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Fehlender Befehl: $1" >&2
    exit 1
  fi
}

require_command curl
require_command systemctl
require_command journalctl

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

backup_status="$(systemctl is-active pi-backup.service 2>/dev/null || true)"
backup_result="$(systemctl show -p Result --value pi-backup.service 2>/dev/null || true)"
backup_exec_status="$(systemctl show -p ExecMainStatus --value pi-backup.service 2>/dev/null || true)"
restore_timer_status="$(systemctl is-active pi-restore-check.timer 2>/dev/null || true)"
restore_check_output="not-run"
restore_check_status=1

if [[ -x "$RESTORE_CHECK_SCRIPT" ]]; then
  set +e
  restore_check_output="$($RESTORE_CHECK_SCRIPT 2>&1)"
  restore_check_status=$?
  set -e
fi

backup_log="$(journalctl -u pi-backup.service -n 25 --no-pager 2>&1 || true)"
restore_log="$(journalctl -u pi-restore-check.service -n 25 --no-pager 2>&1 || true)"
timers="$(systemctl list-timers --all 2>/dev/null | grep -E 'pi-backup|pi-restore-check' || true)"

overall_status="pi backup not okay"
if [[ "$backup_result" == "success" && "$backup_exec_status" == "0" && "$restore_check_status" == "0" ]]; then
  overall_status="pi backup okay"
fi

mail_subject="${overall_status} | ${HOST_SHORTNAME} | ${DATE_STAMP}"
mail_body="To: ${MAIL_TO}
From: ${MAIL_FROM}
Subject: ${mail_subject}
Content-Type: text/plain; charset=UTF-8

Pi Backup Tagesreport

Host: ${HOST_SHORTNAME}
Zeitpunkt: ${DATE_STAMP}
Backup-Service: ${backup_status}
Backup-Result: ${backup_result:-unknown}
Backup-Exit-Code: ${backup_exec_status:-unknown}
Restore-Timer: ${restore_timer_status}
Restore-Check-Exit-Code: ${restore_check_status}

Restore-Check:
${restore_check_output}

Timer:
${timers}

Letzte Backup-Logs:
${backup_log}

Letzte Restore-Logs:
${restore_log}
"

printf '%s' "$mail_body" | curl --silent --show-error --fail \
  --url "${SMTP_SCHEME}://${SMTP_HOST}:${SMTP_PORT}" \
  --ssl-reqd \
  --mail-from "$MAIL_FROM" \
  --mail-rcpt "$MAIL_TO" \
  --user "${SMTP_USER}:${SMTP_PASSWORD}" \
  --upload-file -