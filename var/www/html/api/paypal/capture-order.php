<?php
declare(strict_types=1);

require __DIR__ . '/config.php';

paypalRequirePost();

$input = paypalReadJsonInput();
$orderId = isset($input['orderID']) ? trim((string) $input['orderID']) : '';

if ($orderId === '') {
    paypalJsonResponse(400, [
        'success' => false,
        'error' => 'orderID fehlt.'
    ]);
}

$existingOrderState = paypalLoadOrderState($orderId);

if ($existingOrderState === null) {
    paypalJsonResponse(404, [
        'success' => false,
        'error' => 'Bestellung wurde serverseitig nicht gefunden.'
    ]);
}

$authUserId = isset($existingOrderState['authUserId']) ? trim((string) $existingOrderState['authUserId']) : '';

if ($authUserId === '') {
    paypalJsonResponse(400, [
        'success' => false,
        'error' => 'Die Bestellung enthält keine gespeicherte authUserId.'
    ]);
}

if (!empty($existingOrderState['paid']) && !empty($existingOrderState['tokensGranted'])) {
    paypalJsonResponse(200, [
        'success' => true,
        'status' => 'COMPLETED',
        'orderID' => $orderId,
        'captureID' => (string) ($existingOrderState['captureID'] ?? ''),
        'tokenBalance' => isset($existingOrderState['tokenBalance']) ? (int) $existingOrderState['tokenBalance'] : null,
        'grantedTokens' => isset($existingOrderState['grantedTokens']) ? (int) $existingOrderState['grantedTokens'] : TOKEN_PACK_SIZE,
    ]);
}

if (!empty($existingOrderState['paid']) && empty($existingOrderState['tokensGranted'])) {
    $grantResult = pocketbaseGrantTokensForOrder(
        $authUserId,
        $orderId,
        isset($existingOrderState['captureID']) ? (string) $existingOrderState['captureID'] : null,
    );

    paypalPersistOrderState($orderId, array_merge($existingOrderState, [
        'tokensGranted' => true,
        'grantedTokens' => $grantResult['grantedTokens'],
        'tokenBalance' => $grantResult['tokenBalance'],
        'updatedAt' => gmdate('c'),
    ]));

    paypalJsonResponse(200, [
        'success' => true,
        'status' => 'COMPLETED',
        'orderID' => $orderId,
        'captureID' => (string) ($existingOrderState['captureID'] ?? ''),
        'tokenBalance' => $grantResult['tokenBalance'],
        'grantedTokens' => $grantResult['grantedTokens'],
    ]);
}

$accessToken = paypalGetAccessToken();

$paypalResponse = paypalCurlJsonRequest(
    'POST',
    PAYPAL_BASE_URL . '/v2/checkout/orders/' . rawurlencode($orderId) . '/capture',
    [
        'Authorization: Bearer ' . $accessToken,
        'Accept: application/json',
    ],
    (object) []
);

$paypalJson = $paypalResponse['json'];

if ($paypalResponse['statusCode'] < 200 || $paypalResponse['statusCode'] >= 300 || !is_array($paypalJson)) {
    paypalJsonResponse(502, [
        'success' => false,
        'error' => 'PayPal Capture ist fehlgeschlagen.',
        'paypalStatus' => $paypalResponse['statusCode'],
        'paypalResponse' => $paypalJson ?? $paypalResponse['rawBody'],
    ]);
}

$status = (string) ($paypalJson['status'] ?? '');
$purchaseUnit = $paypalJson['purchase_units'][0] ?? null;
$capture = $purchaseUnit['payments']['captures'][0] ?? null;
$captureStatus = is_array($capture) ? (string) ($capture['status'] ?? '') : '';

if ($status !== 'COMPLETED' || $captureStatus !== 'COMPLETED') {
    paypalPersistOrderState($orderId, array_merge($existingOrderState, [
        'status' => 'capture_failed',
        'paid' => false,
        'updatedAt' => gmdate('c'),
        'paypalCaptureResponse' => $paypalJson,
    ]));

    paypalJsonResponse(400, [
        'success' => false,
        'error' => 'PayPal meldet keinen abgeschlossenen Capture-Status.',
        'paypalStatus' => $status,
        'paypalCaptureStatus' => $captureStatus,
        'paypalResponse' => $paypalJson,
    ]);
}

$capturedAmount = $capture['amount']['value'] ?? null;
$capturedCurrency = $capture['amount']['currency_code'] ?? null;

if ((string) $capturedAmount !== ORDER_AMOUNT || (string) $capturedCurrency !== ORDER_CURRENCY) {
    paypalPersistOrderState($orderId, array_merge($existingOrderState, [
        'status' => 'amount_mismatch',
        'paid' => false,
        'updatedAt' => gmdate('c'),
        'paypalCaptureResponse' => $paypalJson,
    ]));

    paypalJsonResponse(400, [
        'success' => false,
        'error' => 'Der serverseitig erwartete Betrag stimmt nicht mit dem Capture überein.',
        'expectedAmount' => ORDER_AMOUNT,
        'expectedCurrency' => ORDER_CURRENCY,
        'capturedAmount' => $capturedAmount,
        'capturedCurrency' => $capturedCurrency,
    ]);
}

$captureId = is_array($capture) ? (string) ($capture['id'] ?? '') : '';
$grantResult = pocketbaseGrantTokensForOrder($authUserId, $orderId, $captureId);

paypalPersistOrderState($orderId, array_merge($existingOrderState, [
    'status' => 'paid',
    'paid' => true,
    'captureID' => $captureId,
    'tokensGranted' => true,
    'grantedTokens' => $grantResult['grantedTokens'],
    'tokenBalance' => $grantResult['tokenBalance'],
    'paidAt' => gmdate('c'),
    'updatedAt' => gmdate('c'),
    'paypalCaptureResponse' => $paypalJson,
]));

paypalJsonResponse(200, [
    'success' => true,
    'status' => $status,
    'orderID' => $orderId,
    'captureID' => $captureId,
    'tokenBalance' => $grantResult['tokenBalance'],
    'grantedTokens' => $grantResult['grantedTokens'],
]);