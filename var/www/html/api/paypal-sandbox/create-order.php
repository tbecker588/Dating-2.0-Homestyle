<?php
declare(strict_types=1);

putenv('PAYPAL_MODE=sandbox');

require __DIR__ . '/../paypal/create-order.php';