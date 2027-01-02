<?php
// FolgaOt - recebe os erros do cliente (mod folgaot_erros do OTClient, PC e celular) e guarda no banco.
// O mesmo erro (mesmo texto, sem numeros de memoria/tempo) vira uma linha so, com o contador de vezes.
// A equipe ve tudo no site, pagina "erros" (templates/folgaot/pages/erros.php).
// Limites: JSON de ate 64 KB, ate 20 erros por envio, 2000 caracteres por erro, 30 envios por IP a cada 10 minutos.

function fo_responder($codigo, $dados)
{
	http_response_code($codigo);
	$corpo = json_encode($dados);
	header('Content-Type: application/json');
	header('Cache-Control: no-store');
	header('Content-Length: ' . strlen($corpo));
	echo $corpo;
	exit;
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
	fo_responder(405, ['ok' => false]);
}
$bruto = file_get_contents('php://input', false, null, 0, 65536);
$dados = json_decode((string)$bruto, true);
if (!is_array($dados) || !isset($dados['erros']) || !is_array($dados['erros'])) {
	fo_responder(400, ['ok' => false]);
}

// banco: o MyAAC guarda o caminho do servidor no config.local.php e le a senha do config.lua de la
$config = [];
if (is_file(__DIR__ . '/config.local.php')) {
	require __DIR__ . '/config.local.php';
}
$luaPath = rtrim($config['server_path'] ?? '', '/') . '/config.lua';
if (!is_file($luaPath)) {
	fo_responder(500, ['ok' => false]);
}
$lua = file_get_contents($luaPath);
$ler = function ($chave, $padrao = '') use ($lua) {
	return preg_match('/^\s*' . $chave . '\s*=\s*"?([^"\r\n]*)"?/m', $lua, $m) ? trim($m[1]) : $padrao;
};
try {
	$pdo = new PDO('mysql:host=' . $ler('mysqlHost', '127.0.0.1') . ';port=' . (int)$ler('mysqlPort', '3306') .
		';dbname=' . $ler('mysqlDatabase') . ';charset=utf8mb4', $ler('mysqlUser'), $ler('mysqlPass'),
		[PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
} catch (Throwable $e) {
	fo_responder(500, ['ok' => false]);
}
$pdo->exec("CREATE TABLE IF NOT EXISTS `folgaot_erros_cliente` (
	`id` int unsigned NOT NULL AUTO_INCREMENT,
	`hash` char(40) NOT NULL,
	`mensagem` text NOT NULL,
	`plataforma` varchar(32) NOT NULL DEFAULT '',
	`versao` varchar(64) NOT NULL DEFAULT '',
	`personagem` varchar(64) NOT NULL DEFAULT '',
	`vezes` int unsigned NOT NULL DEFAULT 1,
	`primeira` int unsigned NOT NULL,
	`ultima` int unsigned NOT NULL,
	`resolvido` tinyint(1) NOT NULL DEFAULT 0,
	PRIMARY KEY (`id`),
	UNIQUE KEY `hash` (`hash`),
	KEY `ultima` (`ultima`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
$pdo->exec("CREATE TABLE IF NOT EXISTS `folgaot_erros_limite` (
	`ip` varchar(45) NOT NULL,
	`janela` int unsigned NOT NULL,
	`envios` int unsigned NOT NULL DEFAULT 0,
	PRIMARY KEY (`ip`, `janela`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");

// limite por IP (janelas de 10 minutos)
$ip = substr((string)($_SERVER['REMOTE_ADDR'] ?? ''), 0, 45);
$janela = intdiv(time(), 600);
$st = $pdo->prepare('INSERT INTO `folgaot_erros_limite` (`ip`, `janela`, `envios`) VALUES (?, ?, 1)
	ON DUPLICATE KEY UPDATE `envios` = `envios` + 1');
$st->execute([$ip, $janela]);
$st = $pdo->prepare('SELECT `envios` FROM `folgaot_erros_limite` WHERE `ip` = ? AND `janela` = ?');
$st->execute([$ip, $janela]);
if ((int)$st->fetchColumn() > 30) {
	fo_responder(429, ['ok' => false]);
}
if (mt_rand(1, 50) === 1) {
	$pdo->prepare('DELETE FROM `folgaot_erros_limite` WHERE `janela` < ?')->execute([$janela - 6]);
}

$limpar = function ($s, $max) {
	$s = preg_replace('/[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]/u', '', (string)$s);
	return mb_substr(trim($s), 0, $max);
};
$plataforma = $limpar($dados['plataforma'] ?? '', 32);
$versao = $limpar($dados['versao'] ?? '', 64);
$personagem = $limpar($dados['personagem'] ?? '', 64);
$agora = time();
$st = $pdo->prepare('INSERT INTO `folgaot_erros_cliente` (`hash`, `mensagem`, `plataforma`, `versao`, `personagem`, `vezes`, `primeira`, `ultima`)
	VALUES (?, ?, ?, ?, ?, ?, ?, ?)
	ON DUPLICATE KEY UPDATE `vezes` = `vezes` + VALUES(`vezes`), `ultima` = VALUES(`ultima`), `plataforma` = VALUES(`plataforma`),
	`versao` = VALUES(`versao`), `personagem` = VALUES(`personagem`), `resolvido` = 0');
$gravados = 0;
foreach (array_slice($dados['erros'], 0, 20) as $e) {
	if (!is_array($e)) {
		continue;
	}
	$msg = $limpar($e['mensagem'] ?? '', 2000);
	if ($msg === '') {
		continue;
	}
	$vezes = max(1, min(1000, (int)($e['vezes'] ?? 1)));
	// agrupa erros iguais: tira enderecos de memoria, numeros longos e horarios
	$chave = preg_replace(['/0x[0-9a-fA-F]+/', '/\d{3,}/', '/\s+/'], ['0x', 'N', ' '], $msg);
	$st->execute([sha1($plataforma . '|' . $chave), $msg, $plataforma, $versao, $personagem, $vezes, $agora, $agora]);
	$gravados++;
}
fo_responder(200, ['ok' => true, 'gravados' => $gravados]);
