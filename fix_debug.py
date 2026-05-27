from pathlib import Path
path = Path('/var/www/html/api/paypal/capture-order.php')
content = path.read_text()

# Basic sanitization: start fresh from backup if we messed up
import os
os.system("sudo cp /var/www/html/api/paypal/capture-order.php.bak-* /tmp/capture-order.php.clean 2>/dev/null")
# Wait, let's just use string replacement carefully.
# We want to wrap the code after require config.php in a try-catch.

lines = content.splitlines()
new_lines = []
found_require = False
for line in lines:
    new_lines.append(line)
    if "require __DIR__ . '/config.php';" in line and not found_require:
        new_lines.append("")
        new_lines.append("error_reporting(E_ALL);")
        new_lines.append("ini_set('log_errors','1');")
        new_lines.append("ini_set('error_log','/tmp/paypal-capture-debug.log');")
        new_lines.append("")
        new_lines.append("try {")
        found_require = True

if found_require:
    new_lines.append("} catch (\\Throwable $t) {")
    new_lines.append("    error_log('PAYPAL_DEBUG_ERROR: ' . $t->getMessage() . ' in ' . $t->getFile() . ':' . $t->getLine());")
    new_lines.append("    if (!headers_sent()) {")
    new_lines.append("        paypalJsonResponse(500, ['success' => false, 'error' => 'Internal Server Error: ' . $t->getMessage()]);")
    new_lines.append("    }")
    new_lines.append("}")

path.write_text("\n".join(new_lines))
