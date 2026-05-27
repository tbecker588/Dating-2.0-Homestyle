#!/usr/bin/env bash

set -euo pipefail

CONFIG_FILE="${CONFIG_FILE:-/etc/pi-backup/timecapsule.env}"
HOST_SHORTNAME="$(hostname -s)"
SMBCLIENT_WARNING_FILTER='lpcfg_do_global_parameter: WARNING: The "(client use spnego|client ntlmv2 auth|lanman auth)" option is deprecated'

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Fehlender Befehl: $1" >&2
    exit 1
  fi
}

run_smbclient() {
  local output
  local status

  set +e
  output="$(smbclient "$@" 2>&1)"
  status=$?
  set -e

  output="$(printf '%s\n' "$output" | grep -Ev "$SMBCLIENT_WARNING_FILTER" || true)"
  if [[ -n "$output" ]]; then
    printf '%s\n' "$output"
  fi

  return $status
}

require_command smbclient
require_command awk
require_command sort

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

TIME_CAPSULE_SMBCLIENT_MIN_PROTOCOL="${TIME_CAPSULE_SMBCLIENT_MIN_PROTOCOL:-CORE}"
TIME_CAPSULE_SMBCLIENT_MAX_PROTOCOL="${TIME_CAPSULE_SMBCLIENT_MAX_PROTOCOL:-NT1}"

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

remote_root="$TIME_CAPSULE_TARGET_DIR/$HOST_SHORTNAME"

manifests_listing="$(run_smbclient "${smbclient_args[@]}" -c "cd \"$remote_root/manifests\"; ls")"
latest_manifest="$(printf '%s\n' "$manifests_listing" | awk '/\.txt/ {print $1}' | sort | tail -n 1)"

if [[ -z "$latest_manifest" ]]; then
  echo "Kein Manifest unter $remote_root/manifests gefunden" >&2
  exit 1
fi

config_listing="$(run_smbclient "${smbclient_args[@]}" -c "cd \"$remote_root/config\"; ls")"
latest_config="$(printf '%s\n' "$config_listing" | awk '/system-config-.*\.tar\.gz/ {print $1}' | sort | tail -n 1)"

web_listing="$(run_smbclient "${smbclient_args[@]}" -c "cd \"$remote_root/web\"; ls")"
latest_web="$(printf '%s\n' "$web_listing" | awk '/dating-web-.*\.tar\.gz/ {print $1}' | sort | tail -n 1)"

pocketbase_listing="$(run_smbclient "${smbclient_args[@]}" -c "cd \"$remote_root/pocketbase\"; ls")"
latest_pocketbase="$(printf '%s\n' "$pocketbase_listing" | awk '/pb_data-.*\.tar\.gz/ {print $1}' | sort | tail -n 1)"

echo "restore_root=$remote_root"
echo "latest_manifest=$latest_manifest"
echo "latest_config=${latest_config:-missing}"
echo "latest_web=${latest_web:-missing}"
echo "latest_pocketbase=${latest_pocketbase:-missing}"