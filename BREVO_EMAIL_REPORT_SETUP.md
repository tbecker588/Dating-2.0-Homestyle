# Brevo E-Mail-Report Setup fuer den Pi

Hinweis:

Diese Datei betrifft den Pi-Backup-Report und nicht den produktiven Mailversand der Dating-App.

Die Dating-App sendet seit der VPS-Migration ueber den eigenen SMTP-Server auf `mail.tobede.com`.
Der aktuelle produktive Stand ist in `VPS_MAILSERVER_DOKUMENTATION.md` dokumentiert.

Diese Variante sendet den taeglichen Backup-Report an Deine Gmail-Adresse, aber nicht ueber Gmail als SMTP-Absender, sondern ueber Brevo als SMTP-Relay.

Zieladresse:

1. `tbecker5881@gmail.com`

## Was Du in Brevo brauchst

In Brevo unter `Settings > SMTP & API > SMTP` brauchst Du:

1. SMTP-Login
2. SMTP-Key oder SMTP-Passwort
3. einen verifizierten Absender

Fuer SMTP-Relay laut Brevo:

1. Host: `smtp-relay.brevo.com`
2. Port mit SSL/TLS: `465`
3. Alternativ unverschluesselt oder STARTTLS: `587` oder `2525`
4. Fuer SMTP-Verbindungen den SMTP-Key verwenden, nicht den API-Key

Deine bereits gefundenen Werte:

1. Host: `smtp-relay.brevo.com`
2. Port: `587`
3. Login: `ac4c82001@smtp-brevo.com`

## Empfohlener Absender

Am saubersten ist ein verifizierter Absender wie zum Beispiel:

1. `backup@tobede.com`

Wenn Du in Brevo noch keinen Absender verifiziert hast, musst Du das dort einmal anlegen und bestaetigen.

## Pi-Konfiguration

Terminal Pi:

```bash
sudo tee /etc/pi-backup/mail.env >/dev/null <<'EOF'
MAIL_TO=tbecker5881@gmail.com
MAIL_FROM=backup@tobede.com
SMTP_HOST=smtp-relay.brevo.com
SMTP_PORT=587
SMTP_USER=ac4c82001@smtp-brevo.com
SMTP_PASSWORD=HIER_DEIN_BREVO_SMTP_KEY
EOF
sudo chmod 600 /etc/pi-backup/mail.env
```

Mit Port `587` waehlt das Skript automatisch den passenden SMTP-Modus mit STARTTLS.

## Manueller Versandstest

Terminal Pi:

```bash
sudo systemctl start pi-backup-email-report.service
sudo systemctl status pi-backup-email-report.service --no-pager
journalctl -u pi-backup-email-report.service -n 50 --no-pager
```

## Timer pruefen

Terminal Pi:

```bash
sudo systemctl status pi-backup-email-report.timer --no-pager
systemctl list-timers --all | grep pi-backup-email-report
```

## Erwartetes Ergebnis

Wenn Brevo korrekt eingerichtet ist:

1. `pi-backup-email-report.service` endet mit `status=0/SUCCESS`
2. die Mail geht an `tbecker5881@gmail.com`
3. der taegliche Lauf bleibt auf `06:10`