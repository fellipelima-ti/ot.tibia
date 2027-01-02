<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Erros do cliente';

// Erros que os clientes (PC e celular) mandam sozinhos (site/relatar_erro.php, mod folgaot_erros). So para a equipe.
if (!function_exists('fo_h')) {
	function fo_h($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }
}
$staff = false;
if ($logged) {
	try {
		$r = $db->query('SELECT `type` FROM `accounts` WHERE `id` = ' . (int)$account_logged->getId())->fetch();
		$staff = ($r && (int)$r['type'] >= 3) || (function_exists('admin') && admin());
	} catch (Throwable $e) {
	}
}
if (!$staff) {
	echo '<div class="fo-aviso">Página só para a equipe do FolgaOt.</div>';
	return;
}
$tabela = false;
try {
	$tabela = (bool)$db->query("SHOW TABLES LIKE 'folgaot_erros_cliente'")->fetch();
} catch (Throwable $e) {
}
echo '<div class="fo-hero"><h1>Erros do cliente</h1><p>Os clientes do FolgaOt (Windows e celular) mandam sozinhos os erros que acontecem. Erros iguais viram uma linha só, com o número de vezes.</p></div>';
if (!$tabela) {
	echo '<div class="fo-aviso">Nenhum erro recebido ainda.</div>';
	return;
}
if (empty($_SESSION['fo_erros_token'])) {
	$_SESSION['fo_erros_token'] = bin2hex(random_bytes(16));
}
$token = $_SESSION['fo_erros_token'];
if ($_SERVER['REQUEST_METHOD'] === 'POST' && hash_equals($token, (string)($_POST['token'] ?? ''))) {
	if (($_POST['acao'] ?? '') === 'resolver') {
		$db->query('UPDATE `folgaot_erros_cliente` SET `resolvido` = 1 WHERE `id` = ' . (int)($_POST['id'] ?? 0));
	} elseif (($_POST['acao'] ?? '') === 'limpar') {
		$db->query('DELETE FROM `folgaot_erros_cliente` WHERE `resolvido` = 1');
	}
}
$filtro = ($_GET['ver'] ?? '') === 'todos' ? '' : 'WHERE `resolvido` = 0';
$plat = ['WIN32' => 'Windows', 'ANDROID' => 'Celular'];
$lista = $db->query("SELECT * FROM `folgaot_erros_cliente` $filtro ORDER BY `ultima` DESC LIMIT 200")->fetchAll();
$tot = $db->query('SELECT COUNT(*) AS n, COALESCE(SUM(`vezes`), 0) AS v FROM `folgaot_erros_cliente` WHERE `resolvido` = 0')->fetch();
echo '<p><b>' . (int)$tot['n'] . '</b> erros abertos (' . (int)$tot['v'] . ' ocorrências). ';
echo $filtro ? '<a href="?subtopic=erros&ver=todos">Ver também os resolvidos</a>' : '<a href="?subtopic=erros">Só os abertos</a>';
echo '</p><form method="post" style="margin-bottom:10px"><input type="hidden" name="token" value="' . $token . '"><input type="hidden" name="acao" value="limpar"><button type="submit">Apagar os resolvidos</button></form>';
if (!$lista) {
	echo '<div class="fo-aviso">Nenhum erro aberto. 🎉</div>';
	return;
}
echo '<table class="fo-tabela" style="width:100%"><tr><th>Última vez</th><th>Vezes</th><th>Onde</th><th>Erro</th><th></th></tr>';
foreach ($lista as $e) {
	$onde = '';
	foreach ($plat as $k => $nome) {
		if (stripos($e['plataforma'], $k) !== false) { $onde = $nome; }
	}
	$onde = $onde ?: fo_h($e['plataforma']);
	echo '<tr' . ($e['resolvido'] ? ' style="opacity:.5"' : '') . '><td>' . date('d/m H:i', (int)$e['ultima']) . '</td><td><b>' . (int)$e['vezes'] . '</b></td>';
	echo '<td>' . $onde . '<br><small>' . fo_h($e['versao']) . '<br>' . fo_h($e['personagem']) . '</small></td>';
	echo '<td><pre style="white-space:pre-wrap;max-height:180px;overflow:auto;margin:0;font-size:12px">' . fo_h($e['mensagem']) . '</pre></td><td>';
	if (!$e['resolvido']) {
		echo '<form method="post"><input type="hidden" name="token" value="' . $token . '"><input type="hidden" name="acao" value="resolver"><input type="hidden" name="id" value="' . (int)$e['id'] . '"><button type="submit">Resolvido</button></form>';
	}
	echo '</td></tr>';
}
echo '</table>';
