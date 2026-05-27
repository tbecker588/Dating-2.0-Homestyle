# SSH Config fuer den Pi ueber feste LAN-IP

Empfohlener Host:

- Pi LAN-IP: 192.168.178.105
- Benutzer: tom
- Key: ~/.ssh/id_ed25519

## Eintrag fuer ~/.ssh/config

Diesen Block in Deine lokale Datei ~/.ssh/config eintragen:

```sshconfig
Host pi5
    HostName 192.168.178.105
    User tom
    IdentityFile ~/.ssh/id_ed25519
    IdentitiesOnly yes
    AddressFamily inet
    ServerAliveInterval 30
    ServerAliveCountMax 3
```

## Danach testen

```bash
ssh-add ~/.ssh/id_ed25519
ssh pi5
```

## Empfehlung

- Fuer Deployments und Admin-Schritte immer ssh pi5 verwenden
- pi5server.local nur noch fuer unverbindliche Tests, nicht fuer wichtige Deploy-Befehle
- Wenn moeglich WLAN am Pi deaktivieren, solange LAN aktiv ist

## Nuetzliche Beispiele

```bash
scp /tmp/tobede-paypal-deploy.tar.gz pi5:/tmp/
ssh pi5 'hostname && whoami && ip -4 addr show'
ssh pi5 'cd /home/tom/dating-web/web && npm run build'
```