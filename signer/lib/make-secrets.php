<?php
// Run once on the host by signer/deploy.sh: writes ~/keys-signer/secrets.php
// with a fresh hash key and admin token. Never overwrites an existing file.
declare(strict_types=1);

if (PHP_SAPI !== 'cli') exit(1);
$path = __DIR__ . '/../secrets.php';
if (file_exists($path)) exit(0);

umask(077);
$secrets = [
    'hash_key' => bin2hex(random_bytes(32)),
    'admin_token' => bin2hex(random_bytes(24)),
    'mail_from' => 'support@space-command.ca',
    'beta_download_url' => 'https://space-command.ca/beta/',
    'discord_url' => '',
];
file_put_contents($path, "<?php\n// Made by make-secrets.php. Never in git.\nreturn " . var_export($secrets, true) . ";\n");
echo "made keys-signer/secrets.php\n";
