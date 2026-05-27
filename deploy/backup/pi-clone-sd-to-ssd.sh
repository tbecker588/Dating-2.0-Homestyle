#!/usr/bin/env bash

set -euo pipefail

SOURCE_DISK="${SOURCE_DISK:-/dev/mmcblk0}"
TARGET_DISK="${TARGET_DISK:-/dev/nvme0n1}"
TARGET_BOOT_SIZE_MIB="${TARGET_BOOT_SIZE_MIB:-512}"
WORK_ROOT="${WORK_ROOT:-/mnt/ssd-clone-root}"
FORCE="${FORCE:-0}"

BOOT_SOURCE="$(findmnt -n -o SOURCE /boot/firmware 2>/dev/null || findmnt -n -o SOURCE /boot 2>/dev/null || true)"
BOOT_PATH="/boot/firmware"
if [[ -z "$BOOT_SOURCE" ]]; then
  BOOT_PATH="/boot"
  BOOT_SOURCE="$(findmnt -n -o SOURCE /boot 2>/dev/null || true)"
fi

ROOT_SOURCE="$(findmnt -n -o SOURCE /)"
ROOT_DEVICE="${ROOT_SOURCE%%[*}"
ROOT_PKNAME="$(lsblk -no PKNAME "$ROOT_DEVICE")"
ROOT_DISK="/dev/$ROOT_PKNAME"

TARGET_BOOT_PART="${TARGET_DISK}p1"
TARGET_ROOT_PART="${TARGET_DISK}p2"
if [[ "$TARGET_DISK" != *nvme* ]]; then
  TARGET_BOOT_PART="${TARGET_DISK}1"
  TARGET_ROOT_PART="${TARGET_DISK}2"
fi

die() {
  echo "ERROR: $*" >&2
  exit 1
}

section() {
  printf '\n=== %s ===\n' "$1"
}

require_root() {
  [[ "${EUID:-$(id -u)}" == "0" ]] || die "Dieses Skript muss mit sudo oder als root laufen."
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || die "Benoetigtes Kommando fehlt: $1"
}

confirm_or_exit() {
  if [[ "$FORCE" == "1" ]]; then
    return
  fi

  echo "Quelle : $SOURCE_DISK"
  echo "Ziel   : $TARGET_DISK"
  echo "Das Zielgeraet wird geloescht und als neue Boot-SSD aufgebaut."
  read -r -p "Weiter mit exakt diesem Clone? [yes/N] " answer
  [[ "$answer" == "yes" ]] || die "Abgebrochen."
}

cleanup() {
  sync || true
  umount "$WORK_ROOT/boot/firmware" 2>/dev/null || umount "$WORK_ROOT/boot" 2>/dev/null || true
  umount "$WORK_ROOT" 2>/dev/null || true
}

replace_if_present() {
  local file="$1"
  local old_value="$2"
  local new_value="$3"

  [[ -n "$old_value" ]] || return 0
  [[ -f "$file" ]] || return 0
  grep -q "$old_value" "$file" || return 0
  sed -i.bak "s|$old_value|$new_value|g" "$file"
}

trap cleanup EXIT

require_root
require_command findmnt
require_command lsblk
require_command parted
require_command mkfs.vfat
require_command mkfs.ext4
require_command rsync
require_command blkid
require_command sed
require_command awk
require_command grep

[[ -b "$SOURCE_DISK" ]] || die "Quelldisk nicht gefunden: $SOURCE_DISK"
[[ -b "$TARGET_DISK" ]] || die "Zieldisk nicht gefunden: $TARGET_DISK"
[[ "$ROOT_DISK" == "$SOURCE_DISK" ]] || die "Laufendes Root liegt nicht auf $SOURCE_DISK, sondern auf $ROOT_DISK"
[[ "$SOURCE_DISK" != "$TARGET_DISK" ]] || die "Quelle und Ziel duerfen nicht identisch sein"
[[ -n "$BOOT_SOURCE" ]] || die "Boot-Partition konnte nicht bestimmt werden"

section "Clone Plan"
echo "root disk     : $ROOT_DISK"
echo "source disk   : $SOURCE_DISK"
echo "target disk   : $TARGET_DISK"
echo "boot source   : $BOOT_SOURCE"
echo "boot path     : $BOOT_PATH"

confirm_or_exit

section "Check Backup Services"
systemctl start pi-backup.service
systemctl start pi-restore-check.service
systemctl is-active --quiet pi-backup.service || true
systemctl is-active --quiet pi-restore-check.service || true
systemctl show -p Result -p ExecMainStatus pi-backup.service pi-restore-check.service

section "Prepare Target"
umount "$TARGET_BOOT_PART" 2>/dev/null || true
umount "$TARGET_ROOT_PART" 2>/dev/null || true
wipefs -a "$TARGET_DISK"
parted -s "$TARGET_DISK" mklabel gpt
parted -s "$TARGET_DISK" mkpart primary fat32 1MiB "${TARGET_BOOT_SIZE_MIB}MiB"
parted -s "$TARGET_DISK" set 1 esp on
parted -s "$TARGET_DISK" mkpart primary ext4 "${TARGET_BOOT_SIZE_MIB}MiB" 100%
partprobe "$TARGET_DISK"
udevadm settle

[[ -b "$TARGET_BOOT_PART" ]] || die "Boot-Partition nicht erstellt: $TARGET_BOOT_PART"
[[ -b "$TARGET_ROOT_PART" ]] || die "Root-Partition nicht erstellt: $TARGET_ROOT_PART"

mkfs.vfat -F 32 "$TARGET_BOOT_PART"
mkfs.ext4 -F -L rootfs "$TARGET_ROOT_PART"

section "Mount Target"
mkdir -p "$WORK_ROOT"
mount "$TARGET_ROOT_PART" "$WORK_ROOT"
mkdir -p "$WORK_ROOT$BOOT_PATH"
mount "$TARGET_BOOT_PART" "$WORK_ROOT$BOOT_PATH"

section "Copy Root Filesystem"
rsync -aAXH --numeric-ids --delete --info=progress2 \
  --exclude='/dev/*' \
  --exclude='/proc/*' \
  --exclude='/sys/*' \
  --exclude='/tmp/*' \
  --exclude='/run/*' \
  --exclude='/mnt/*' \
  --exclude='/media/*' \
  --exclude='/lost+found' \
  --exclude="$BOOT_PATH/*" \
  / "$WORK_ROOT/"

section "Copy Boot Files"
rsync -aH --delete --info=progress2 "$BOOT_PATH/" "$WORK_ROOT$BOOT_PATH/"

section "Rewrite Boot And Mount Identifiers"
SOURCE_ROOT_PARTUUID="$(blkid -s PARTUUID -o value "$ROOT_DEVICE")"
SOURCE_BOOT_PARTUUID="$(blkid -s PARTUUID -o value "$BOOT_SOURCE")"
TARGET_ROOT_PARTUUID="$(blkid -s PARTUUID -o value "$TARGET_ROOT_PART")"
TARGET_BOOT_PARTUUID="$(blkid -s PARTUUID -o value "$TARGET_BOOT_PART")"
TARGET_ROOT_UUID="$(blkid -s UUID -o value "$TARGET_ROOT_PART")"
TARGET_BOOT_UUID="$(blkid -s UUID -o value "$TARGET_BOOT_PART")"

CMDLINE_FILE="$WORK_ROOT$BOOT_PATH/cmdline.txt"
FSTAB_FILE="$WORK_ROOT/etc/fstab"

replace_if_present "$CMDLINE_FILE" "$SOURCE_ROOT_PARTUUID" "$TARGET_ROOT_PARTUUID"
replace_if_present "$FSTAB_FILE" "$SOURCE_ROOT_PARTUUID" "$TARGET_ROOT_PARTUUID"
replace_if_present "$FSTAB_FILE" "$SOURCE_BOOT_PARTUUID" "$TARGET_BOOT_PARTUUID"

replace_if_present "$FSTAB_FILE" "$(blkid -s UUID -o value "$ROOT_DEVICE" || true)" "$TARGET_ROOT_UUID"
replace_if_present "$FSTAB_FILE" "$(blkid -s UUID -o value "$BOOT_SOURCE" || true)" "$TARGET_BOOT_UUID"

grep -q "$TARGET_ROOT_PARTUUID" "$CMDLINE_FILE" || die "cmdline.txt zeigt noch nicht auf die SSD-Rootpartition"

section "Validation"
echo "target boot partuuid : $TARGET_BOOT_PARTUUID"
echo "target root partuuid : $TARGET_ROOT_PARTUUID"
grep -E 'PARTUUID|UUID' "$FSTAB_FILE" || true
cat "$CMDLINE_FILE"

section "Done"
cat <<EOF
Clone abgeschlossen.

Naechste Schritte:
1. Pi sauber herunterfahren.
2. SD-Karte ausbauen.
3. Nur mit SSD booten.
4. Nach dem Boot mit 'findmnt -n -o SOURCE /' pruefen, dass Root auf $TARGET_ROOT_PART liegt.

Wichtig:
- Die ausgebaute SD-Karte nicht erneut zusammen mit der SSD im Pi betreiben.
- Genau so bleibt sie ein kaltes Fallback mit dem alten, unveraenderten Stand.
EOF