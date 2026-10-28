<?php
// keys.space-command.ca's only public file. Everything else lives outside the
// web root, in ~/keys-signer (see signer/README.md).
declare(strict_types=1);
require dirname(__DIR__) . '/keys-signer/lib/app.php';
route();
