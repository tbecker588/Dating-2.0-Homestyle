# Time Capsule Backup Setup fuer den Pi

Diese Anleitung richtet taegliche Sicherungen auf Deine Time Capsule ein.

Stand aus Deinem Setup:

1. Host oder IP: 192.168.178.58
2. Freigabe: Data
3. Zielordner: PiBackup
4. Authentifizierung: SMB-Freigabe mit Benutzer und Passwort

Das Passwort wird bewusst nicht im Repo gespeichert.

## 1. Pakete auf dem Pi installieren

```bash
sudo apt-get update
sudo apt-get install -y cifs-utils rsync
```

## 2. Backup-Verzeichnisse anlegen

```bash
sudo mkdir -p /etc/pi-backup
sudo mkdir -p /srv/backups/pi5
sudo chown -R tom:tom /srv/backups/pi5
```

## 3. Konfigurationsdatei mit Deinen Time-Capsule-Zugangsdaten anlegen

```bash
sudo tee /etc/pi-backup/timecapsule.env >/dev/null <<'EOF'
TIME_CAPSULE_HOST=192.168.178.58
TIME_CAPSULE_SHARE=Data
TIME_CAPSULE_TARGET_DIR=PiBackup
TIME_CAPSULE_USER=admin
TIME_CAPSULE_PASSWORD=HIER_DEIN_PASSWORT_EINTRAGEN
TIME_CAPSULE_TRANSPORT=smbclient
TIME_CAPSULE_SMB_VERSION=1.0
TIME_CAPSULE_SMB_FALLBACKS="2.1 2.0 1.0"
TIME_CAPSULE_SMBCLIENT_MIN_PROTOCOL=CORE
TIME_CAPSULE_SMBCLIENT_MAX_PROTOCOL=NT1
LOCAL_OWNER_UID=1000
LOCAL_OWNER_GID=1000
RETENTION_DAYS=14
EOF
sudo chmod 600 /etc/pi-backup/timecapsule.env
```

Der direkte Pi-Zugriff sollte hier ueber `smbclient` laufen, nicht ueber `mount.cifs`, weil die Freigabe Legacy-SMB/NT1 akzeptiert, aber der Kernel-Mount unzuverlaessig ist.

## 4. Skript und systemd-Dateien installieren

Wenn die Dateien nur auf Deinem Mac im Repo liegen, zuerst auf den Pi kopieren:

```bash
scp "/Users/thomasbecker/Desktop/Xcode Projekte/Dating 2.0 HomeStyle/deploy/backup/pi-backup-to-timecapsule.sh" tom@pi5server.local:/home/tom/
scp "/Users/thomasbecker/Desktop/Xcode Projekte/Dating 2.0 HomeStyle/deploy/systemd/pi-backup.service" tom@pi5server.local:/home/tom/
scp "/Users/thomasbecker/Desktop/Xcode Projekte/Dating 2.0 HomeStyle/deploy/systemd/pi-backup.timer" tom@pi5server.local:/home/tom/
```

Danach auf dem Pi installieren:

```bash
sudo cp /home/tom/pi-backup-to-timecapsule.sh /usr/local/bin/pi-backup-to-timecapsule.sh
sudo chmod 755 /usr/local/bin/pi-backup-to-timecapsule.sh

sudo cp /home/tom/pi-backup.service /etc/systemd/system/pi-backup.service
sudo cp /home/tom/pi-backup.timer /etc/systemd/system/pi-backup.timer

sudo systemctl daemon-reload
sudo systemctl enable pi-backup.timer
sudo systemctl start pi-backup.timer
```

## 5. Erstes Backup manuell testen

```bash
sudo systemctl start pi-backup.service
sudo systemctl status pi-backup.service --no-pager
journalctl -u pi-backup.service -n 100 --no-pager
```

Wenn `smbclient` auf dem Pi fehlt:

```bash
sudo apt-get update
sudo apt-get install -y smbclient
```

## 6. Restore-Check

Der Restore-Check prueft, ob auf der Time Capsule der letzte vollstaendige Satz sichtbar ist.

```bash
sudo cp deploy/backup/pi-restore-check.sh /usr/local/bin/pi-restore-check.sh
sudo chmod 755 /usr/local/bin/pi-restore-check.sh
sudo cp deploy/systemd/pi-restore-check.service /etc/systemd/system/pi-restore-check.service
sudo cp deploy/systemd/pi-restore-check.timer /etc/systemd/system/pi-restore-check.timer
sudo systemctl daemon-reload
sudo systemctl start pi-restore-check.service
sudo systemctl status pi-restore-check.service --no-pager
journalctl -u pi-restore-check.service -n 50 --no-pager
```

Wenn der Restore-Check taeglich um 06:00 Uhr laufen soll:

```bash
sudo systemctl enable pi-restore-check.timer
sudo systemctl start pi-restore-check.timer
systemctl list-timers --all | grep pi-restore-check
```

Der erfolgreiche Output nennt mindestens:

1. `latest_manifest`
2. `latest_config`
3. `latest_web`
4. `latest_pocketbase`

## 6. Erwartete Daten auf der Time Capsule

Unter `Data/PiBackup/<hostname>/` landen danach getrennt:

1. `pocketbase/`
2. `config/`
3. `web/`
4. `manifests/`

## 7. Restore-Grundidee

Im Ernstfall:

1. PocketBase-Dienst stoppen
2. letztes `pb_data-*.tar.gz` entpacken
3. letztes `system-config-*.tar.gz` fuer Apache, cloudflared und systemd nutzen
4. Web-Ordner aus `dating-web-*.tar.gz` zurueckholen
5. Dienste wieder starten

## 8. Regelmaessige Kontrolle

```bash
systemctl list-timers --all | grep pi-backup
journalctl -u pi-backup.service -n 50 --no-pager
ls -lah /srv/backups/pi5
```

## 9. Taeglicher E-Mail-Report

Hinweis:

Dieser Abschnitt betrifft nur den Pi-Backup-Report.
Er beschreibt nicht den produktiven SMTP-Versand der Dating-App.
Der aktuelle Mailserver der Dating-App ist in `VPS_MAILSERVER_DOKUMENTATION.md` dokumentiert.

Ja, der Status kann taeglich per E-Mail rausgehen. Fuer Gmail brauchst Du dafuer ein SMTP-App-Passwort, nicht nur das normale Login-Passwort.

Wenn Gmail-App-Passwoerter im Google-Konto nicht verfuegbar sind, ist der empfohlene Weg Brevo als SMTP-Relay. Die konkrete Einrichtung steht in [BREVO_EMAIL_REPORT_SETUP.md](BREVO_EMAIL_REPORT_SETUP.md). Fuer Brevo mit Port `587` unterstuetzt das Report-Skript jetzt STARTTLS direkt.

Datei auf dem Pi anlegen:

```bash
sudo tee /etc/pi-backup/mail.env >/dev/null <<'EOF'
MAIL_TO=tbecker5881@gmail.com
MAIL_FROM=tbecker5881@gmail.com
SMTP_HOST=smtp.gmail.com
SMTP_PORT=465
SMTP_USER=tbecker5881@gmail.com
SMTP_PASSWORD=HIER_GMAIL_APP_PASSWORT_EINTRAGEN
EOF
sudo chmod 600 /etc/pi-backup/mail.env
```

Skript und Timer installieren:

```bash
sudo cp deploy/backup/pi-backup-email-report.sh /usr/local/bin/pi-backup-email-report.sh
sudo chmod 755 /usr/local/bin/pi-backup-email-report.sh
sudo cp deploy/systemd/pi-backup-email-report.service /etc/systemd/system/pi-backup-email-report.service
sudo cp deploy/systemd/pi-backup-email-report.timer /etc/systemd/system/pi-backup-email-report.timer
sudo systemctl daemon-reload
sudo systemctl enable pi-backup-email-report.timer
sudo systemctl start pi-backup-email-report.timer
```

Manueller Test:

```bash
sudo systemctl start pi-backup-email-report.service
sudo systemctl status pi-backup-email-report.service --no-pager
journalctl -u pi-backup-email-report.service -n 50 --no-pager
```

Der Report ist dann taeglich fuer 06:10 Uhr eingeplant, also direkt nach dem Restore-Check um 06:00 Uhr.