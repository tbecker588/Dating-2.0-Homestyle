# VPS Mailserver Dokumentation fuer ToBeDe

Diese Datei beschreibt den aktuellen produktiven Stand des Mailversands fuer die Dating-App.

## 1. Ziel

Die Dating-App sendet ihre Verifikations-, Passwort-Reset- und sonstigen Auth-Mails nicht mehr ueber Brevo, sondern ueber einen eigenen VPS-Mailserver.

Die Clients senden weiterhin nicht selbst direkt E-Mails. Die zentrale Mail-Stelle bleibt PocketBase.

Der technische Pfad ist jetzt:

1. Web oder iPhone-App loesen in PocketBase eine Mail aus
2. PocketBase verbindet sich per SMTP zu `mail.tobede.com`
3. Der Leaseweb-VPS liefert die Mail ins Internet aus

## 2. Produktiver Stand

### VPS

1. Provider: Leaseweb
2. IPv4: `178.162.245.86`
3. IPv6: `2a00:c98:400f:115:1c00:deff:fe00:10ce`
4. Hostname: `mail.tobede.com`
5. PTR / Reverse DNS fuer IPv4: `mail.tobede.com`
6. Betriebssystem: Ubuntu 26.04 LTS

### Mailserver

1. MTA: Postfix
2. DKIM: OpenDKIM
3. Submission-Port: `587`
4. Transportverschluesselung: STARTTLS
5. TLS-Zertifikat: Let's Encrypt fuer `mail.tobede.com`

### Wichtige Ursache aus dem Setup

Die SMTP-Authentifizierung funktionierte erst stabil, nachdem der `submission`-Dienst in `/etc/postfix/master.cf` nicht mehr im Chroot lief.

Aktiver produktiver Eintrag:

```txt
submission inet n       -       n       -       -       smtpd
```

Das dritte Feld ist `n` statt `y`.

## 3. PocketBase Mail Settings

Diese Werte gelten aktuell fuer die Dating-PocketBase unter `https://dating-api.tobede.com/_/`.

1. SMTP host: `mail.tobede.com`
2. Port: `587`
3. Username: `pocketbase@tobede.com`
4. Password: siehe aktueller Wert in PocketBase oder auf dem VPS in `/root/pocketbase_smtp_password.txt`
5. Sender name: `ToBeDe`
6. Sender address: `noreply@tobede.com`
7. EHLO/HELO domain: `mail.tobede.com`
8. TLS encryption: die STARTTLS-kompatible Option in PocketBase
9. Auth method: `PLAIN`

Wichtig:

1. Port `587` erwartet STARTTLS
2. Implizites SSL/TLS wie bei Port `465` darf hier nicht verwendet werden
3. Wenn PocketBase bei TLS `Always` mit einer TLS-Handshake-Fehlermeldung scheitert, ist die falsche TLS-Option gewaehlt

## 4. DNS-Stand

### Bereits gesetzt

1. `mail.tobede.com` A -> `178.162.245.86`
2. `mail.tobede.com` AAAA -> `2a00:c98:400f:115:1c00:deff:fe00:10ce`
3. SPF auf `tobede.com` erweitert
4. DKIM-Record `default._domainkey.tobede.com` gesetzt
5. PTR fuer `178.162.245.86` -> `mail.tobede.com`

### Aktueller SPF

```txt
v=spf1 include:_spf.mx.cloudflare.net a:mail.tobede.com ip4:178.162.245.86 ~all
```

Hinweis:

Der SPF-Eintrag deckt aktuell nur IPv4 ab. Da der VPS auch eine oeffentliche IPv6-Adresse hat, sollte zusaetzlich noch `ip6:2a00:c98:400f:115:1c00:deff:fe00:10ce` aufgenommen werden, damit kuenftige Zustellungen ueber IPv6 ebenfalls sauber SPF-ausgerichtet sind.

### Aktueller DKIM-Selector

1. Name: `default._domainkey`
2. Domain: `tobede.com`

### Aktueller DMARC-Stand

Der produktive DMARC-Eintrag ist derzeit noch defensiv:

```txt
v=DMARC1; p=none
```

Das ist fuer die Einfuehrungsphase des neuen Mailservers in Ordnung. Fuer die reine Zustellbarkeit ist `p=none` nicht schaedlich, es liefert aber noch keine zusaetzliche Schutzwirkung.

## 5. Welche Mails jetzt ueber den VPS laufen

Fuer die Dating-App laufen jetzt ueber den VPS-Mailserver:

1. Verifikations-Mails
2. Passwort-Reset-Mails
3. sonstige PocketBase-Auth-Mails der Dating-Instanz

Seit der Pi-Migration laufen ausserdem ueber den VPS-Mailserver:

1. taeglicher Pi-Backup-Report
2. SD-Refresh-Reminder
3. SSD-Health-Check-Mails

## 6. Kann Brevo geloescht werden?

### Fuer die Dating-App

Ja, fuer die Dating-PocketBase wird Brevo nicht mehr benoetigt, sobald diese Punkte erfuellt sind:

1. Testmail aus PocketBase kommt an
2. echte Verify- oder Reset-Mail aus der Dating-App kommt an
3. SPF, DKIM und PTR sind gesetzt

Diese Punkte sind fuer den neuen VPS-Mailpfad bereits technisch vorbereitet bzw. validiert.

### Live bestaetigt am 27.05.2026

1. Passwort-Reset-Mail aus der produktiven Dating-PocketBase wurde erfolgreich ueber den VPS-Mailserver an Gmail zugestellt
2. Gmail hat die Mail angenommen, aber zunaechst im Spam einsortiert
3. Eine direkte Testmail vom VPS an dieselbe Gmail-Adresse wurde ebenfalls zugestellt und in Gmail sichtbar

Schlussfolgerung:

1. Der Versand ueber den VPS funktioniert end-to-end
2. Brevo wird fuer den produktiven Versand nicht mehr benoetigt
3. Die verbleibende Aufgabe ist Reputation und Inbox-Placement, nicht mehr die technische SMTP-Funktion

### Fuer den gesamten Account

Nach der Pi-Migration gibt es keinen bekannten produktiven Brevo-Mailpfad mehr.

Brevo taucht aktuell noch an mehreren Stellen auf:

1. in alten oder historischen Dokus
2. in Cloudflare-DNS als Brevo-Relikte
3. in DMARC als `rua=mailto:rua@dmarc.brevo.com`
4. im Repo fuer Pi-Backup-Mailreports als eigener alter Versandweg

Das bedeutet:

1. Brevo ist fuer die Dating-App nicht mehr noetig
2. Brevo kann aber fuer andere Nebenpfade oder historische DNS-Eintraege noch sichtbar sein
3. Vor dem Loeschen des gesamten Brevo-Accounts erst diese Reststellen bewusst bereinigen

### Live gepruefter Migrationsstand

Am Pi wurde der produktive Backup-Mailpfad live auf den VPS umgestellt und validiert.
Die Datei `/etc/pi-backup/mail.env` verwendet jetzt:

1. `SMTP_HOST=mail.tobede.com`
2. `SMTP_PORT=587`
3. `SMTP_USER=pocketbase@tobede.com`

Der Live-Test von `pi-backup-email-report.service` endete mit `status=0/SUCCESS`.

## 7. Sichere Reihenfolge zum Abschalten von Brevo

1. In PocketBase verifizieren, dass der Versand stabil ueber `mail.tobede.com` funktioniert
2. Eine echte Verify-Mail aus der App testen
3. Eine echte Passwort-Reset-Mail aus der App testen
4. pruefen, dass die Pi-Report-Mails ueber den VPS laufen
5. DMARC `rua` von Brevo loesen
6. Brevo-DNS-Altlasten entfernen
7. erst ganz am Ende den Brevo-Account loeschen

## 8. Brevo-Reststellen, die vor kompletter Loeschung geprueft werden sollen

### Im Repo

1. `BREVO_EMAIL_REPORT_SETUP.md`
2. Hinweise in `TIME_CAPSULE_BACKUP_SETUP.md`
3. alte Brevo-Referenzen in `POCKETBASE_SETUP.md`

### Live auf dem Pi

1. `/etc/pi-backup/mail.env` zeigt jetzt auf `mail.tobede.com`
2. die Skripte fuer Backup-Report, SD-Reminder und SSD-Health-Check verwenden damit ebenfalls den VPS-Mailserver

### In Cloudflare

1. `brevo1._domainkey`
2. `brevo2._domainkey`
3. `brevo-code` TXT
4. DMARC `rua@dmarc.brevo.com`

Nicht loeschen, solange nicht klar ist, ob sie noch fuer andere Pfade benoetigt werden.

## 9. Operative Pruefungen

### DNS

```sh
dig +short A mail.tobede.com
dig +short AAAA mail.tobede.com
dig +short TXT tobede.com
dig +short TXT default._domainkey.tobede.com
host 178.162.245.86
```

### TLS / SMTP

```sh
echo | openssl s_client -starttls smtp -connect mail.tobede.com:587 -servername mail.tobede.com
```

### SMTP-Login auf dem VPS testen

```sh
python3 - <<'PY'
import smtplib, ssl, pathlib
password = pathlib.Path('/root/pocketbase_smtp_password.txt').read_text().strip()
ctx = ssl.create_default_context()
with smtplib.SMTP('mail.tobede.com', 587, timeout=20) as server:
    server.ehlo()
    server.starttls(context=ctx)
    server.ehlo()
    server.login('pocketbase@tobede.com', password)
    print('SMTP_AUTH_OK')
PY
```

## 10. Passwortrotation fuer SMTP

## 11. Aktuelle Zustellbarkeitslage

Stand 27.05.2026:

1. SPF, DKIM, PTR und TLS sind aktiv und technisch funktionsfaehig
2. Gmail nimmt Mails vom VPS an
3. Der neue Mailserver hat noch keine gewachsene Reputation, daher koennen erste Mails im Spam landen

Die naechsten sinnvollen Optimierungen sind:

1. SPF um die produktive IPv6-Adresse erweitern
2. geringe und reale Versandmengen fuer ein sauberes Warmup beibehalten
3. empfangene Mails in Gmail aktiv als "Kein Spam" markieren
4. spaeter DMARC schrittweise verschaerfen, wenn der Versand stabil laeuft

Wenn das SMTP-Passwort geaendert werden soll:

1. neues Passwort auf dem VPS in `/root/pocketbase_smtp_password.txt` schreiben
2. mit `saslpasswd2` fuer `pocketbase@tobede.com` aktualisieren
3. Dateirechte von `/etc/sasldb2` beibehalten
4. direkt danach SMTP-Login testen
5. erst dann denselben Wert in PocketBase eintragen

## 11. Offene Verbesserungen

1. DMARC spaeter von `p=none` auf strenger umstellen
2. DMARC-Reporting von Brevo entkoppeln
3. Brevo-DNS-Altlasten kontrolliert entfernen
4. veraltete Brevo-Dokumentation nur dann loeschen, wenn alle Nebenpfade migriert sind