#!/usr/bin/env bash

set -euo pipefail

ROOT_SOURCE="$(findmnt -n -o SOURCE / || true)"
ROOT_DEVICE="${ROOT_SOURCE%%[*}"
ROOT_PKNAME="$(lsblk -no PKNAME "$ROOT_DEVICE" 2>/dev/null || true)"
ROOT_DISK="${ROOT_PKNAME:+/dev/$ROOT_PKNAME}"
BOOT_SOURCE="$(findmnt -n -o SOURCE /boot/firmware 2>/dev/null || findmnt -n -o SOURCE /boot 2>/dev/null || true)"
BOOT_PATH="/boot/firmware"

if [[ -z "$BOOT_SOURCE" ]]; then
  BOOT_PATH="/boot"
fi

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

can_run_privileged() {
  [[ "${EUID:-$(id -u)}" == "0" ]] || sudo -n true >/dev/null 2>&1
}

run_privileged() {
  if [[ "${EUID:-$(id -u)}" == "0" ]]; then
    "$@"
  else
    sudo -n "$@"
  fi
}

section() {
  printf '\n=== %s ===\n' "$1"
}

print_value() {
  printf '%-24s %s\n' "$1" "$2"
}

section "System"
print_value "hostname" "$(hostname)"
print_value "kernel" "$(uname -r)"
print_value "root source" "${ROOT_SOURCE:-unknown}"
print_value "root device" "${ROOT_DEVICE:-unknown}"
print_value "root disk" "${ROOT_DISK:-unknown}"
print_value "boot mount" "$BOOT_PATH"
print_value "boot source" "${BOOT_SOURCE:-unknown}"

section "Block Devices"
lsblk -o NAME,PATH,SIZE,FSTYPE,TYPE,MOUNTPOINT,MODEL,TRAN,SERIAL

section "Filesystem Usage"
df -h /
df -h "$BOOT_PATH" 2>/dev/null || true

section "Partition Metadata"
blkid || true

if command_exists rpi-eeprom-config; then
  section "EEPROM Boot Order"
  if can_run_privileged; then
    run_privileged rpi-eeprom-config 2>/dev/null | grep -E 'BOOT_ORDER|PSU_MAX_CURRENT' || true
  else
    echo "Uebersprungen: sudo ohne Prompt nicht verfuegbar"
  fi
fi

if [[ -n "$ROOT_DISK" ]]; then
  section "Root Disk Partition Table"
  if can_run_privileged; then
    run_privileged parted -s "$ROOT_DISK" print || true
  else
    echo "Uebersprungen: sudo ohne Prompt nicht verfuegbar"
  fi
fi

section "Candidate Target Disks"
while read -r path type tran size model; do
  [[ "$type" == "disk" ]] || continue
  [[ "$path" == "$ROOT_DISK" ]] && continue
  printf '%s | %s | %s | %s | %s\n' "$path" "${tran:-unknown}" "$size" "$model" "$type"
done < <(lsblk -dn -o PATH,TYPE,TRAN,SIZE,MODEL)

section "Backup Services"
systemctl is-enabled pi-backup.timer pi-restore-check.timer pi-backup-email-report.timer 2>/dev/null || true
systemctl --no-pager --full --lines=0 status pi-backup.service pi-restore-check.service pi-backup-email-report.service 2>/dev/null || true

section "Assessment"
if [[ -z "$ROOT_DISK" ]]; then
  echo "Konnte Root-Disk nicht eindeutig bestimmen. Vor Migration erst manuell pruefen."
fi

if lsblk -dn -o PATH,TYPE | awk '$2 == "disk" {print $1}' | grep -qx "$ROOT_DISK"; then
  echo "Aktuelle Systemdisk erkannt: $ROOT_DISK"
fi

if [[ -n "$ROOT_DISK" ]]; then
  candidate_count="$(lsblk -dn -o PATH,TYPE | awk '$2 == "disk" {print $1}' | grep -vx "$ROOT_DISK" | wc -l | tr -d ' ')"
  if [[ "$candidate_count" == "0" ]]; then
    echo "Keine zweite Disk erkannt. SSD ist nicht sichtbar oder nicht angeschlossen."
  else
    echo "Mindestens eine zusaetzliche Disk erkannt. Fuer den Umzug gezielt das richtige Zielgeraet auswaehlen."
  fi
fi