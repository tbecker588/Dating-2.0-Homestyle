# Time Capsule Backup ueber den Mac

Dieser Weg ist der robuste Fallback, wenn der Pi die Time Capsule wegen altem SMB1 nicht direkt mounten kann.

## Architektur

1. Der Pi schreibt taeglich lokale Sicherungen nach `/srv/backups/pi5`.
2. Der Mac verbindet sich mit dem Pi per SSH.
3. Der Mac schiebt den Ordner auf die bereits vom Mac erreichbare Time-Capsule-Freigabe.

## 1. Pi auf lokale Sicherung umstellen

Auf dem Pi in `/etc/pi-backup/timecapsule.env` diese Zeile setzen oder ergaenzen:

```bash
TIME_CAPSULE_SYNC_ENABLED=0
```

Danach:

```bash
sudo systemctl start pi-backup.service
sudo systemctl status pi-backup.service --no-pager
ls -lah /srv/backups/pi5
```

## 2. Time Capsule auf dem Mac im Finder verbinden

Im Finder `cmd + K` und dann zum Beispiel:

```text
smb://192.168.178.58/Data
```

Wenn die Freigabe verbunden ist, liegt sie normalerweise unter `/Volumes/Data`.

## 3. Mac-Konfigurationsdatei anlegen

```bash
mkdir -p "$HOME/.config"
cat > "$HOME/.config/pi-backup-sync.env" <<'EOF'
PI_SSH_HOST=pi5server.local
PI_SSH_USER=tom
PI_BACKUP_SOURCE=/srv/backups/pi5
TIME_CAPSULE_MOUNT=/Volumes/Data
TIME_CAPSULE_TARGET_DIR=PiBackup
EOF
chmod 600 "$HOME/.config/pi-backup-sync.env"
```

## 4. Sync-Skript manuell testen

```bash
bash "/Users/thomasbecker/Desktop/Xcode Projekte/Dating 2.0 HomeStyle/deploy/backup/mac-sync-pi-backups-to-timecapsule.sh"
```

## 5. LaunchAgent aktivieren

```bash
mkdir -p "$HOME/Library/LaunchAgents"
cp "/Users/thomasbecker/Desktop/Xcode Projekte/Dating 2.0 HomeStyle/deploy/launchd/com.tobede.pi-backup-sync.plist" "$HOME/Library/LaunchAgents/com.tobede.pi-backup-sync.plist"
launchctl unload "$HOME/Library/LaunchAgents/com.tobede.pi-backup-sync.plist" 2>/dev/null || true
launchctl load "$HOME/Library/LaunchAgents/com.tobede.pi-backup-sync.plist"
```

## 6. Kontrolle

```bash
launchctl list | grep com.tobede.pi-backup-sync
tail -n 50 /tmp/com.tobede.pi-backup-sync.log
ls -lah /Volumes/Data/PiBackup
```