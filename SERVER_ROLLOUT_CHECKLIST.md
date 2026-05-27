# Server Rollout Checklist fuer Dating 2.0 HomeStyle

Diese Datei ist die praktische Arbeitsanleitung fuer den aktuellen Stand der iOS-App.
Sie beschreibt nur das, was fuer PocketBase und den bestehenden Server jetzt noch fehlt oder geprueft werden muss.

## Zielbild

Nach dieser Checkliste soll Folgendes funktionieren:

1. Registrierung und Login gegen PocketBase users
2. Genau ein Dating2_0-Record pro Benutzer
3. Discovery-Feed aus echten Dating2_0-Profilen
4. Remote-Sync fuer tokenBalance
5. Remote-Sync fuer Chatfreischaltungen
6. Remote-Sync fuer ausgehende und eingehende Kontaktanfragen

## A. Vorbereitungen auf dem Server

Vor jeder Aenderung:

1. PocketBase-Service stoppen oder Wartungsfenster einplanen
2. Backup von pb_data erstellen
3. Vorhandene Collection-Rules notieren oder exportieren

Minimaler Backup-Schritt auf dem Pi:

```bash
cd /opt/pocketbase
tar -czf pb_data-backup-$(date +%F-%H%M).tar.gz pb_data
```

Wenn PocketBase an einem anderen Ort liegt, den Pfad entsprechend anpassen.

## B. Collections pruefen

Es muessen diese Collections existieren:

1. users
2. Dating2_0

Wenn Dating2_0 fehlt, zuerst im PocketBase-Admin-UI anlegen.

## C. Felder in Dating2_0 anlegen oder pruefen

### Profilfelder

Diese Felder muss der Client lesen oder schreiben koennen:

1. authUserId
2. profileUUID
3. name
4. firstName
5. lastName
6. privateEmail
7. privatePhoneNumber
8. age
9. city
10. heightCm
11. weightKg
12. privateBirthDate
13. privateBirthPlace
14. privatePostalCode
15. privateStreetAndHouseNumber
16. gender
17. seekingGender
18. searchingFor
19. bio
20. interests
21. hobbies
22. personalityTraits
23. occupation
24. photoSystemName
25. localPhotoCount
26. hasConfirmedNoAIImages
27. verificationStatus
28. distanceKm
29. privatePreferredContact

### Sessionfelder

Diese Felder werden fuer die aktuelle Token- und Freigabelogik zusaetzlich benoetigt:

1. tokenBalance
2. chatUnlockedProfileUUIDs
3. unlockedContactProfileUUIDs
4. pendingOutgoingContactProfileUUIDs
5. pendingIncomingContactProfileUUIDs

Empfohlene Typen:

1. tokenBalance: number
2. die vier UUID-Listen: json array oder multiple select mit Textwerten

## D. Werteformat exakt halten

Die iOS-App erwartet fuer Enum-Felder diese RawValues:

gender und seekingGender:

1. female
2. male
3. diverse

privatePreferredContact:

1. none
2. email
3. phone
4. whatsapp
5. imessage

verificationStatus:

1. pending
2. verified

Wichtig:

1. hobbies speichert die RawValues aus dem Swift-Enum, nicht die deutschen Labels
2. personalityTraits speichert ebenfalls RawValues, nicht Anzeigenamen

## E. Rules setzen

### Dating2_0 List Rule

Live-Zielzustand:

```text
false
```

Dating2_0 ist jetzt nur noch der private Own-Profile-Record. Discovery, Search, Home und fremde Profilkarten laufen ueber Dating2_0_public.

### Dating2_0 View Rule

```text
authUserId = @request.auth.id
```

### Dating2_0 Create Rule

```text
authUserId = @request.auth.id
```

### Dating2_0 Update Rule

```text
authUserId = @request.auth.id
```

### Dating2_0 Delete Rule

```text
authUserId = @request.auth.id
```

### Dating2_0_public List Rule

```text
@request.auth.id != "" && (accountStatus = "active" || accountStatus = "")
```

### Dating2_0_public View Rule

```text
@request.auth.id != "" && (accountStatus = "active" || accountStatus = "")
```

### Dating2_0_public Create Rule

```text
authUserId = @request.auth.id
```

### Dating2_0_public Update Rule

```text
authUserId = @request.auth.id
```

### Dating2_0_public Delete Rule

```text
authUserId = @request.auth.id
```

## E1. Live-Cutover direkt im Admin

Diese Reihenfolge ist jetzt sicher fuer den produktiven Wechsel:

1. PocketBase Admin oeffnen.
2. Pruefen, dass Dating2_0_public existiert und nur oeffentliche Felder enthaelt.
3. Pruefen, dass Web und iPhone bereits den neuen Client-Code verwenden.
4. In Dating2_0 die List Rule auf false setzen.
5. In Dating2_0 die View, Create, Update und Delete Rules wie oben setzen.
6. In Dating2_0_public die List, View, Create, Update und Delete Rules wie oben setzen.
7. Speichern.
8. Sofort danach den produktiven Verifikationslauf aus var/pocketbase_post_cutover_check.sh starten.

## F. Bestehende Testdaten korrigieren

Fuer jeden Testnutzer in users:

1. Pruefen, ob genau ein Dating2_0-Record existiert
2. authUserId auf die users.id setzen
3. profileUUID setzen
4. Sessionfelder initialisieren

Empfohlene Initialwerte:

```json
{
  "tokenBalance": 0,
  "chatUnlockedProfileUUIDs": [],
  "unlockedContactProfileUUIDs": [],
  "pendingOutgoingContactProfileUUIDs": [],
  "pendingIncomingContactProfileUUIDs": []
}
```

## G. PocketBase mit der App gegentesten

Diese Reihenfolge ist absichtlich knapp und eindeutig:

1. Neuen Testnutzer in der App registrieren
2. Profilsetup abschliessen
3. Im PocketBase-Admin pruefen, ob ein Dating2_0-Record angelegt oder beschrieben wurde
4. App neu starten
5. Einloggen und pruefen, ob Profil wieder geladen wird
6. In Search pruefen, ob andere Profile aus Dating2_0 erscheinen
7. 10 Token kaufen
8. App neu starten und pruefen, ob tokenBalance erhalten bleibt
9. Chat fuer ein Profil freischalten
10. App neu starten und pruefen, ob der Chat aktiv bleibt

## H. Was noch nicht serverseitig sauber modelliert ist

Der aktuelle Client kann mit dem Profilrecord arbeiten, aber das ist nur eine Zwischenstufe.
Fuer den vollstaendigen und belastbaren Serverzustand fehlen danach noch eigene Collections:

1. contact_requests
2. chat_unlocks
3. optional wallets oder token_ledger

Empfohlene contact_requests-Felder:

1. senderProfileUUID
2. receiverProfileUUID
3. status
4. created
5. respondedAt
6. senderTokenCharged
7. receiverTokenCharged

Empfohlene status-Werte:

1. pending
2. accepted
3. declined
4. cancelled

Erst damit kannst Du beidseitige Zustimmung, offene Eingaenge und belastbare Tokenbuchung wirklich serverautoritativ abbilden.

## I. Entscheidung fuer die naechste Ausbaustufe

Wenn Du nur den aktuellen App-Stand zum Laufen bringen willst:

1. Dating2_0-Felder und Rules aus dieser Datei umsetzen

Wenn Du den Produktkern sauber machen willst:

1. Danach contact_requests und chat_unlocks als eigene Collections einfuehren
2. Anschliessend den iOS-Client von Arrays im Profilrecord auf diese Collections umstellen