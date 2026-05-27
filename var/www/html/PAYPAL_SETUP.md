# PayPal Checkout Setup

Diese Dateien sind als Spiegel fuer einen Apache/PHP-Host gedacht.

## Zielstruktur auf dem Server

- paypal-checkout.html
- api/paypal/config.php
- api/paypal/runtime-config.php
- api/paypal/create-order.php
- api/paypal/capture-order.php
- api/paypal-sandbox/create-order.php
- api/paypal-sandbox/capture-order.php

## Konfiguration

Die PHP-Seite liest PayPal bevorzugt aus einer lokalen Laufzeitdatei unter api/paypal/runtime-config.php, die per putenv diese Werte setzt:

- PAYPAL_LIVE_CLIENT_ID
- PAYPAL_LIVE_SECRET
- PAYPAL_SANDBOX_CLIENT_ID
- PAYPAL_SANDBOX_SECRET

Eine Vorlage liegt hier:

- api/paypal/runtime-config.example.php

Weiterhin erforderlich:

- POCKETBASE_SUPERUSER_EMAIL
- POCKETBASE_SUPERUSER_PASSWORD

Optional anpassen:

- PAYPAL_BASE_URL falls ein Sonderfall erzwungen werden soll
- POCKETBASE_URL falls PocketBase nicht unter https://dating-api.tobede.com laeuft

## Web-App Konfiguration

In der Next.js-Webapp reicht in der Regel diese Konfiguration:

- NEXT_PUBLIC_PAYPAL_CHECKOUT_URL=/paypal-checkout
- NEXT_PUBLIC_PAYPAL_LIVE_CLIENT_ID=<deine_live_client_id>
- NEXT_PUBLIC_PAYPAL_SANDBOX_CLIENT_ID=<deine_sandbox_client_id>
- NEXT_PUBLIC_PAYPAL_SANDBOX_CHECKOUT_URL=/paypal-checkout/sandbox

Die Live-Checkout-Seite wird ueber /paypal-checkout ausgeliefert. Die separate Sandbox-Strecke laeuft ueber /paypal-checkout/sandbox. Beide nutzen dieselbe HTML-Vorlage, aber unterschiedliche API-Basen und Client-IDs. Die Datei im public-Ordner ist nur die HTML-Vorlage.

## Apache und PHP Pruefung

Diese Befehle auf dem Zielserver ausfuehren:

```bash
php -l /var/www/html/api/paypal/config.php
php -l /var/www/html/api/paypal/create-order.php
php -l /var/www/html/api/paypal/capture-order.php
php -m | grep curl
curl -I https://app.tobede.com/paypal-checkout.html
```

Wenn die Checkout-Seite in der Web-App im iframe erscheinen soll, darf Apache sie nicht mit einem deny-Header fuer Frames ausliefern.

Pruefen:

```bash
curl -I https://app.tobede.com/paypal-checkout.html | grep -i "x-frame-options\|content-security-policy"
```

Falls noetig, diese Seite fuer Einbettung aus app.tobede.com erlauben. Wenn Checkout und Web-App beide unter app.tobede.com laufen, ist das in der Regel unkomplizierter.

## Routing-Hinweis

Wenn alles unter app.tobede.com laufen soll, muss der Host Requests auf diese Pfade an Apache/PHP ausliefern:

- /paypal-checkout.html
- /api/paypal/create-order.php
- /api/paypal/capture-order.php

Die bestehende Next.js-App darf diese Pfade nicht abfangen. Falls app.tobede.com derzeit nur auf den Node-Prozess zeigt, brauchst Du davor einen Webserver oder Reverse Proxy, der genau diese PHP-Pfade an Apache/PHP und den Rest weiter an Next.js leitet.

Eine konkrete Apache-Vorlage liegt im Repo hier:

- deploy/apache/app.tobede.com.conf
- deploy/apache/ENABLE_APP_TOBEDE_ROUTING.md

## Funktionstest

1. runtime-config.php mit Live- und Sandbox-Zugangsdaten auf dem Server hinterlegen.
2. Web-App mit passender Live- und Sandbox-Client-ID starten.
3. Live ueber /paypal-checkout und Sandbox ueber /paypal-checkout/sandbox aufrufen.
4. Eingebetteten Checkout laden lassen.
5. Live-Zahlung oder Sandbox-Zahlung abschliessen.
6. Pruefen, dass der jeweilige Capture-Endpunkt paid=true speichert und tokenBalance in Dating2_0 um 10 erhoeht.
7. Im Token-Shop den aktualisierten Stand kontrollieren.

## Wichtige Hinweise

- Die Token-Gutschrift passiert serverseitig erst nach erfolgreichem PayPal-Capture.
- Die Zuordnung erfolgt ueber authUserId aus dem eingeloggten Webprofil.
- Die lokale Bestellablage liegt unter data/paypal-orders relativ zum HTML-Verzeichnis des Servers.