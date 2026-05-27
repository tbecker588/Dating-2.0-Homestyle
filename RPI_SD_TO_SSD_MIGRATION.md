# Raspberry Pi 5: SD auf SSD klonen

Dieser Ablauf ist auf Deinen gewuenschten Zielzustand zugeschnitten:

- laufendes System bootet aktuell von SD
- SSD wird als neue Arbeitsdisk aufgebaut
- die SD wird danach ausgebaut
- die SD bleibt ein kaltes Notfall-Fallback und steckt danach nicht mehr im Pi

## Aktueller Ist-Zustand

Der bereits ausgefuehrte Preflight hat gezeigt:

- Root laeuft auf /dev/mmcblk0
- SSD ist als /dev/nvme0n1 sichtbar
- Backup- und Restore-Checks waren zuletzt erfolgreich

## Wichtiges Prinzip

Die SD-Karte soll nach dem Clone unveraendert als Rueckfallmedium bleiben. Deshalb gilt:

- Clone von SD auf SSD
- danach Pi herunterfahren
- SD physisch entfernen
- erster Produktivstart nur mit SSD

Die SD danach nicht zusammen mit der SSD im Pi lassen. So vermeidest Du doppelte bootfaehige Systemmedien mit identischer Historie im selben Geraet.

## Empfohlener Weg

Nutze das vorbereitete Skript [deploy/backup/pi-clone-sd-to-ssd.sh](deploy/backup/pi-clone-sd-to-ssd.sh).

Das Skript macht genau diese Schritte:

1. prueft, dass das laufende Root wirklich auf /dev/mmcblk0 liegt
2. prueft, dass das Ziel /dev/nvme0n1 existiert
3. startet vor dem Schreiben Backup und Restore-Check
4. loescht und partitioniert die SSD neu
5. kopiert Root und Boot per rsync auf die SSD
6. schreibt die Boot-Referenzen auf die neue SSD um
7. stoppt erst dann mit klaren Anweisungen fuer Ausbau der SD

## Ausfuehrung auf dem Pi

Wenn das Skript im Repo auf den Pi kopiert wurde:

```bash
sudo bash /usr/local/bin/pi-clone-sd-to-ssd.sh
```

Oder direkt aus dem Repo:

```bash
cd /pfad/zum/repo
sudo bash deploy/backup/pi-clone-sd-to-ssd.sh
```

Das Skript fragt vor dem Loeschen der SSD noch einmal explizit mit yes nach.

## Nach dem Clone

1. Pi sauber herunterfahren
2. SD-Karte entfernen
3. nur mit SSD starten
4. danach pruefen:

```bash
findmnt -n -o SOURCE /
lsblk -o NAME,PATH,SIZE,FSTYPE,TYPE,MOUNTPOINT
```

Erwartung: Root liegt dann auf /dev/nvme0n1p2.

## Danach sofort pruefen

```bash
sudo systemctl start pi-backup.service
sudo systemctl start pi-restore-check.service
sudo systemctl start pi-backup-email-report.service
```

So ist bestaetigt, dass das neue SSD-System vollständig arbeitet.

## Abbruchkriterien

Sofort stoppen, wenn:

- das Skript meldet, dass Root nicht auf /dev/mmcblk0 liegt
- das Zielgeraet nicht /dev/nvme0n1 ist
- waehrend rsync I/O-Fehler auf der SSD auftauchen
- nach dem Kopieren cmdline.txt nicht auf die SSD-Rootpartition zeigt

## Fallback-Logik

Wenn der SSD-Boot fehlschlaegt:

1. Pi ausschalten
2. SSD im Zweifel abklemmen
3. alte SD wieder einsetzen
4. von der SD starten

Genau deshalb wird die SD nach dem Clone nicht weiter im laufenden System benutzt.