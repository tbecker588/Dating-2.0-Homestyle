<?php
declare(strict_types=1);

require __DIR__ . '/config.php';

paypalRequirePost();

$input = paypalReadJsonInput();
$authUserId = isset($input['authUserId']) ? trim((string) $input['authUserId']) : '';

if ($authUserId === '') {
    paypalJsonResponse(400, [
        'success' => false,
        'error' => 'authUserId fehlt.'
    ]);
}

$accessToken = paypalGetAccessToken();

/*
 * Betrag und Währung kommen absichtlich NICHT blind aus dem Browser,
 * sondern werden serverseitig aus config.php festgelegt.
 */
$requestBody = [
    'intent' => 'CAPTURE',
    'purchase_units' => [
        [
            'description' => ORDER_DESCRIPTION,
            'custom_id' => 'token-pack-10',
            'amount' => [
                'currency_code' => ORDER_CURRENCY,
                'value' => ORDER_AMOUNT,
            ],
        ],
    ],
    'application_context' => [
        'shipping_preference' => 'NO_SHIPPING',
        'user_action' => 'PAY_NOW',
    ],
];

$paypalResponse = paypalCurlJsonRequest(
    'POST',
    PAYPAL_BASE_URL . '/v2/checkout/orders',
    [
        'Authorization: Bearer ' . $accessToken,
        'Accept: application/json',
    ],
    $requestBody
);

$paypalJson = $paypalResponse['json'];

if (
    $paypalResponse['statusCode'] < 200 ||
    $paypalResponse['statusCode'] >= 300 ||
    !is_array($paypalJson) ||
    empty($paypalJson['id'])
) {
    paypalJsonResponse(502, [
        'success' => false,
        'error' => 'PayPal Order konnte nicht erstellt werden.',
        'paypalStatus' => $paypalResponse['statusCode'],
        'paypalResponse' => $paypalJson ?? $paypalResponse['rawBody'],
    ]);
}

$orderId = (string) $paypalJson['id'];

paypalPersistOrderState($orderId, [
    'orderID' => $orderId,
    'authUserId' => $authUserId,
    'status' => 'created',
    'paid' => false,
    'tokensGranted' => false,
    'grantedTokens' => 0,
    'amount' => ORDER_AMOUNT,
    'currency' => ORDER_CURRENCY,
    'description' => ORDER_DESCRIPTION,
    'createdAt' => gmdate('c'),
    'paypalCreateResponse' => $paypalJson,
]);

paypalJsonResponse(200, [
    'success' => true,
    'orderID' => $orderId,
]);