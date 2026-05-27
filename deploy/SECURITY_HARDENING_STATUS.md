# Security Hardening Status

Stand: 24.05.2026

Diese Datei dokumentiert die aktuell umgesetzten Sofortmassnahmen fuer den Produktstand ohne Ende-zu-Ende-Verschluesselung.

## Dating-Stack

1. Next.js lauscht nur noch lokal auf 127.0.0.1:3000.
2. PocketBase lauscht lokal auf 127.0.0.1:8090 und 127.0.0.1:8091.
3. Cloudflared zeigt fuer app.tobede.com auf Apache localhost und fuer dating-api.tobede.com auf PocketBase localhost.
4. SSH ist auf Key-Login reduziert und Root-/Passwort-Login sind deaktiviert.

## Zusatzdienste

1. Uptime Kuma auf 3001 und Netdata auf 19999 sind per DOCKER-USER-Regeln auf das LAN 192.168.178.0/24 begrenzt.
2. Home Assistant auf 8123 und Pironman auf 34001 sind per INPUT-Regeln auf das LAN 192.168.178.0/24 begrenzt.

## iPhone-Relevanz

1. Die iPhone-App verwendet https://dating-api.tobede.com als PocketBase-Basis-URL.
2. Registrierung bleibt oeffentlich erreichbar, damit neue Nutzer sich weiterhin anmelden koennen.
3. Anonyme Schreibzugriffe auf Dating2_0 und chat_messages sind blockiert.
4. Die LAN-only-Regeln fuer 8123 und 34001 sind absichtlich so gewaehlt, dass lokale iPhone-Nutzung im Heimnetz nicht abgeschnitten wird.

## Weiter offen

1. Chatinhalte liegen serverseitig weiterhin ohne E2EE im Klartext vor.
2. PocketBase-Regeln sollten regelmaessig gegen den aktuellen Clientvertrag geprueft werden.
3. Externe Admin-Zugaenge sollten weiterhin nicht ueber oeffentliche Pfade verfuegbar gemacht werden.