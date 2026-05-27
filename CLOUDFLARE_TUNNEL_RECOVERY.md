# Cloudflare Tunnel Recovery fuer dating-api.tobede.com

Ausgangslage:

- dating-api.tobede.com liefert HTTP 530
- Cloudflare zeigt Error 1033
- die PocketBase-Admin-Oberflaeche wirkt dadurch leer oder gar nicht erreichbar
- die vorhandenen lokalen JSON-Snapshots sprechen eher fuer Erreichbarkeitsprobleme als fuer echte Datenloeschung

## Ziel

1. cloudflared wieder verbinden
2. PocketBase lokal auf dem Pi pruefen
3. danach erst die Collections users und Dating2_0 im Admin-UI kontrollieren

## 1. Direkt auf dem Pi pruefen

Wenn SSH wieder funktioniert oder Du direkt am Pi-Terminal bist:

```bash
hostname
whoami
ip -4 addr show
sudo systemctl status cloudflared --no-pager
sudo journalctl -u cloudflared -n 120 --no-pager
```

Worauf achten:

1. Dienst active oder running
2. keine dauernden reconnect- oder authentication-Fehler
3. keine kaputte config.yml oder fehlende tunnel credentials

## 2. cloudflared hart neu starten

```bash
sudo systemctl restart cloudflared
sleep 3
sudo systemctl status cloudflared --no-pager
sudo journalctl -u cloudflared -n 80 --no-pager
```

Wenn cloudflared nicht als systemd-Dienst existiert:

```bash
ps -ef | grep cloudflared | grep -v grep
sudo pkill -f cloudflared || true
cloudflared tunnel run
```

## 3. Tunnel-Konfiguration kontrollieren

Typische Orte:

```bash
sudo ls -la /etc/cloudflared
sudo cat /etc/cloudflared/config.yml
```

Pruefen:

1. der Tunnelname stimmt
2. die credentials-file existiert
3. dating-api.tobede.com zeigt auf den richtigen lokalen Origin

Fuer PocketBase ist typischerweise sinnvoll:

```yaml
ingress:
  - hostname: dating-api.tobede.com
    service: http://127.0.0.1:8090
  - service: http_status:404
```

Wenn PocketBase lokal nicht auf 8090 laeuft, den echten Port einsetzen.

## 4. PocketBase lokal ohne Cloudflare pruefen

Auf dem Pi selbst:

```bash
ps -ef | grep pocketbase | grep -v grep
sudo ss -ltnp | grep 8090 || true
curl -i http://127.0.0.1:8090/api/health
```

Erwartung:

1. PocketBase-Prozess laeuft
2. ein lokaler Port lauscht
3. /api/health antwortet lokal nicht mit 530, sondern normal mit 200

Wenn das lokal schon nicht geht, liegt das Problem nicht bei Cloudflare, sondern bei PocketBase selbst.

## 5. Danach extern gegenpruefen

Sobald cloudflared und PocketBase lokal sauber laufen:

```bash
curl -i https://dating-api.tobede.com/api/health
curl -i https://dating-api.tobede.com/_/
```

Erwartung:

1. kein 530 mehr
2. /api/health liefert 200
3. /_/ zeigt wieder PocketBase statt Cloudflare Error 1033

## 6. Erst dann Daten pruefen

Wenn der Tunnel wieder steht, dann die Records pruefen:

```bash
TOKEN="DEIN_USERS_TOKEN"

curl -s "https://dating-api.tobede.com/api/collections/Dating2_0/records?perPage=10" \
  -H "Authorization: Bearer $TOKEN"

curl -s -X POST "https://dating-api.tobede.com/api/collections/users/auth-refresh" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json"
```

## 7. Wichtige Einordnung

Wenn das Admin-UI waehrend Error 1033 leer aussieht, ist das kein Beweis fuer geloeschte Collections oder Records.

Die bisherigen lokalen Snapshots sprechen dafuer, dass Dating2_0-Daten zuletzt vorhanden waren, unter anderem:

1. Thomas Becker
2. Julia aus Dortmund
3. Testprofil

Darum gilt die Reihenfolge strikt:

1. Tunnel reparieren
2. lokalen PocketBase-Origin pruefen
3. externe Erreichbarkeit pruefen
4. erst dann Daten und Collections bewerten