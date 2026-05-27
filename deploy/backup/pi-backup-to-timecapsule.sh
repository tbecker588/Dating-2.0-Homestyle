#!/usr/bin/env bash

set -euo pipefail

CONFIG_FILE="${CONFIG_FILE:-/etc/pi-backup/timecapsule.env}"
MOUNT_POINT="${MOUNT_POINT:-/mnt/timecapsule-data}"
LOCAL_BACKUP_ROOT="${LOCAL_BACKUP_ROOT:-/srv/backups/pi5}"
HOST_SHORTNAME="$(hostname -s)"
STAMP="$(date +%F-%H%M%S)"
MOUNTED_BY_SCRIPT=0

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Fehlender Befehl: $1" >&2
    exit 1
  fi
}

cleanup() {
  if [[ "$MOUNTED_BY_SCRIPT" == "1" ]] && mountpoint -q "$MOUNT_POINT"; then
    umount "$MOUNT_POINT"
  fi
}

trap cleanup EXIT

require_command tar
require_command rsync
require_command mount
require_command mountpoint

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Konfigurationsdatei fehlt: $CONFIG_FILE" >&2
  exit 1
fi

# shellcheck disable=SC1090
source "$CONFIG_FILE"

: "${TIME_CAPSULE_HOST:?TIME_CAPSULE_HOST fehlt}"
: "${TIME_CAPSULE_SHARE:?TIME_CAPSULE_SHARE fehlt}"
: "${TIME_CAPSULE_TARGET_DIR:?TIME_CAPSULE_TARGET_DIR fehlt}"
: "${TIME_CAPSULE_USER:?TIME_CAPSULE_USER fehlt}"
: "${TIME_CAPSULE_PASSWORD:?TIME_CAPSULE_PASSWORD fehlt}"

TIME_CAPSULE_SMB_VERSION="${TIME_CAPSULE_SMB_VERSION:-3.0}"
TIME_CAPSULE_SMB_FALLBACKS="${TIME_CAPSULE_SMB_FALLBACKS:-2.1 2.0 1.0}"
TIME_CAPSULE_SYNC_ENABLED="${TIME_CAPSULE_SYNC_ENABLED:-1}"
TIME_CAPSULE_TRANSPORT="${TIME_CAPSULE_TRANSPORT:-mount}"
TIME_CAPSULE_SMBCLIENT_MIN_PROTOCOL="${TIME_CAPSULE_SMBCLIENT_MIN_PROTOCOL:-CORE}"
TIME_CAPSULE_SMBCLIENT_MAX_PROTOCOL="${TIME_CAPSULE_SMBCLIENT_MAX_PROTOCOL:-NT1}"
LOCAL_OWNER_UID="${LOCAL_OWNER_UID:-1000}"
LOCAL_OWNER_GID="${LOCAL_OWNER_GID:-1000}"
RETENTION_DAYS="${RETENTION_DAYS:-14}"
SMBCLIENT_WARNING_FILTER='lpcfg_do_global_parameter: WARNING: The "(client use spnego|client ntlmv2 auth|lanman auth)" option is deprecated'

smbclient_args=()

run_smbclient() {
  local output
  local status

  set +e
  output="$(smbclient "$@" 2>&1)"
  status=$?
  set -e

  output="$(printf '%s\n' "$output" | grep -Ev "$SMBCLIENT_WARNING_FILTER" || true)"
  if [[ -n "$output" ]]; then
    printf '%s\n' "$output" >&2
  fi

  return $status
}

build_smbclient_args() {
  smbclient_args=(
    "//${TIME_CAPSULE_HOST}/${TIME_CAPSULE_SHARE}"
    "-U"
    "${TIME_CAPSULE_USER}%${TIME_CAPSULE_PASSWORD}"
    "-m"
    "$TIME_CAPSULE_SMBCLIENT_MAX_PROTOCOL"
    "--option=client min protocol=${TIME_CAPSULE_SMBCLIENT_MIN_PROTOCOL}"
    "--option=client max protocol=${TIME_CAPSULE_SMBCLIENT_MAX_PROTOCOL}"
    "--option=client use spnego=no"
    "--option=client ntlmv2 auth=no"
    "--option=ntlm auth=yes"
    "--option=lanman auth=yes"
  )
}

ensure_remote_dir_smbclient() {
  local remote_dir="$1"
  local partial=""
  local segment

  IFS='/' read -r -a segments <<< "$remote_dir"
  for segment in "${segments[@]}"; do
    [[ -z "$segment" || "$segment" == "." ]] && continue
    if [[ -z "$partial" ]]; then
      partial="$segment"
    else
      partial="$partial/$segment"
    fi
    run_smbclient "${smbclient_args[@]}" -c "mkdir \"$partial\"" >/dev/null 2>&1 || true
  done
}

sync_with_smbclient() {
  local target_root="$TIME_CAPSULE_TARGET_DIR/$HOST_SHORTNAME"
  local local_path
  local relative_path
  local remote_dir
  local remote_name

  require_command smbclient
  build_smbclient_args
  ensure_remote_dir_smbclient "$target_root"

  while IFS= read -r local_path; do
    relative_path="${local_path#${LOCAL_BACKUP_ROOT}/}"
    remote_dir="$(dirname "$relative_path")"
    remote_name="$(basename "$relative_path")"

    if [[ "$remote_dir" == "." ]]; then
      remote_dir="$target_root"
    else
      remote_dir="$target_root/$remote_dir"
    fi

    ensure_remote_dir_smbclient "$remote_dir"
    run_smbclient "${smbclient_args[@]}" -c "cd \"$remote_dir\"; put \"$local_path\" \"$remote_name\"" >/dev/null
  done < <(find "$LOCAL_BACKUP_ROOT" -type f | sort)
}

mount_time_capsule() {
  local smb_versions=()
  local smb_version

  smb_versions+=("$TIME_CAPSULE_SMB_VERSION")
  for smb_version in $TIME_CAPSULE_SMB_FALLBACKS; do
    if [[ "$smb_version" != "$TIME_CAPSULE_SMB_VERSION" ]]; then
      smb_versions+=("$smb_version")
    fi
  done

  for smb_version in "${smb_versions[@]}"; do
    if mount -t cifs "//${TIME_CAPSULE_HOST}/${TIME_CAPSULE_SHARE}" "$MOUNT_POINT" \
      -o "username=${TIME_CAPSULE_USER},password=${TIME_CAPSULE_PASSWORD},vers=${smb_version},uid=${LOCAL_OWNER_UID},gid=${LOCAL_OWNER_GID},iocharset=utf8,file_mode=0640,dir_mode=0750,nounix"; then
      echo "Mount erfolgreich mit SMB ${smb_version}" >&2
      return 0
    fi
  done

  echo "Mount auf //${TIME_CAPSULE_HOST}/${TIME_CAPSULE_SHARE} fehlgeschlagen. Gepruefte SMB-Versionen: ${smb_versions[*]}" >&2
  return 1
}

detect_pb_data_path() {
  local candidates=(
    "${PB_DATA_PATH:-}"
    "/opt/pocketbase/pb_data"
    "/home/tom/pocketbase/pb_data"
    "/home/tom/pocketbase-dating/pb_data"
    "/home/tom/pocketbase/pb_data_dating"
  )

  for candidate in "${candidates[@]}"; do
    if [[ -n "$candidate" && -d "$candidate" ]]; then
      echo "$candidate"
      return 0
    fi
  done

  return 1
}

PB_DATA_DIR="$(detect_pb_data_path || true)"

mkdir -p "$MOUNT_POINT"
mkdir -p "$LOCAL_BACKUP_ROOT/pocketbase"
mkdir -p "$LOCAL_BACKUP_ROOT/config"
mkdir -p "$LOCAL_BACKUP_ROOT/web"
mkdir -p "$LOCAL_BACKUP_ROOT/manifests"

if [[ -n "$PB_DATA_DIR" ]]; then
  tar -czf "$LOCAL_BACKUP_ROOT/pocketbase/pb_data-${STAMP}.tar.gz" \
    -C "$(dirname "$PB_DATA_DIR")" \
    "$(basename "$PB_DATA_DIR")"
fi

tar -czf "$LOCAL_BACKUP_ROOT/config/system-config-${STAMP}.tar.gz" \
  /etc/cloudflared \
  /etc/apache2 \
  /etc/systemd/system

if [[ -d "/home/tom/dating-web" ]]; then
  tar -czf "$LOCAL_BACKUP_ROOT/web/dating-web-${STAMP}.tar.gz" \
    -C "/home/tom" \
    dating-web
fi

{
  echo "timestamp=${STAMP}"
  echo "host=${HOST_SHORTNAME}"
  echo "pb_data_dir=${PB_DATA_DIR:-missing}"
  echo "ssh=$(systemctl is-active ssh 2>/dev/null || systemctl is-active sshd 2>/dev/null || echo unknown)"
  echo "cloudflared=$(systemctl is-active cloudflared 2>/dev/null || echo unknown)"
  echo "apache2=$(systemctl is-active apache2 2>/dev/null || echo unknown)"
  echo "dating_web=$(systemctl is-active dating-web.service 2>/dev/null || echo unknown)"
  echo "pocketbase=$(systemctl is-active pocketbase-dating.service 2>/dev/null || echo unknown)"
  echo "time_capsule_sync_enabled=${TIME_CAPSULE_SYNC_ENABLED}"
} > "$LOCAL_BACKUP_ROOT/manifests/${STAMP}.txt"

if [[ "$TIME_CAPSULE_SYNC_ENABLED" != "1" ]]; then
  exit 0
fi

if [[ "$TIME_CAPSULE_TRANSPORT" == "smbclient" ]]; then
  sync_with_smbclient
else
  if ! mountpoint -q "$MOUNT_POINT"; then
    mount_time_capsule
    MOUNTED_BY_SCRIPT=1
  fi

  TARGET_DIR="$MOUNT_POINT/$TIME_CAPSULE_TARGET_DIR/$HOST_SHORTNAME"
  mkdir -p "$TARGET_DIR"
  rsync -a --delete "$LOCAL_BACKUP_ROOT/" "$TARGET_DIR/"
fi

find "$LOCAL_BACKUP_ROOT" -type f -mtime "+${RETENTION_DAYS}" -delete
