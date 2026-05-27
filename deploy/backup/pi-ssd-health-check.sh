#!/usr/bin/env bash

set -euo pipefail

MAIL_CONFIG_FILE="${MAIL_CONFIG_FILE:-/etc/pi-backup/mail.env}"
SSD_DISK="${SSD_DISK:-/dev/nvme0n1}"
FORCE_REPORT="${FORCE_REPORT:-0}"
MAX_PERCENTAGE_USED="${MAX_PERCENTAGE_USED:-20}"
MAX_TEMPERATURE_C="${MAX_TEMPERATURE_C:-70}"
MAX_MEDIA_ERRORS="${MAX_MEDIA_ERRORS:-0}"

HOST_SHORTNAME="$(hostname -s)"
DATE_STAMP="$(date '+%Y-%m-%d %H:%M:%S %Z')"
ROOT_SOURCE="$(findmnt -n -o SOURCE / 2>/dev/null || true)"
ROOT_DEVICE="${ROOT_SOURCE%%[*}"
ROOT_PKNAME="$(lsblk -no PKNAME "$ROOT_DEVICE" 2>/dev/null || true)"
ROOT_DISK="${ROOT_PKNAME:+/dev/$ROOT_PKNAME}"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Fehlender Befehl: $1" >&2
    exit 1
  fi
}

trim_value() {
  sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
}

first_number() {
  grep -Eo '[0-9]+' | head -n 1
}

send_mail() {
  local subject="$1"
  local body="$2"

  printf '%s' "To: ${MAIL_TO}
From: ${MAIL_FROM}
Subject: ${subject}
Content-Type: text/plain; charset=UTF-8

${body}
" | curl --silent --show-error --fail \
    --url "${SMTP_SCHEME}://${SMTP_HOST}:${SMTP_PORT}" \
    --ssl-reqd \
    --mail-from "$MAIL_FROM" \
    --mail-rcpt "$MAIL_TO" \
    --user "${SMTP_USER}:${SMTP_PASSWORD}" \
    --upload-file -
}

require_command curl
require_command findmnt
require_command lsblk
require_command systemctl
require_command grep
require_command sed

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

alerts=()
summary_lines=()

summary_lines+=("SSD-Gesundheitscheck")
summary_lines+=("")
summary_lines+=("Host: ${HOST_SHORTNAME}")
summary_lines+=("Zeitpunkt: ${DATE_STAMP}")
summary_lines+=("Erwartete SSD: ${SSD_DISK}")
summary_lines+=("Aktuelle Root-Disk: ${ROOT_DISK:-unknown}")

if [[ ! -b "$SSD_DISK" ]]; then
  alerts+=("SSD nicht gefunden: ${SSD_DISK}")
fi

if [[ -n "$ROOT_DISK" && "$ROOT_DISK" != "$SSD_DISK" ]]; then
  alerts+=("Root laeuft nicht auf der erwarteten SSD (${ROOT_DISK} statt ${SSD_DISK})")
fi

trim_enabled="$(systemctl is-enabled fstrim.timer 2>/dev/null || true)"
trim_active="$(systemctl is-active fstrim.timer 2>/dev/null || true)"
summary_lines+=("fstrim.timer enabled: ${trim_enabled:-unknown}")
summary_lines+=("fstrim.timer active: ${trim_active:-unknown}")
if [[ "$trim_enabled" != "enabled" || "$trim_active" != "active" ]]; then
  alerts+=("fstrim.timer ist nicht sauber aktiv (enabled=${trim_enabled:-unknown}, active=${trim_active:-unknown})")
fi

smartctl_missing="no"
smart_info=""
smart_report=""
temperature_c="unknown"
percentage_used="unknown"
media_errors="unknown"
unsafe_shutdowns="unknown"
critical_warning="unknown"
health_status="unknown"

if ! command -v smartctl >/dev/null 2>&1; then
  smartctl_missing="yes"
  alerts+=("smartctl ist nicht installiert. Bitte smartmontools installieren.")
else
  set +e
  smart_info="$(smartctl -i "$SSD_DISK" 2>&1)"
  info_status=$?
  smart_report="$(smartctl -a "$SSD_DISK" 2>&1)"
  report_status=$?
  set -e

  if (( info_status != 0 && report_status != 0 )); then
    alerts+=("smartctl konnte die SSD nicht auslesen: ${SSD_DISK}")
  else
    health_status="$(printf '%s\n' "$smart_report" | grep -E 'SMART overall-health self-assessment test result:|SMART Health Status:|SMART overall-health' | head -n 1 | cut -d: -f2- | trim_value || true)"
    critical_warning="$(printf '%s\n' "$smart_report" | grep -E 'Critical Warning:' | head -n 1 | awk -F: '{print $2}' | trim_value || true)"
    media_errors="$(printf '%s\n' "$smart_report" | grep -E 'Media and Data Integrity Errors:' | head -n 1 | awk -F: '{print $2}' | first_number || true)"
    unsafe_shutdowns="$(printf '%s\n' "$smart_report" | grep -E 'Unsafe Shutdowns:' | head -n 1 | awk -F: '{print $2}' | first_number || true)"
    percentage_used="$(printf '%s\n' "$smart_report" | grep -E 'Percentage Used:' | head -n 1 | awk -F: '{print $2}' | first_number || true)"
    temperature_c="$(printf '%s\n' "$smart_report" | grep -E 'Temperature:|Temperature Sensor 1:' | head -n 1 | awk -F: '{print $2}' | first_number || true)"

    summary_lines+=("SMART health: ${health_status:-unknown}")
    summary_lines+=("Critical warning: ${critical_warning:-unknown}")
    summary_lines+=("Percentage used: ${percentage_used:-unknown}")
    summary_lines+=("Temperature C: ${temperature_c:-unknown}")
    summary_lines+=("Media errors: ${media_errors:-unknown}")
    summary_lines+=("Unsafe shutdowns: ${unsafe_shutdowns:-unknown}")

    if [[ -n "$health_status" && "$health_status" != *PASSED* && "$health_status" != *OK* ]]; then
      alerts+=("SMART-Health meldet keinen sauberen Status: ${health_status}")
    fi

    if [[ -n "$critical_warning" && "$critical_warning" != "0" && "$critical_warning" != "0x0" && "$critical_warning" != "0x00" ]]; then
      alerts+=("NVMe Critical Warning ist nicht 0: ${critical_warning}")
    fi

    if [[ -n "$media_errors" && "$media_errors" != "unknown" && "$media_errors" =~ ^[0-9]+$ && "$media_errors" -gt "$MAX_MEDIA_ERRORS" ]]; then
      alerts+=("Media/Data Integrity Errors ueber Grenzwert: ${media_errors}")
    fi

    if [[ -n "$percentage_used" && "$percentage_used" != "unknown" && "$percentage_used" =~ ^[0-9]+$ && "$percentage_used" -ge "$MAX_PERCENTAGE_USED" ]]; then
      alerts+=("SSD-Abnutzung hoch: ${percentage_used}% used")
    fi

    if [[ -n "$temperature_c" && "$temperature_c" != "unknown" && "$temperature_c" =~ ^[0-9]+$ && "$temperature_c" -ge "$MAX_TEMPERATURE_C" ]]; then
      alerts+=("SSD-Temperatur hoch: ${temperature_c} C")
    fi
  fi
fi

if [[ "$smartctl_missing" == "yes" ]]; then
  summary_lines+=("SMART health: smartctl fehlt")
fi

if (( ${#alerts[@]} == 0 )) && [[ "$FORCE_REPORT" != "1" ]]; then
  exit 0
fi

subject_prefix="pi ssd health warning"
if (( ${#alerts[@]} == 0 )); then
  subject_prefix="pi ssd health report"
fi

body="$(printf '%s\n' "${summary_lines[@]}")

Auffaelligkeiten:
"

if (( ${#alerts[@]} == 0 )); then
  body+="- keine\n"
else
  for alert in "${alerts[@]}"; do
    body+="- ${alert}\n"
  done
fi

if [[ -n "$smart_info" || -n "$smart_report" ]]; then
  body+="\nSMART-Details:\n"
  if [[ -n "$smart_info" ]]; then
    body+="$smart_info\n"
  fi
  if [[ -n "$smart_report" ]]; then
    body+="$smart_report\n"
  fi
fi

send_mail "${subject_prefix} | ${HOST_SHORTNAME} | ${DATE_STAMP}" "$(printf '%b' "$body")"