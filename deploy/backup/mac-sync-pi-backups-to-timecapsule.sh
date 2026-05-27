#!/usr/bin/env bash

set -euo pipefail

CONFIG_FILE="${CONFIG_FILE:-$HOME/.config/pi-backup-sync.env}"
LOG_PREFIX="[pi-backup-sync]"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "$LOG_PREFIX Fehlender Befehl: $1" >&2
    exit 1
  fi
}

require_command rsync
require_command ssh
require_command mkdir

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "$LOG_PREFIX Konfigurationsdatei fehlt: $CONFIG_FILE" >&2
  exit 1
fi

# shellcheck disable=SC1090
source "$CONFIG_FILE"

: "${PI_SSH_HOST:?PI_SSH_HOST fehlt}"
: "${PI_SSH_USER:?PI_SSH_USER fehlt}"
: "${PI_BACKUP_SOURCE:?PI_BACKUP_SOURCE fehlt}"
: "${TIME_CAPSULE_MOUNT:?TIME_CAPSULE_MOUNT fehlt}"
: "${TIME_CAPSULE_TARGET_DIR:?TIME_CAPSULE_TARGET_DIR fehlt}"

HOST_SHORTNAME="$(ssh "${PI_SSH_USER}@${PI_SSH_HOST}" 'hostname -s')"
TARGET_DIR="${TIME_CAPSULE_MOUNT%/}/${TIME_CAPSULE_TARGET_DIR}/${HOST_SHORTNAME}"

if [[ ! -d "$TIME_CAPSULE_MOUNT" ]]; then
  echo "$LOG_PREFIX Time-Capsule-Mount fehlt: $TIME_CAPSULE_MOUNT" >&2
  exit 1
fi

mkdir -p "$TARGET_DIR"

rsync -a --delete \
  -e ssh \
  "${PI_SSH_USER}@${PI_SSH_HOST}:${PI_BACKUP_SOURCE%/}/" \
  "$TARGET_DIR/"

echo "$LOG_PREFIX Sync erfolgreich nach $TARGET_DIR"