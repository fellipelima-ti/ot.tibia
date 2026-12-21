<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Suporte';

// Tickets de suporte: os mesmos do jogo (data/scripts/sistemas/tickets.lua, tabelas folgaot_tickets e folgaot_ticket_msgs)
$fo_msg = '';
$fo_erro = false;

if (!function_exists('fo_h')) {
	function fo_h($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }
}

$tabelas = false;
try {
	$tabelas = (bool)$db->query("SHOW TABLES LIKE 'folgaot_tickets'")->fetch();
} catch (Throwable $e) {
}

if (!$logged) {
	echo '<div class="fo-hero"><h1>Suporte</h1><p>Fale com a staff do FolgaOt: bugs, denúncias, dúvidas ou problemas com a conta.</p></div>';
	echo '<div class="fo-aviso">Entre na sua conta para ver e abrir chamados. <a href="' . getLink('account/manage') . '">Entrar</a></div>';
	echo '<p>No jogo, use o botão <b>Suporte</b> do OTClient FolgaOt ou digite <code>!ticket &lt;mensagem&gt;</code>.</p>';
	return;
}
if (!$tabelas) {
	echo '<div class="fo-aviso">O suporte ainda não está pronto: ligue o servidor uma vez para criar as tabelas.</div>';
	return;
}

$conta = (int)$account_logged->getId();
$tipoConta = 1;
try {
	$r = $db->query('SELECT `type` FROM `accounts` WHERE `id` = ' . $conta)->fetch();
	$tipoConta = $r ? (int)$r['type'] : 1;
} catch (Throwable $e) {
}
$staff = $tipoConta >= 3 || (function_exists('admin') && admin());

if (empty($_SESSION['fo_ticket_token'])) {
	$_SESSION['fo_ticket_token'] = bin2hex(random_bytes(16));
}
$token = $_SESSION['fo_ticket_token'];

// personagens da conta (para assinar as mensagens)
$personagens = [];
foreach ($db->query('SELECT `id`, `name` FROM `players` WHERE `account_id` = ' . $conta . ' ORDER BY `name`') as $p) {
	$personagens[(int)$p['id']] = $p['name'];
}

if (!function_exists('fo_ticket')) { function fo_ticket($db, $id) {
	return $db->query('SELECT * FROM `folgaot_tickets` WHERE `id` = ' . (int)$id)->fetch();
} }

if ($_SERVER['REQUEST_METHOD'] === 'POST' && hash_equals($token, (string)($_POST['token'] ?? ''))) {
	$acao = $_POST['acao'] ?? '';
	$texto = trim(mb_substr(preg_replace('/[\x00-\x1F\x7F]/u', ' ', (string)($_POST['texto'] ?? '')), 0, 600));
	$pid = (int)($_POST['personagem'] ?? 0);
	$autor = $personagens[$pid] ?? (reset($personagens) ?: 'Conta ' . $conta);
	$agora = time();
	if ($acao === 'abrir') {
		$assunto = trim(mb_substr(preg_replace('/[\x00-\x1F\x7F]/u', ' ', (string)($_POST['assunto'] ?? '')), 0, 60));
		$abertos = (int)$db->query("SELECT COUNT(*) AS n FROM `folgaot_tickets` WHERE `account_id` = $conta AND `estado` <> 'fechado'")->fetch()['n'];
		if (mb_strlen($texto) < 5) {
			$fo_msg = 'Escreva a sua mensagem (pelo menos 5 letras).'; $fo_erro = true;
		} elseif ($abertos >= 3 && !$staff) {
			$fo_msg = 'Você já tem 3 chamados abertos. Espere a resposta ou feche um deles.'; $fo_erro = true;
		} else {
			if ($assunto === '') { $assunto = mb_substr($texto, 0, 40); }
			$db->query('INSERT INTO `folgaot_tickets` (`account_id`, `player_id`, `player_name`, `assunto`, `estado`, `criado`, `atualizado`, `lido_jogador`, `lido_staff`) VALUES ('
				. $conta . ', ' . ($pid ?: 0) . ', ' . $db->quote($autor) . ', ' . $db->quote($assunto) . ", 'aberto', $agora, $agora, 1, 0)");
			$novo = (int)$db->lastInsertId();
			$db->query('INSERT INTO `folgaot_ticket_msgs` (`ticket_id`, `autor`, `staff`, `texto`, `criado`) VALUES (' . $novo . ', ' . $db->quote($autor) . ', 0, ' . $db->quote($texto) . ", $agora)");
			$fo_msg = 'Chamado #' . $novo . ' aberto. A staff responde aqui e no jogo.';
			$_GET['ver'] = $novo;
		}
	} elseif ($acao === 'responder' || $acao === 'fechar') {
		$t = fo_ticket($db, $_POST['id'] ?? 0);
		if (!$t || (!$staff && (int)$t['account_id'] !== $conta)) {
			$fo_msg = 'Chamado não encontrado.'; $fo_erro = true;
		} elseif ($acao === 'fechar') {
			$db->query("UPDATE `folgaot_tickets` SET `estado` = 'fechado', `atualizado` = $agora WHERE `id` = " . (int)$t['id']);
			$fo_msg = 'Chamado #' . (int)$t['id'] . ' fechado.';
			$_GET['ver'] = (int)$t['id'];
		} elseif (mb_strlen($texto) < 2) {
			$fo_msg = 'Escreva a resposta.'; $fo_erro = true;
			$_GET['ver'] = (int)$t['id'];
		} else {
			$comoStaff = $staff && (int)$t['account_id'] !== $conta;
			$db->query('INSERT INTO `folgaot_ticket_msgs` (`ticket_id`, `autor`, `staff`, `texto`, `criado`) VALUES (' . (int)$t['id'] . ', ' . $db->quote($autor) . ', ' . ($comoStaff ? 1 : 0) . ', ' . $db->quote($texto) . ", $agora)");
			if ($comoStaff) {
				$db->query("UPDATE `folgaot_tickets` SET `estado` = 'respondido', `atualizado` = $agora, `lido_jogador` = 0, `lido_staff` = 1 WHERE `id` = " . (int)$t['id']);
			} else {
				$db->query("UPDATE `folgaot_tickets` SET `estado` = 'aberto', `atualizado` = $agora, `lido_staff` = 0 WHERE `id` = " . (int)$t['id']);
			}
			$fo_msg = 'Mensagem enviada.';
			$_GET['ver'] = (int)$t['id'];
		}
	}
}

$onde = $staff ? "`estado` <> 'fechado' OR `account_id` = $conta" : "`account_id` = $conta";
$lista = $db->query("SELECT * FROM `folgaot_tickets` WHERE $onde ORDER BY `atualizado` DESC LIMIT 60")->fetchAll();
$ver = isset($_GET['ver']) ? fo_ticket($db, $_GET['ver']) : null;
if ($ver && !$staff && (int)$ver['account_id'] !== $conta) {
	$ver = null;
}
if ($ver) {
	if ($staff && (int)$ver['account_id'] !== $conta) {
		$db->query('UPDATE `folgaot_tickets` SET `lido_staff` = 1 WHERE `id` = ' . (int)$ver['id']);
	} else {
		$db->query('UPDATE `folgaot_tickets` SET `lido_jogador` = 1 WHERE `id` = ' . (int)$ver['id']);
	}
}
$estados = ['aberto' => 'aberto', 'respondido' => 'respondido', 'fechado' => 'fechado'];
?>
<div class="fo-hero">
	<h1>Suporte</h1>
	<p>Fale com a staff do FolgaOt. Os chamados são os mesmos do jogo (botão <b>Suporte</b> do OTClient FolgaOt).</p>
</div>

<?php if ($fo_msg !== '') { ?>
<div class="fo-aviso" style="<?php echo $fo_erro ? 'border-color:#a33;' : ''; ?>"><?php echo fo_h($fo_msg); ?></div>
<?php } ?>

<h2><?php echo $staff ? 'Chamados (staff)' : 'Meus chamados'; ?></h2>
<table class="fo-tabela">
	<tr><th>#</th><?php if ($staff) { echo '<th>Jogador</th>'; } ?><th>Assunto</th><th>Situação</th><th>Atualizado</th></tr>
	<?php foreach ($lista as $t) {
		$novo = $staff ? ((int)$t['lido_staff'] === 0) : ((int)$t['lido_jogador'] === 0); ?>
	<tr>
		<td><?php echo (int)$t['id']; ?></td>
		<?php if ($staff) { echo '<td>' . fo_h($t['player_name']) . '</td>'; } ?>
		<td><a href="<?php echo getLink('suporte'); ?>?ver=<?php echo (int)$t['id']; ?>"><?php echo fo_h($t['assunto']); ?></a><?php echo $novo ? ' <b>(novo)</b>' : ''; ?></td>
		<td><?php echo fo_h($estados[$t['estado']] ?? $t['estado']); ?></td>
		<td><?php echo date('d/m/Y H:i', (int)$t['atualizado']); ?></td>
	</tr>
	<?php } ?>
	<?php if (!$lista) { echo '<tr><td colspan="5">Nenhum chamado.</td></tr>'; } ?>
</table>

<?php if ($ver) {
	$msgs = $db->query('SELECT * FROM `folgaot_ticket_msgs` WHERE `ticket_id` = ' . (int)$ver['id'] . ' ORDER BY `id`')->fetchAll(); ?>
<h2>#<?php echo (int)$ver['id']; ?> <?php echo fo_h($ver['assunto']); ?></h2>
<p><?php echo fo_h($ver['player_name']); ?> - <?php echo fo_h($estados[$ver['estado']] ?? $ver['estado']); ?> - aberto em <?php echo date('d/m/Y H:i', (int)$ver['criado']); ?></p>
<?php foreach ($msgs as $m) { ?>
<div class="fo-card" style="margin-bottom:8px;<?php echo (int)$m['staff'] ? 'border-color:#3c7a3c;' : ''; ?>">
	<b><?php echo fo_h($m['autor']); ?><?php echo (int)$m['staff'] ? ' (staff)' : ''; ?></b> <small><?php echo date('d/m/Y H:i', (int)$m['criado']); ?></small>
	<p style="white-space:pre-wrap;margin:6px 0 0"><?php echo fo_h($m['texto']); ?></p>
</div>
<?php } ?>
<?php if ($ver['estado'] !== 'fechado') { ?>
<form method="post" action="<?php echo getLink('suporte'); ?>?ver=<?php echo (int)$ver['id']; ?>">
	<input type="hidden" name="token" value="<?php echo fo_h($token); ?>" />
	<input type="hidden" name="id" value="<?php echo (int)$ver['id']; ?>" />
	<?php if ($personagens) { ?>
	<p>Assinar como: <select name="personagem"><?php foreach ($personagens as $pid => $nome) { echo '<option value="' . $pid . '">' . fo_h($nome) . '</option>'; } ?></select></p>
	<?php } ?>
	<p><textarea name="texto" rows="4" maxlength="600" style="width:100%"></textarea></p>
	<button type="submit" name="acao" value="responder">Enviar</button>
	<button type="submit" name="acao" value="fechar">Fechar chamado</button>
</form>
<?php } ?>
<?php } ?>

<h2>Abrir um chamado</h2>
<form method="post" action="<?php echo getLink('suporte'); ?>">
	<input type="hidden" name="token" value="<?php echo fo_h($token); ?>" />
	<?php if ($personagens) { ?>
	<p>Personagem: <select name="personagem"><?php foreach ($personagens as $pid => $nome) { echo '<option value="' . $pid . '">' . fo_h($nome) . '</option>'; } ?></select></p>
	<?php } ?>
	<p>Assunto: <input type="text" name="assunto" maxlength="60" style="width:60%" /></p>
	<p><textarea name="texto" rows="5" maxlength="600" style="width:100%" placeholder="Conte o que aconteceu: bug, denúncia, dúvida, problema com a conta..."></textarea></p>
	<button type="submit" name="acao" value="abrir">Abrir chamado</button>
</form>
