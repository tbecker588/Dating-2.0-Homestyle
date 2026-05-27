# Pi Deploy Commands fuer app.tobede.com

Diese Befehle sind fuer Deinen Fall vorbereitet:

- Next.js bleibt auf Port 3000
- PayPal Checkout und PHP laufen unter app.tobede.com
- Apache sitzt davor und leitet nur die PayPal-Pfade lokal aus

## 1. Lokal auf Deinem Mac ausfuehren

Wenn SSH auf den Pi wieder erreichbar ist, diese Befehle vom Projektordner aus starten:

```bash
mkdir -p /tmp/tobede-paypal-deploy
rm -rf /tmp/tobede-paypal-deploy/*
mkdir -p /tmp/tobede-paypal-deploy/html/api/paypal
mkdir -p /tmp/tobede-paypal-deploy/apache

cp var/www/html/paypal-checkout.html /tmp/tobede-paypal-deploy/html/
cp var/www/html/api/paypal/config.php /tmp/tobede-paypal-deploy/html/api/paypal/
cp var/www/html/api/paypal/create-order.php /tmp/tobede-paypal-deploy/html/api/paypal/
cp var/www/html/api/paypal/capture-order.php /tmp/tobede-paypal-deploy/html/api/paypal/
cp deploy/apache/app.tobede.com.conf /tmp/tobede-paypal-deploy/apache/

tar -czf /tmp/tobede-paypal-deploy.tar.gz -C /tmp tobede-paypal-deploy
scp /tmp/tobede-paypal-deploy.tar.gz tom@pi5server.local:/tmp/
```

Wenn pi5server.local bei Dir nicht aufloest, ersetze den Host durch die aktuelle IP oder den funktionierenden SSH-Namen.

## 2. Auf dem Pi ausfuehren

Nach dem Login auf dem Pi diese Kommandos ausfuehren:

```bash
set -e

sudo apt-get update
sudo apt-get install -y apache2 php libapache2-mod-php php-curl

rm -rf /tmp/tobede-paypal-deploy
mkdir -p /tmp/tobede-paypal-deploy
tar -xzf /tmp/tobede-paypal-deploy.tar.gz -C /tmp

sudo mkdir -p /var/www/html/api/paypal
sudo cp /tmp/tobede-paypal-deploy/html/paypal-checkout.html /var/www/html/
sudo cp /tmp/tobede-paypal-deploy/html/api/paypal/config.php /var/www/html/api/paypal/
sudo cp /tmp/tobede-paypal-deploy/html/api/paypal/create-order.php /var/www/html/api/paypal/
sudo cp /tmp/tobede-paypal-deploy/html/api/paypal/capture-order.php /var/www/html/api/paypal/

sudo cp /tmp/tobede-paypal-deploy/apache/app.tobede.com.conf /etc/apache2/sites-available/app.tobede.com.conf

sudo a2enmod proxy proxy_http rewrite headers
sudo a2ensite app.tobede.com.conf
sudo apache2ctl configtest
sudo systemctl enable apache2
sudo systemctl reload apache2
```

## 3. Cloudflare Tunnel fuer app.tobede.com umstellen

Wenn app.tobede.com aktuell direkt auf Next.js Port 3000 zeigt, muss der Tunnel jetzt auf Apache zeigen.

Typischer Zielwert:

```text
http://127.0.0.1
```

Nicht mehr direkt:

```text
http://127.0.0.1:3000
```

Damit nimmt Apache alle Requests an, liefert diese Pfade lokal aus:

- /paypal-checkout.html
- /api/paypal/create-order.php
- /api/paypal/capture-order.php

und leitet alles andere weiter an Next.js auf Port 3000.

## 4. Lokale Checks auf dem Pi

```bash
php -l /var/www/html/api/paypal/config.php
php -l /var/www/html/api/paypal/create-order.php
php -l /var/www/html/api/paypal/capture-order.php
php -m | grep curl

curl -I http://127.0.0.1/paypal-checkout.html
curl -I http://127.0.0.1/api/paypal/create-order.php || true
curl -I http://127.0.0.1:3000
curl -I https://app.tobede.com/paypal-checkout.html
curl -I https://app.tobede.com
```

Erwartung:

- app.tobede.com zeigt weiter die Web-App
- /paypal-checkout.html kommt von Apache
- /api/paypal/create-order.php wird nicht von Next.js abgefangen

## 5. Umgebungsvariable fuer die Web-App

In der echten Next.js-Umgebung fuer app.tobede.com setzen:

```text
NEXT_PUBLIC_PAYPAL_CHECKOUT_URL=https://app.tobede.com/paypal-checkout.html
```

Danach die Web-App neu starten oder neu deployen.

## 6. Wenn SSH weiter nicht geht

Dann bleibt nur einer dieser Wege:

1. SSH auf dem Pi aktivieren oder den richtigen Hostnamen bzw. Port verwenden
2. Die Dateien manuell auf den Pi kopieren
3. Direkt auf dem Pi im Terminal die Inhalte aus dem Repo in die Zielpfade uebernehmen