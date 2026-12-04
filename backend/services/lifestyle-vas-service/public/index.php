<?php

declare(strict_types=1);

require_once __DIR__ . '/../vendor/autoload.php';

use App\Http\Router;
use App\Infrastructure\HttpPaymentBridgeClient;
use App\Infrastructure\MariaDbVasRepository;

$dbHost = getenv('MARIADB_HOST') ?: 'mariadb-lifestyle';
$dbPort = (int) (getenv('MARIADB_PORT') ?: '3306');
$dbName = getenv('MARIADB_DATABASE') ?: 'ewallet_lifestyle_db';
$dbUser = getenv('MARIADB_USER') ?: 'lifestyle_db_user';
$dbPass = getenv('MARIADB_PASSWORD') ?: 'LifestyleDb#Secure2026!';
$paymentUrl = getenv('PAYMENT_SERVICE_URL') ?: 'http://payment-service:8083';
$internalKey = getenv('INTERNAL_API_KEY') ?: 'senhong-internal-chatbot-key-2026';

$repo = MariaDbVasRepository::connect($dbHost, $dbPort, $dbName, $dbUser, $dbPass);
$bridge = new HttpPaymentBridgeClient($paymentUrl, $internalKey);
$router = new Router($repo, $bridge);

$headers = [];
foreach ($_SERVER as $key => $value) {
    if (str_starts_with($key, 'HTTP_')) {
        $name = strtolower(str_replace('_', '-', substr($key, 5)));
        $headers[$name] = (string) $value;
    }
}
$method = strtoupper((string) ($_SERVER['REQUEST_METHOD'] ?? 'GET'));
$uriPath = (string) parse_url((string) ($_SERVER['REQUEST_URI'] ?? '/'), PHP_URL_PATH);
$rawBody = (string) file_get_contents('php://input');

$result = $router->handle($method, $uriPath, $headers, $_GET, $rawBody);

http_response_code($result['status']);
header('Content-Type: application/json; charset=utf-8');
echo json_encode($result['body'], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
