# SSD Health Monitoring auf dem Pi

Dieses Setup prueft die produktive SSD regelmaessig und sendet nur dann eine E-Mail, wenn etwas auffaellig ist oder Voraussetzungen fehlen.

## Enthalten

1. [deploy/backup/pi-ssd-health-check.sh](deploy/backup/pi-ssd-health-check.sh)
   Woechentlicher SSD-Check mit Mailwarnung

2. [deploy/systemd/pi-ssd-health-check.service](deploy/systemd/pi-ssd-health-check.service)
   systemd-Oneshot-Service

3. [deploy/systemd/pi-ssd-health-check.timer](deploy/systemd/pi-ssd-health-check.timer)
   Timer jeden Sonntag um 11:00

## Was geprueft wird

1. Root laeuft auf der erwarteten SSD
2. SSD-Geraet ist vorhanden
3. `fstrim.timer` ist enabled und active
4. `smartctl` ist installiert
5. SMART-/NVMe-Werte wie:
   `Critical Warning`, `Media and Data Integrity Errors`, `Percentage Used`, `Temperature`, `Unsafe Shutdowns`

## Wann eine Mail kommt

Eine Mail wird geschickt, wenn mindestens einer dieser Punkte zutrifft:

1. `smartctl` fehlt
2. die SSD ist nicht erreichbar
3. Root laeuft nicht auf der SSD
4. `fstrim.timer` ist nicht sauber aktiv
5. SMART meldet auffaellige Werte

Ohne Auffaelligkeit beendet sich das Skript still.

## Installation auf dem Pi

```bash
sudo install -m 755 /home/tom/pi-ssd-health-check.sh /usr/local/bin/pi-ssd-health-check.sh
sudo install -m 644 /home/tom/pi-ssd-health-check.service /etc/systemd/system/pi-ssd-health-check.service
sudo install -m 644 /home/tom/pi-ssd-health-check.timer /etc/systemd/system/pi-ssd-health-check.timer
sudo systemctl daemon-reload
sudo systemctl enable --now pi-ssd-health-check.timer
```

## Wichtige Voraussetzung

Fuer echte SMART-/NVMe-Werte muss auf dem Pi `smartctl` vorhanden sein. Wenn es fehlt, bekommst Du eine Warnmail.

Typisch auf Raspberry Pi OS:

```bash
sudo apt update
sudo apt install -y smartmontools
```

## Manueller Test

Mit erzwungenem Report auch ohne Fehler:

```bash
sudo FORCE_REPORT=1 /usr/local/bin/pi-ssd-health-check.sh
```

Oder ueber systemd:

```bash
sudo systemctl start pi-ssd-health-check.service
systemctl status pi-ssd-health-check.service --no-pager
journalctl -u pi-ssd-health-check.service -n 50 --no-pager
```