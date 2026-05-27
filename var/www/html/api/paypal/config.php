<?php
declare(strict_types=1);

$paypalRuntimeConfigPath = __DIR__ . '/runtime-config.php';

if (is_file($paypalRuntimeConfigPath)) {
    require_once $paypalRuntimeConfigPath;
}

function paypalEnv(string $name, string $default = ''): string
{
    $value = getenv($name);
    return $value === false ? $default : trim((string) $value);
}

$payPalMode = strtolower(paypalEnv('PAYPAL_MODE', 'live'));

if ($payPalMode !== 'sandbox' && $payPalMode !== 'live') {
    $payPalMode = 'live';
}

define('PAYPAL_MODE', $payPalMode);
define(
    'PAYPAL_CLIENT_ID',
    PAYPAL_MODE === 'sandbox'
        ? paypalEnv('PAYPAL_SANDBOX_CLIENT_ID', paypalEnv('PAYPAL_CLIENT_ID', 'DEINE_PAYPAL_SANDBOX_CLIENT_ID_HIER'))
        : paypalEnv('PAYPAL_LIVE_CLIENT_ID', paypalEnv('PAYPAL_CLIENT_ID', 'DEINE_PAYPAL_LIVE_CLIENT_ID_HIER'))
);
define(
    'PAYPAL_SECRET',
    PAYPAL_MODE === 'sandbox'
        ? paypalEnv('PAYPAL_SANDBOX_SECRET', paypalEnv('PAYPAL_SECRET', 'DEIN_PAYPAL_SANDBOX_SECRET_HIER'))
        : paypalEnv('PAYPAL_LIVE_SECRET', paypalEnv('PAYPAL_SECRET', 'DEIN_PAYPAL_LIVE_SECRET_HIER'))
);
define(
    'PAYPAL_BASE_URL',
    paypalEnv(
        'PAYPAL_BASE_URL',
        PAYPAL_MODE === 'sandbox' ? 'https://api-m.sandbox.paypal.com' : 'https://api-m.paypal.com'
    )
);

/*
 * Serverseitig fest definierter Betrag.
 * Der Browser darf diesen Betrag nicht frei vorgeben.
 */
const ORDER_CURRENCY = 'EUR';
const ORDER_AMOUNT = '5.00';
const ORDER_DESCRIPTION = 'ToBeDe - 10 Token';
const TOKEN_PACK_SIZE = 10;

define('POCKETBASE_URL', paypalEnv('POCKETBASE_URL', 'https://dating-api.tobede.com'));
define('POCKETBASE_PROFILE_COLLECTION', paypalEnv('POCKETBASE_PROFILE_COLLECTION', 'Dating2_0'));
define('POCKETBASE_SUPERUSER_EMAIL', paypalEnv('POCKETBASE_SUPERUSER_EMAIL', 'admin@tobede.com'));
define('POCKETBASE_SUPERUSER_PASSWORD', paypalEnv('POCKETBASE_SUPERUSER_PASSWORD', '@Marc-Leon050808'));

function paypalJsonResponse(int $statusCode, array $payload): void
{
    http_response_code($statusCode);
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode($payload, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function paypalReadJsonInput(): array
{
    $rawInput = file_get_contents('php://input');

    if ($rawInput === false || $rawInput === '') {
        return [];
    }

    $decoded = json_decode($rawInput, true);

    if (!is_array($decoded)) {
        paypalJsonResponse(400, [
            'success' => false,
            'error' => 'Ungültiger JSON-Body.'
        ]);
    }

    return $decoded;
}

function paypalRequirePost(): void
{
    if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'POST') {
        paypalJsonResponse(405, [
            'success' => false,
            'error' => 'Nur POST ist erlaubt.'
        ]);
    }
}

function paypalEnsureConfigPresent(): void
{
    if (
        PAYPAL_CLIENT_ID === 'DEINE_PAYPAL_SANDBOX_CLIENT_ID_HIER' ||
        PAYPAL_CLIENT_ID === 'DEINE_PAYPAL_LIVE_CLIENT_ID_HIER' ||
        PAYPAL_SECRET === 'DEIN_PAYPAL_SANDBOX_SECRET_HIER' ||
        PAYPAL_SECRET === 'DEIN_PAYPAL_LIVE_SECRET_HIER'
    ) {
        paypalJsonResponse(500, [
            'success' => false,
            'error' => 'PayPal Client-ID oder Secret ist noch nicht konfiguriert.'
        ]);
    }
}

function pocketbaseEnsureConfigPresent(): void
{
    if (
        POCKETBASE_SUPERUSER_EMAIL === 'DEIN_POCKETBASE_SUPERUSER_EMAIL_HIER' ||
        POCKETBASE_SUPERUSER_PASSWORD === 'DEIN_POCKETBASE_SUPERUSER_PASSWORT_HIER'
    ) {
        paypalJsonResponse(500, [
            'success' => false,
            'error' => 'PocketBase Superuser-Zugangsdaten sind noch nicht konfiguriert.'
        ]);
    }
}

function paypalStorageDirectory(): string
{
    $directory = __DIR__ . '/../../data/paypal-orders/' . PAYPAL_MODE;

    if (!is_dir($directory) && !mkdir($directory, 0775, true) && !is_dir($directory)) {
        paypalJsonResponse(500, [
            'success' => false,
            'error' => 'Speicherverzeichnis für Bestellungen konnte nicht erstellt werden.'
        ]);
    }

    return $directory;
}

function paypalOrderFilePath(string $orderId): string
{
    return paypalStorageDirectory() . '/' . preg_replace('/[^A-Za-z0-9_-]/', '_', $orderId) . '.json';
}

function paypalPersistOrderState(string $orderId, array $data): void
{
    $json = json_encode($data, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);

    if ($json === false) {
        paypalJsonResponse(500, [
            'success' => false,
            'error' => 'Bestellstatus konnte nicht serialisiert werden.'
        ]);
    }

    if (file_put_contents(paypalOrderFilePath($orderId), $json) === false) {
        paypalJsonResponse(500, [
            'success' => false,
            'error' => 'Bestellstatus konnte nicht gespeichert werden.'
        ]);
    }
}

function paypalLoadOrderState(string $orderId): ?array
{
    $path = paypalOrderFilePath($orderId);

    if (!is_file($path)) {
        return null;
    }

    $content = file_get_contents($path);

    if ($content === false) {
        return null;
    }

    $decoded = json_decode($content, true);
    return is_array($decoded) ? $decoded : null;
}

function paypalCurlJsonRequest(string $method, string $url, array $headers = [], mixed $body = null): array
{
    $curlHandle = curl_init($url);

    if ($curlHandle === false) {
        paypalJsonResponse(500, [
            'success' => false,
            'error' => 'cURL konnte nicht initialisiert werden.'
        ]);
    }

    $finalHeaders = $headers;

    if ($body !== null) {
        $jsonBody = json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);

        if ($jsonBody === false) {
            paypalJsonResponse(500, [
                'success' => false,
                'error' => 'Request-Body konnte nicht serialisiert werden.'
            ]);
        }

        $finalHeaders[] = 'Content-Type: application/json';
        curl_setopt($curlHandle, CURLOPT_POSTFIELDS, $jsonBody);
    }

    curl_setopt_array($curlHandle, [
        CURLOPT_CUSTOMREQUEST => $method,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_HTTPHEADER => $finalHeaders,
        CURLOPT_TIMEOUT => 30,
        CURLOPT_CONNECTTIMEOUT => 15,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
        CURLOPT_HEADER => true,
    ]);

    $response = curl_exec($curlHandle);

    if ($response === false) {
        $errorMessage = curl_error($curlHandle);
        curl_close($curlHandle);
        paypalJsonResponse(502, [
            'success' => false,
            'error' => 'cURL-Fehler bei der Anfrage an PayPal: ' . $errorMessage
        ]);
    }

    $statusCode = curl_getinfo($curlHandle, CURLINFO_HTTP_CODE);
    $headerSize = curl_getinfo($curlHandle, CURLINFO_HEADER_SIZE);
    curl_close($curlHandle);

    $bodyText = substr((string) $response, (int) $headerSize);
    $decoded = json_decode($bodyText, true);

    return [
        'statusCode' => $statusCode,
        'rawBody' => $bodyText,
        'json' => is_array($decoded) ? $decoded : null,
    ];
}

function paypalGetAccessToken(): string
{
    paypalEnsureConfigPresent();

    $curlHandle = curl_init(PAYPAL_BASE_URL . '/v1/oauth2/token');

    if ($curlHandle === false) {
        paypalJsonResponse(500, [
            'success' => false,
            'error' => 'cURL konnte für OAuth nicht initialisiert werden.'
        ]);
    }

    curl_setopt_array($curlHandle, [
        CURLOPT_POST => true,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_USERPWD => PAYPAL_CLIENT_ID . ':' . PAYPAL_SECRET,
        CURLOPT_HTTPHEADER => [
            'Accept: application/json',
            'Accept-Language: de_DE'
        ],
        CURLOPT_POSTFIELDS => 'grant_type=client_credentials',
        CURLOPT_TIMEOUT => 30,
        CURLOPT_CONNECTTIMEOUT => 15,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
    ]);

    $response = curl_exec($curlHandle);

    if ($response === false) {
        $errorMessage = curl_error($curlHandle);
        curl_close($curlHandle);
        paypalJsonResponse(502, [
            'success' => false,
            'error' => 'OAuth-Anfrage an PayPal fehlgeschlagen: ' . $errorMessage
        ]);
    }

    $statusCode = curl_getinfo($curlHandle, CURLINFO_HTTP_CODE);
    curl_close($curlHandle);

    $decoded = json_decode((string) $response, true);

    if ($statusCode < 200 || $statusCode >= 300 || !is_array($decoded) || empty($decoded['access_token'])) {
        paypalJsonResponse(502, [
            'success' => false,
            'error' => 'PayPal OAuth-Token konnte nicht erzeugt werden.',
            'paypalStatus' => $statusCode,
            'paypalResponse' => $decoded,
        ]);
    }

    return (string) $decoded['access_token'];
}

function pocketbaseGetSuperuserToken(): string
{
    pocketbaseEnsureConfigPresent();

    $response = paypalCurlJsonRequest(
        'POST',
        rtrim(POCKETBASE_URL, '/') . '/api/collections/_superusers/auth-with-password',
        [
            'Accept: application/json',
        ],
        [
            'identity' => POCKETBASE_SUPERUSER_EMAIL,
            'password' => POCKETBASE_SUPERUSER_PASSWORD,
        ]
    );

    $json = $response['json'];

    if ($response['statusCode'] < 200 || $response['statusCode'] >= 300 || !is_array($json) || empty($json['token'])) {
        paypalJsonResponse(502, [
            'success' => false,
            'error' => 'PocketBase Superuser-Authentifizierung ist fehlgeschlagen.',
            'pocketbaseStatus' => $response['statusCode'],
            'pocketbaseResponse' => $json ?? $response['rawBody'],
        ]);
    }

    return (string) $json['token'];
}

function paypalUuidV4(): string
{
    $bytes = random_bytes(16);
    $bytes[6] = chr((ord($bytes[6]) & 0x0f) | 0x40);
    $bytes[8] = chr((ord($bytes[8]) & 0x3f) | 0x80);

    return vsprintf('%s%s-%s-%s-%s-%s%s%s', str_split(bin2hex($bytes), 4));
}

function pocketbaseFetchAuthUserById(string $authUserId, string $superuserToken): array
{
    $url = rtrim(POCKETBASE_URL, '/') . '/api/collections/_pb_users_auth_/records/' . rawurlencode($authUserId);

    $response = paypalCurlJsonRequest(
        'GET',
        $url,
        [
            'Authorization: Bearer ' . $superuserToken,
            'Accept: application/json',
        ]
    );

    $json = $response['json'];

    if ($response['statusCode'] < 200 || $response['statusCode'] >= 300 || !is_array($json) || empty($json['id'])) {
        paypalJsonResponse(404, [
            'success' => false,
            'error' => 'Der users-Account fuer die Token-Buchung wurde nicht gefunden.',
            'authUserId' => $authUserId,
            'pocketbaseStatus' => $response['statusCode'],
            'pocketbaseResponse' => $json ?? $response['rawBody'],
        ]);
    }

    return $json;
}

function pocketbaseCreateMinimalDatingProfile(string $authUserId, string $superuserToken): array
{
    $authUser = pocketbaseFetchAuthUserById($authUserId, $superuserToken);
    $authEmail = trim((string) ($authUser['email'] ?? ''));
    $displayName = trim((string) ($authUser['name'] ?? ''));

    if ($displayName === '') {
        $displayName = $authEmail !== '' ? preg_replace('/@.*$/', '', $authEmail) : 'ToBeDe Mitglied';
    }

    $payload = [
        'authUserId' => $authUserId,
        'profileUUID' => paypalUuidV4(),
        'name' => $displayName,
        'firstName' => $displayName,
        'lastName' => '',
        'privateEmail' => $authEmail,
        'privatePhoneNumber' => '',
        'privateBirthDate' => gmdate('Y-m-d'),
        'privateBirthPlace' => '',
        'privatePostalCode' => '',
        'privateStreetAndHouseNumber' => '',
        'privatePreferredContact' => 'none',
        'tokenBalance' => 0,
        'chatUnlockedProfileUUIDs' => [],
        'unlockedContactProfileUUIDs' => [],
        'pendingOutgoingContactProfileUUIDs' => [],
        'pendingIncomingContactProfileUUIDs' => [],
        'verificationStatus' => 'pending',
        'verificationSubmittedAt' => '',
        'verificationPrecheckSummary' => '',
        'verificationPrecheckDetails' => '',
        'lastTokenPurchaseAt' => '',
        'lastTokenPurchaseCaptureID' => '',
        'lastTokenPurchaseOrderID' => '',
        'age' => 30,
        'city' => '',
        'heightCm' => 170,
        'weightKg' => 70,
        'gender' => 'female',
        'seekingGender' => 'male',
        'searchingFor' => 'Beziehung',
        'bio' => '',
        'interests' => [],
        'hobbies' => [],
        'personalityTraits' => [],
        'occupation' => '',
        'photoSystemName' => 'person.crop.square.fill',
        'localPhotoCount' => 0,
        'hasConfirmedNoAIImages' => false,
        'distanceKm' => 0,
        'accountStatus' => 'active',
    ];

    $response = paypalCurlJsonRequest(
        'POST',
        rtrim(POCKETBASE_URL, '/') . '/api/collections/' . rawurlencode(POCKETBASE_PROFILE_COLLECTION) . '/records',
        [
            'Authorization: Bearer ' . $superuserToken,
            'Accept: application/json',
        ],
        $payload
    );

    $json = $response['json'];

    if ($response['statusCode'] < 200 || $response['statusCode'] >= 300 || !is_array($json) || empty($json['id'])) {
        paypalJsonResponse(502, [
            'success' => false,
            'error' => 'Ein minimales Dating2_0-Profil fuer die Token-Buchung konnte nicht angelegt werden.',
            'authUserId' => $authUserId,
            'pocketbaseStatus' => $response['statusCode'],
            'pocketbaseResponse' => $json ?? $response['rawBody'],
        ]);
    }

    return $json;
}

function pocketbaseFindDatingProfileByAuthUserId(string $authUserId, string $superuserToken): array
{
    $filter = rawurlencode('authUserId="' . $authUserId . '"');
    $url = rtrim(POCKETBASE_URL, '/') . '/api/collections/' . rawurlencode(POCKETBASE_PROFILE_COLLECTION) . '/records?filter=' . $filter . '&perPage=20&sort=-updated';

    $response = paypalCurlJsonRequest(
        'GET',
        $url,
        [
            'Authorization: Bearer ' . $superuserToken,
            'Accept: application/json',
        ]
    );

    $json = $response['json'];
    $profile = null;

    if (is_array($json) && isset($json['items']) && is_array($json['items'])) {
        $items = array_values(array_filter($json['items'], static fn ($item): bool => is_array($item) && !empty($item['id'])));

        if (!empty($items)) {
            usort($items, static function (array $left, array $right): int {
                $score = static function (array $record): int {
                    $value = 0;
                    $value += !empty($record['name']) ? 20 : 0;
                    $value += !empty($record['firstName']) ? 12 : 0;
                    $value += !empty($record['lastName']) ? 6 : 0;
                    $value += !empty($record['city']) ? 6 : 0;
                    $value += !empty($record['privatePhoneNumber']) ? 10 : 0;
                    $value += !empty($record['privatePostalCode']) ? 6 : 0;
                    $value += !empty($record['privateStreetAndHouseNumber']) ? 6 : 0;
                    $value += !empty($record['occupation']) ? 4 : 0;
                    $value += !empty($record['profileImage']) ? 18 : 0;
                    $value += !empty($record['publicProfileImage']) ? 18 : 0;
                    $value += !empty($record['avatarImage']) ? 8 : 0;
                    $value += max(0, (int) ($record['localPhotoCount'] ?? 0)) * 5;
                    $value += max(0, (int) ($record['tokenBalance'] ?? 0)) * 25;
                    $value += !empty($record['lastTokenPurchaseAt']) ? 60 : 0;
                    $value += !empty($record['lastTokenPurchaseOrderID']) ? 40 : 0;
                    $value += !empty($record['lastTokenPurchaseCaptureID']) ? 40 : 0;
                    $updatedAt = strtotime((string) ($record['updated'] ?? ''));
                    if ($updatedAt !== false) {
                        $value += $updatedAt;
                    }

                    return $value;
                };

                return $score($right) <=> $score($left);
            });

            $profile = $items[0];
        }
    }

    if ($response['statusCode'] < 200 || $response['statusCode'] >= 300) {
        paypalJsonResponse(502, [
            'success' => false,
            'error' => 'Dating2_0 konnte fuer diese authUserId nicht gelesen werden.',
            'authUserId' => $authUserId,
            'pocketbaseStatus' => $response['statusCode'],
            'pocketbaseResponse' => $json ?? $response['rawBody'],
        ]);
    }

    if (!is_array($profile) || empty($profile['id'])) {
        return pocketbaseCreateMinimalDatingProfile($authUserId, $superuserToken);
    }

    return $profile;
}

function pocketbaseGrantTokensForOrder(string $authUserId, ?string $orderId = null, ?string $captureId = null): array
{
    $superuserToken = pocketbaseGetSuperuserToken();
    $profile = pocketbaseFindDatingProfileByAuthUserId($authUserId, $superuserToken);
    $recordId = (string) $profile['id'];
    $currentBalance = (int) ($profile['tokenBalance'] ?? 0);
    $newBalance = $currentBalance + TOKEN_PACK_SIZE;

    $updateResponse = paypalCurlJsonRequest(
        'PATCH',
        rtrim(POCKETBASE_URL, '/') . '/api/collections/' . rawurlencode(POCKETBASE_PROFILE_COLLECTION) . '/records/' . rawurlencode($recordId),
        [
            'Authorization: Bearer ' . $superuserToken,
            'Accept: application/json',
        ],
        [
            'tokenBalance' => $newBalance,
            'lastTokenPurchaseAt' => gmdate('c'),
            'lastTokenPurchaseOrderID' => $orderId ?? '',
            'lastTokenPurchaseCaptureID' => $captureId ?? '',
        ]
    );

    $updateJson = $updateResponse['json'];

    if ($updateResponse['statusCode'] < 200 || $updateResponse['statusCode'] >= 300 || !is_array($updateJson) || empty($updateJson['id'])) {
        paypalJsonResponse(502, [
            'success' => false,
            'error' => 'Token konnten nach dem Capture nicht in PocketBase verbucht werden.',
            'pocketbaseStatus' => $updateResponse['statusCode'],
            'pocketbaseResponse' => $updateJson ?? $updateResponse['rawBody'],
        ]);
    }

    return [
        'recordId' => $recordId,
        'tokenBalance' => (int) ($updateJson['tokenBalance'] ?? $newBalance),
        'grantedTokens' => TOKEN_PACK_SIZE,
    ];
}