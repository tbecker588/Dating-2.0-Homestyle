# PocketBase Setup fuer Dating 2.0 HomeStyle

## 0. Kritischer Hinweis vorab

Die bisherige Zwischenloesung mit einer Dating2_0-List-Rule wie

```text
@request.auth.id != ""
```

ist fuer den Live-Betrieb ungeeignet.

Der Live-Rulecheck hat bestaetigt, dass damit fuer eingeloggte Benutzer sensible Fremddaten aus Dating2_0 sichtbar werden koennen, unter anderem:

1. privateEmail
2. privatePhoneNumber
3. privateBirthDate
4. authUserId
5. tokenBalance
6. pendingIncomingContactProfileUUIDs
7. pendingOutgoingContactProfileUUIDs
8. unlockedContactProfileUUIDs
9. Verifizierungs- und Zahlungsfelder

Konsequenz:

1. Dating2_0 darf nicht gleichzeitig Discovery-Quelle und private Own-Profile-Collection sein.
2. Die sichere Zielstruktur braucht eine saubere Trennung zwischen privaten und oeffentlichen Daten.
3. Erst nach Umstellung von Web und iPhone auf eine Public-Collection darf die Dating2_0-List-Rule auf false gezogen werden.

## 1. Sichere Zielstruktur

Diese App sollte in PocketBase mindestens vier Collections verwenden:

1. users
2. Dating2_0
3. Dating2_0_public
4. chat_messages

Dabei gilt:

1. users ist nur fuer Auth.
2. Dating2_0 enthaelt nur das private Vollprofil und den privaten Sessionzustand des eingeloggten Users.
3. Dating2_0_public enthaelt nur die Felder, die im Discovery-Feed und in oeffentlichen Profilkarten sichtbar sein duerfen.
4. chat_messages enthaelt die Chatnachrichten.

## 2. Collection users

Normale PocketBase-Auth-Collection.

Erwartetes Verhalten:

1. Login ueber api/collections/users/auth-with-password
2. Registrierung ueber api/collections/users/records
3. Die App verwendet users.id als authUserId im privaten Profilrecord

Wichtig:

Die users-Collection muss oeffentliche Registrierung erlauben. Wenn api/collections/users/records anonym mit Only superusers can perform this action antwortet, ist die Registrierung serverseitig gesperrt.

## 3. Collection Dating2_0

Dating2_0 bleibt die private Own-Profile-Collection. Hier darf pro authUserId genau ein Record existieren.

### Private und sessionnahe Felder

Diese Felder gehoeren in Dating2_0:

| Feldname | Typ | Zweck |
| --- | --- | --- |
| authUserId | text | Verknuepfung zur users.id |
| profileUUID | text | Stabile UUID des Profils |
| name | text | Vollstaendiger Name fuer das eigene Profil |
| firstName | text | Fuer eigenes Profil und Sync |
| lastName | text | Privat |
| privateEmail | email oder text | Privat |
| privatePhoneNumber | text | Privat |
| privateBirthDate | date oder text ISO8601 | Privat |
| privateBirthPlace | text | Privat |
| privatePostalCode | text | Privat |
| privateStreetAndHouseNumber | text | Privat |
| privatePreferredContact | text | Privat |
| tokenBalance | number | Token-Guthaben |
| chatUnlockedProfileUUIDs | json array oder select multiple | Freigeschaltete Chats |
| unlockedContactProfileUUIDs | json array oder select multiple | Freigegebene Kontakte |
| pendingOutgoingContactProfileUUIDs | json array oder select multiple | Offene ausgehende Kontaktanfragen |
| pendingIncomingContactProfileUUIDs | json array oder select multiple | Offene eingehende Kontaktanfragen |
| verificationStatus | text | Moderations- und Freigabestatus |
| verificationFrontImage | file | Privat |
| verificationBackImage | file | Privat |
| verificationHologramImage | file | Privat |
| verificationSelfieImage | file | Privat |
| verificationSubmittedAt | text | Privat |
| verificationPrecheckSummary | text | Privat |
| verificationPrecheckDetails | text | Privat |
| lastTokenPurchaseAt | text | Privat |
| lastTokenPurchaseCaptureID | text | Privat |
| lastTokenPurchaseOrderID | text | Privat |

### Oeffentliche Felder, die hier aus Client-Sicht mitlaufen duerfen

Diese Felder koennen in Dating2_0 vorhanden sein, werden aber nur fuer das eigene Profil gelesen und gehoeren gespiegelt nach Dating2_0_public:

| Feldname | Typ | Zweck |
| --- | --- | --- |
| age | number | Oeffentliche Anzeige |
| city | text | Oeffentliche Anzeige |
| heightCm | number | Oeffentliche Anzeige |
| weightKg | number | Oeffentliche Anzeige |
| hasChildren | bool | Oeffentliche Angabe Kinder ja oder nein |
| gender | text | Oeffentliche Anzeige |
| seekingGender | text | Oeffentliche Anzeige |
| searchingFor | text | Oeffentliche Anzeige |
| bio | text | Oeffentliche Anzeige |
| interests | json array oder select multiple | Oeffentliche Anzeige |
| hobbies | json array oder select multiple | Oeffentliche Anzeige |
| personalityTraits | json array oder select multiple | Oeffentliche Anzeige |
| occupation | text | Oeffentliche Anzeige |
| photoSystemName | text | Oeffentliches Fallback |
| publicProfileImage | file | Oeffentliches Profilbild |
| avatarImage | file oder text | Optionales Oeffentlich-Bild |
| distanceKm | number | Nur Anzeige, nicht vertraulich |
| hasConfirmedNoAIImages | bool | Moderation und Hinweis |
| localPhotoCount | number | Clientinfo |
| accountStatus | text | Optional active oder hidden |

### Sichere Rules fuer Dating2_0

List Rule:

```text
false
```

View Rule:

```text
authUserId = @request.auth.id
```

Create Rule:

```text
authUserId = @request.auth.id
```

Update Rule:

```text
authUserId = @request.auth.id
```

Delete Rule:

```text
authUserId = @request.auth.id
```

Damit gilt:

1. Kein Benutzer kann Dating2_0 allgemein listen.
2. Kein Benutzer kann fremde private Profilfelder lesen.
3. Der eigene Record bleibt voll nutzbar fuer Profil, Token, Freigaben und Verifizierung.

## 4. Collection Dating2_0_public

Dating2_0_public ist die einzige Quelle fuer Discovery, Search, Home-Karten und fremde Profilvorschauen.

### Felder in Dating2_0_public

Diese Collection darf nur wirklich oeffentliche Felder enthalten:

| Feldname | Typ | Zweck |
| --- | --- | --- |
| authUserId | text | Optional fuer serverseitige Zuordnung, nicht im Client anzeigen |
| profileUUID | text | Stabile Profil-ID |
| firstName | text | Oeffentliche Anzeige |
| age | number | Oeffentliche Anzeige |
| city | text | Oeffentliche Anzeige |
| heightCm | number | Oeffentliche Anzeige |
| weightKg | number | Oeffentliche Anzeige |
| hasChildren | bool | Oeffentliche Angabe Kinder ja oder nein |
| gender | text | Oeffentliche Anzeige |
| seekingGender | text | Oeffentliche Anzeige |
| searchingFor | text | Oeffentliche Anzeige |
| bio | text | Oeffentliche Anzeige |
| interests | json array oder select multiple | Oeffentliche Anzeige |
| hobbies | json array oder select multiple | Oeffentliche Anzeige |
| personalityTraits | json array oder select multiple | Oeffentliche Anzeige |
| occupation | text | Oeffentliche Anzeige |
| photoSystemName | text | Fallback-Bild |
| publicProfileImage | file | Oeffentliches Profilbild |
| avatarImage | file oder text | Optional |
| distanceKm | number | Optional |
| hasConfirmedNoAIImages | bool | Optional |
| verificationStatus | text | Optional, wenn im Feed sichtbar |
| accountStatus | text | active oder hidden |

In diese Collection gehoeren ausdruecklich nicht:

1. privateEmail
2. privatePhoneNumber
3. privateBirthDate
4. privateBirthPlace
5. privatePostalCode
6. privateStreetAndHouseNumber
7. privatePreferredContact
8. tokenBalance
9. chatUnlockedProfileUUIDs
10. unlockedContactProfileUUIDs
11. pendingOutgoingContactProfileUUIDs
12. pendingIncomingContactProfileUUIDs
13. verificationFrontImage
14. verificationBackImage
15. verificationHologramImage
16. verificationSelfieImage
17. verificationPrecheckSummary
18. verificationPrecheckDetails
19. lastTokenPurchaseAt
20. lastTokenPurchaseCaptureID
21. lastTokenPurchaseOrderID

### Sichere Rules fuer Dating2_0_public

Wenn Discovery nur fuer eingeloggte Mitglieder sichtbar sein soll:

List Rule:

```text
@request.auth.id != "" && (accountStatus = "active" || accountStatus = "")
```

View Rule:

```text
@request.auth.id != "" && (accountStatus = "active" || accountStatus = "")
```

Create Rule:

```text
authUserId = @request.auth.id
```

Update Rule:

```text
authUserId = @request.auth.id
```

Delete Rule:

```text
authUserId = @request.auth.id
```

Wenn Discovery bewusst auch fuer anonyme Besucher sichtbar sein soll, koennen List und View stattdessen true sein. Sicherheitsrelevant ist das nur dann unkritisch, wenn diese Collection ausschliesslich oeffentliche Felder enthaelt.

## 4a. Zusatzfeld Kinder ja oder nein

Wenn die Registrierung Kinder ja oder nein erfassen soll, braucht die Live-Struktur in beiden Collections ein gleich benanntes Feld:

1. Dating2_0.hasChildren als bool
2. Dating2_0_public.hasChildren als bool

Wichtig:

1. Dieses Feld ist in den aktuellen Live-Schema-Dumps noch nicht vorhanden.
2. Web und iPhone duerfen es erst schreiben, wenn es serverseitig wirklich angelegt ist.
3. Vor dem Live-Rollout muss danach erneut ein Rule- und Registertest laufen.

## 2a. E-Mail-Bestaetigung

Um Fake- und Wegwerfkonten zu reduzieren, sollte die users-Collection die PocketBase-E-Mail-Bestaetigung aktiv haben.

Erwartetes Verhalten:

1. Nach der Registrierung sendet der Client request-verification fuer die angegebene E-Mail.
2. Der Benutzer kann sich fuer Profil-Setup und App-Einstieg direkt anmelden.
3. Die App erinnert sichtbar an die noch offene E-Mail-Bestaetigung und bietet Neuversand an.
4. Solange users.verified false ist, bleibt die Web-App im Read-only-Modus: anschauen geht, mutierende Aktionen bleiben gesperrt.

### Technische Einordnung

Die Clients senden die Bestaetigungs-Mail bereits ueber PocketBase an:

1. Web Registrierung und Neuversand ueber request-verification
2. iPhone Registrierung ueber request-verification

Das bedeutet:

1. Kein eigener Mailversand in Next.js noetig
2. Kein eigener Mailversand in iOS noetig
3. PocketBase bleibt die zentrale Stelle fuer Verify-Link, Token und verified-Status
4. Das SMTP-Backend kann zentral in PocketBase ausgetauscht werden

### Produktiver Stand Mail Settings

In PocketBase Admin unter Settings > Mail settings:

1. SMTP enabled: aktiv
2. SMTP host: mail.tobede.com
3. SMTP port: 587
4. SMTP username: pocketbase@tobede.com
5. SMTP password: aktuelles SMTP-Passwort vom VPS-Mailserver
6. SMTP auth method: PLAIN
7. SMTP TLS: STARTTLS-kompatible Option auf Port 587
8. From address: noreply@tobede.com
9. From name: ToBeDe
10. EHLO/HELO domain: mail.tobede.com

Wichtig:

1. Port 587 erwartet STARTTLS und nicht implizites SSL/TLS wie bei Port 465
2. Die produktive DNS- und VPS-Doku steht in VPS_MAILSERVER_DOKUMENTATION.md
3. Brevo-Hinweise in aelteren Abschnitten sind nur noch historisch zu verstehen

### Empfohlene Verify-Mail in PocketBase

Subject:

```text
Bitte bestaetige Deine E-Mail-Adresse fuer ToBeDe
```

HTML:

```html
<div style="font-family:Arial,sans-serif;line-height:1.6;color:#1f2937;max-width:640px;margin:0 auto;padding:24px;">
	<h1 style="margin:0 0 16px;font-size:28px;color:#111827;">Willkommen bei ToBeDe</h1>
	<p style="margin:0 0 16px;">danke fuer Deine Registrierung.</p>
	<p style="margin:0 0 16px;">Bitte bestaetige jetzt Deine E-Mail-Adresse. Erst danach werden alle aktiven Funktionen in ToBeDe freigeschaltet.</p>
	<p style="margin:24px 0;">
		<a href="{ACTION_URL}" style="display:inline-block;background:#e85d75;color:#ffffff;text-decoration:none;padding:14px 22px;border-radius:10px;font-weight:700;">E-Mail-Adresse bestaetigen</a>
	</p>
	<p style="margin:0 0 16px;">Falls der Button nicht funktioniert, kopiere bitte diesen Link in Deinen Browser:</p>
	<p style="margin:0 0 16px;word-break:break-all;"><a href="{ACTION_URL}" style="color:#2563eb;">{ACTION_URL}</a></p>
	<p style="margin:24px 0 8px;">Wichtig:</p>
	<p style="margin:0 0 16px;">Solange Deine E-Mail-Adresse noch nicht bestaetigt ist, kannst Du Profile ansehen, aber keine aktiven Funktionen wie Schreiben, Freigaben, Verifizierung oder Token-Kauf nutzen.</p>
	<p style="margin:24px 0 0;color:#6b7280;font-size:14px;">Wenn Du Dich nicht bei ToBeDe registriert hast, kannst Du diese E-Mail ignorieren.</p>
</div>
```

Text:

```text
Willkommen bei ToBeDe,

danke fuer Deine Registrierung.

Bitte bestaetige jetzt Deine E-Mail-Adresse ueber diesen Link:

{ACTION_URL}

Solange Deine E-Mail-Adresse noch nicht bestaetigt ist, kannst Du ToBeDe nur im Read-only-Modus nutzen.

Wenn Du Dich nicht bei ToBeDe registriert hast, kannst Du diese E-Mail ignorieren.
```

### Platzhalter

Fuer PocketBase gilt:

1. Den Verify-Link immer ueber {ACTION_URL} einsetzen
2. Keine eigene statische URL in die Vorlage eintragen
3. Der verified-Status in users wird erst nach erfolgreichem Klick auf diesen Link auf true gesetzt

### Aktueller App-Stand

Der aktuelle Web-Stand ist bereits auf Read-only fuer unbestaetigte Konten umgestellt:

1. Profil speichern gesperrt
2. Chat schreiben gesperrt
3. Chat freischalten gesperrt
4. Kontaktfreigaben gesperrt
5. Verifizierungs-Upload gesperrt
6. Token-Kauf gesperrt

Ansicht und Navigation bleiben bewusst offen, damit neue Benutzer die App sehen koennen.

### Testablauf

1. Neuen Testnutzer registrieren
2. Pruefen, dass direkt danach eine Verify-Mail ueber den produktiven SMTP-Pfad ankommt
3. Ohne Klick auf den Link pruefen, dass das Web nur Read-only ist
4. Link aus der Mail anklicken
5. Erneut anmelden oder Seite neu laden
6. Pruefen, dass users.verified jetzt true ist und die Aktionen freigeschaltet werden

## 5. Collection chat_messages

Fuer echten Chat erwartet der Client diese Felder:

| Feldname | Typ | Zweck |
| --- | --- | --- |
| conversationKey | text | Deterministischer Schluessel aus zwei Profil-UUIDs |
| senderProfileUUID | text | UUID des sendenden Profils |
| senderAuthUserId | text | users.id des Absenders |
| receiverProfileUUID | text | UUID des empfangenden Profils |
| receiverAuthUserId | text | users.id des Empfaengers |
| text | text | Nachrichteninhalt |

PocketBase liefert created automatisch. Der Client sortiert danach.

Sichere Rules fuer chat_messages:

List Rule:

```text
senderAuthUserId = @request.auth.id || receiverAuthUserId = @request.auth.id
```

View Rule:

```text
senderAuthUserId = @request.auth.id || receiverAuthUserId = @request.auth.id
```

Create Rule:

```text
senderAuthUserId = @request.auth.id
```

Update Rule:

```text
false
```

Delete Rule:

```text
false
```

Hinweis:

Chat ist damit gegen Fremdzugriff ueber PocketBase-Rules abgesichert, aber weiterhin nicht Ende-zu-Ende-verschluesselt. Der Server kann Nachrichteninhalt lesen.

## 6. Wichtige Client-Annahmen fuer Web und iPhone

Diese Punkte muessen beim Umbau eingehalten werden:

1. Pro authUserId existiert genau ein privater Dating2_0-Record.
2. Das eigene Profil wird weiterhin ueber Dating2_0 und filter authUserId="<users.id>" geladen.
3. Discovery, Search, Home-Spotlight und fremde Profilkarten muessen auf Dating2_0_public umgestellt werden.
4. Token, Chat-Unlocks, Kontaktfreigaben und Verifizierungsbilder duerfen nur noch aus Dating2_0 gelesen werden.
5. Beim Speichern des eigenen Profils muessen oeffentliche Felder in Dating2_0_public gespiegelt werden.

## 7. Sichere Migrationsreihenfolge ohne Web- oder iPhone-Ausfall

Die Reihenfolge ist wichtig.

1. Backup der PocketBase-Datenbank erstellen.
2. Neue Collection Dating2_0_public anlegen.
3. Nur die oeffentlichen Felder in Dating2_0_public anlegen.
4. Fuer jeden bestehenden Benutzer einen passenden Public-Record aus Dating2_0 erzeugen.
5. Web und iPhone so umstellen, dass Discovery nur noch aus Dating2_0_public kommt.
6. Erst nach dem Deploy beider Clients die Dating2_0-List-Rule auf false setzen.
7. Rulecheck erneut ausfuehren und bestaetigen, dass Dating2_0 nicht mehr gelistet werden kann.

Wichtig:

Wenn Du Dating2_0 sofort auf false stellst, bevor Web und iPhone auf Dating2_0_public umgestellt sind, brechen Search, Home und Discovery.

Wenn Du Dating2_0 weiter listen laesst, bis die Clients umgestellt sind, bleibt das Datenschutzleck offen.

Deshalb sollten Collection-Anlage, Client-Umstellung und Rule-Verschluss in einem gemeinsamen Wartungsfenster passieren.

## 8. Empfohlene Initialwerte fuer neue private Records

```json
{
	"tokenBalance": 0,
	"chatUnlockedProfileUUIDs": [],
	"unlockedContactProfileUUIDs": [],
	"pendingOutgoingContactProfileUUIDs": [],
	"pendingIncomingContactProfileUUIDs": [],
	"verificationStatus": "pending"
}
```

## 9. Schnellcheck nach der Umstellung

Nach der Migration sollte Folgendes funktionieren:

1. Registrierung und Login
2. Eigenes Profil anlegen und erneut laden
3. Search und Home lesen aus Dating2_0_public
4. Eigene private Kontaktdaten bleiben fuer andere Nutzer unsichtbar
5. Tokenstand bleibt ueber Sessionwechsel erhalten
6. Chat zwischen zwei berechtigten Nutzern bleibt lesbar, Fremdzugriff bleibt blockiert
7. Verifizierungsupload bleibt nur im eigenen privaten Record sichtbar

## 10. Naechste sinnvolle Server-Ausbaustufe

Die sichere Trennung in private und public Profiles ist der sofort noetige Schritt. Danach ist der naechste saubere Ausbau:

1. wallet oder token_ledger fuer belastbare Tokenbuchungen
2. chat_unlocks fuer freigeschaltete Chats
3. contact_requests fuer ausgehende und eingehende Kontaktfreigaben
4. optional contact_unlocks fuer beidseitig bestaetigte Freigaben

Damit verschwindet die heutige Spiegelung ueber Arrays im Profilrecord schrittweise aus der Sicherheitskritik und die Serverlogik wird belastbarer.