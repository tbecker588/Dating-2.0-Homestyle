<?php
declare(strict_types=1);

putenv('PAYPAL_MODE=sandbox');

require __DIR__ . '/../paypal/capture-order.php';