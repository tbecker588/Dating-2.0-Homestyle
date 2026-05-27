# Pi Backup Betrieb

Der Pi hat jetzt fuenf regelmaessige Jobs fuer Sicherung, Kontrolle und Storage-Pflege.

## Aktive Jobs

1. `pi-backup.timer`
   Uhrzeit: taeglich `03:15`
   Aufgabe: erstellt und uebertraegt den Backup-Satz auf die Time Capsule

2. `pi-restore-check.timer`
   Uhrzeit: taeglich `06:00`
   Aufgabe: prueft, ob der letzte vollstaendige Sicherungssatz auf der Time Capsule sichtbar ist

3. `pi-backup-email-report.timer`
   Uhrzeit: taeglich `06:10`
   Aufgabe: sendet den Statusbericht per E-Mail

4. `pi-sd-refresh-reminder.timer`
   Uhrzeit: monatlich am `01.` um `10:00`
   Aufgabe: erinnert per E-Mail daran, die SD-Karte einzustecken und als kaltes Fallback auf den SSD-Stand zu bringen

5. `pi-ssd-health-check.timer`
   Uhrzeit: sonntags `11:00`
   Aufgabe: prueft SSD-Gesundheit und meldet nur bei Auffaelligkeiten per E-Mail

## Bedeutungen

1. `pi backup okay`
   letzter Backup-Lauf erfolgreich und Restore-Check erfolgreich

2. `pi backup not okay`
   mindestens ein Teil ist fehlgeschlagen oder unvollstaendig

## Schnellpruefung

Terminal Pi:

```bash
systemctl list-timers --all | grep -E 'pi-backup|pi-restore-check|pi-backup-email-report|pi-sd-refresh-reminder|pi-ssd-health-check'
```

Terminal Pi:

```bash
systemctl status pi-backup.service --no-pager
systemctl status pi-restore-check.service --no-pager
systemctl status pi-backup-email-report.service --no-pager
systemctl status pi-sd-refresh-reminder.service --no-pager
systemctl status pi-ssd-health-check.service --no-pager
```

Terminal Pi:

```bash
journalctl -u pi-backup.service -n 30 --no-pager
journalctl -u pi-restore-check.service -n 30 --no-pager
journalctl -u pi-backup-email-report.service -n 30 --no-pager
journalctl -u pi-sd-refresh-reminder.service -n 30 --no-pager
journalctl -u pi-ssd-health-check.service -n 30 --no-pager
```

## Wichtige Dateien

1. `/etc/pi-backup/timecapsule.env`
2. `/etc/pi-backup/mail.env`
3. `/usr/local/bin/pi-backup-to-timecapsule.sh`
4. `/usr/local/bin/pi-restore-check.sh`
5. `/usr/local/bin/pi-backup-email-report.sh`
6. `/usr/local/bin/pi-sync-ssd-to-sd.sh`
7. `/usr/local/bin/pi-sd-refresh-reminder.sh`
8. `/usr/local/bin/pi-ssd-health-check.sh`

## SD-Fallback auffrischen

Einmal im Monat kommt eine Erinnerungs-Mail.

Wenn die SD aktualisiert werden soll:

```bash
sudo /usr/local/bin/pi-sync-ssd-to-sd.sh
```

Danach den Pi sauber herunterfahren und die SD wieder entfernen, damit sie ein kaltes Fallback bleibt.

## SSD-Fruehwarnung

Wenn `smartctl` installiert ist, prueft der Pi jeden Sonntag die SSD-Werte.

Installation von `smartctl` auf dem Pi:

```bash
sudo apt update
sudo apt install -y smartmontools
```

Manueller Test:

```bash
sudo FORCE_REPORT=1 /usr/local/bin/pi-ssd-health-check.sh
```

## Zielstruktur auf der Time Capsule

Unter `Data/PiBackup/pi5server/` liegen:

1. `config/`
2. `manifests/`
3. `pocketbase/`
4. `web/`