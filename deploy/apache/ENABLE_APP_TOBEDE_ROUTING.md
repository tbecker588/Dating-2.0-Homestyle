# app.tobede.com Routing aktivieren

Ziel:

- PayPal Checkout und PHP-Endpunkte laufen unter app.tobede.com
- die Web-App bleibt unter app.tobede.com erreichbar
- Apache liefert nur diese lokalen Pfade selbst aus:
  - /paypal-checkout.html
  - /api/paypal/create-order.php
  - /api/paypal/capture-order.php
  - /api/paypal-sandbox/create-order.php
  - /api/paypal-sandbox/capture-order.php
- alle anderen Requests werden an Next.js auf http://127.0.0.1:3000 durchgereicht

## 1. Dateien auf den Server kopieren

Diese lokalen Dateien muessen auf dem Server unter /var/www/html liegen:

- paypal-checkout.html
- api/paypal/config.php
- api/paypal/create-order.php
- api/paypal/capture-order.php
- api/paypal/runtime-config.php
- api/paypal-sandbox/create-order.php
- api/paypal-sandbox/capture-order.php

## 2. Apache-Module sicherstellen

Auf Debian oder Raspberry Pi OS typischerweise:

```bash
sudo a2enmod proxy proxy_http rewrite headers
```

Wenn PHP ueber Apache-Modul laeuft, reicht das meist schon.
Wenn PHP ueber php-fpm laeuft, muss die PHP-Anbindung wie auf Deinem Server ueblich bereits aktiv sein.

## 3. VirtualHost aktivieren

Die Datei aus dem Repo:

- deploy/apache/app.tobede.com.conf

auf dem Server nach zum Beispiel:

- /etc/apache2/sites-available/app.tobede.com.conf

kopieren und aktivieren:

```bash
sudo a2ensite app.tobede.com.conf
sudo apache2ctl configtest
sudo systemctl reload apache2
```

## 4. Cloudflare Tunnel oder Proxy-Ziel anpassen

Wichtig:

Falls app.tobede.com bisher direkt auf Next.js zeigt, muss app.tobede.com jetzt auf Apache zeigen, nicht direkt auf Port 3000.

Beispiel fuer den Tunnel-Zielwert:

```text
http://127.0.0.1
```

oder, wenn Apache lokal auf einem anderen Port lauscht:

```text
http://127.0.0.1:8080
```

Apache reicht dann automatisch alles ausser den PayPal-Pfaden an Next.js auf Port 3000 weiter.

## 5. Danach pruefen

```bash
curl -I http://127.0.0.1/paypal-checkout.html
curl -I http://127.0.0.1/api/paypal/create-order.php
curl -I http://127.0.0.1/api/paypal-sandbox/create-order.php
curl -I https://app.tobede.com/paypal-checkout.html
curl -I https://app.tobede.com/
```

Erwartung:

- /paypal-checkout.html liefert von Apache die Checkout-Datei
- /api/paypal/create-order.php ist lokal vorhanden und antwortet nicht mit Next.js
- /api/paypal-sandbox/create-order.php ist lokal vorhanden und antwortet nicht mit Next.js
- / unter app.tobede.com zeigt weiter die Web-App

## 6. Web-App-Variable

In der echten Web-App-Umgebung setzen:

```text
NEXT_PUBLIC_PAYPAL_CHECKOUT_URL=/paypal-checkout
NEXT_PUBLIC_PAYPAL_SANDBOX_CHECKOUT_URL=/paypal-checkout/sandbox
```