<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Guerras';

// Guerras de guild (data/scripts/sistemas/guerras.lua grava em guild_wars e guildwar_kills) e ranking de frags
// (mortes de jogador por jogador em player_deaths nos ultimos 30 dias).
if (!function_exists('fo_h')) {
	function fo_h($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }
}
$VOC = config('vocations') ?? [];
$ativas = $terminadas = $frags = [];
try {
	$placar = "(SELECT COUNT(*) FROM `guildwar_kills` k WHERE k.`warid` = w.`id` AND k.`killerguild` = w.`guild1`) AS f1,
		(SELECT COUNT(*) FROM `guildwar_kills` k WHERE k.`warid` = w.`id` AND k.`killerguild` = w.`guild2`) AS f2";
	$ativas = $db->query("SELECT w.*, $placar FROM `guild_wars` w WHERE w.`status` = 1 ORDER BY w.`started` DESC")->fetchAll();
	$terminadas = $db->query("SELECT w.*, $placar FROM `guild_wars` w WHERE w.`status` = 4 ORDER BY w.`ended` DESC LIMIT 15")->fetchAll();
	$desde = time() - 30 * 86400;
	$frags = $db->query("SELECT d.`killed_by` AS nome, COUNT(*) AS n, p.`level`, p.`vocation`
		FROM `player_deaths` d JOIN `players` p ON p.`name` = d.`killed_by`
		WHERE d.`is_player` = 1 AND d.`time` >= $desde AND p.`group_id` <= 1
		GROUP BY d.`killed_by` ORDER BY n DESC LIMIT 20")->fetchAll();
} catch (Throwable $e) {
}
$data = fn($t) => $t ? date('d/m/Y', (int)$t) : '-';
?>
<div class="fo-hero">
	<h1>Guerras e PvP</h1>
	<p>Guerras de guild e quem mais matou jogadores nos últimos 30 dias. Líder de guild declara guerra no jogo com
		<b>!guerra declarar Guild, frags</b>; durante a guerra as duas guilds se matam sem caveira.</p>
</div>

<h2>Guerras ativas</h2>
<table class="fo-tabela">
	<tr><th>Guilds</th><th>Placar</th><th>Vence com</th><th>Desde</th></tr>
	<?php foreach ($ativas as $w) { ?>
	<tr>
		<td><b><?php echo fo_h($w['name1']); ?></b> x <b><?php echo fo_h($w['name2']); ?></b></td>
		<td style="font-size:16px"><b><?php echo (int)$w['f1']; ?> x <?php echo (int)$w['f2']; ?></b></td>
		<td><?php echo (int)$w['frags_limit']; ?> frags</td>
		<td><?php echo $data($w['started']); ?></td>
	</tr>
	<?php } ?>
	<?php if (!$ativas) { echo '<tr><td colspan="4">Nenhuma guerra acontecendo agora.</td></tr>'; } ?>
</table>

<h2>Guerras que terminaram</h2>
<table class="fo-tabela">
	<tr><th>Vencedora</th><th>Placar</th><th>Fim</th></tr>
	<?php foreach ($terminadas as $w) {
		$v = (int)$w['f1'] >= (int)$w['f2'] ? $w['name1'] : $w['name2']; ?>
	<tr>
		<td><b style="color:var(--dourado)"><?php echo fo_h($v); ?></b></td>
		<td><?php echo fo_h($w['name1']); ?> <?php echo (int)$w['f1']; ?> x <?php echo (int)$w['f2']; ?> <?php echo fo_h($w['name2']); ?></td>
		<td><?php echo $data($w['ended']); ?></td>
	</tr>
	<?php } ?>
	<?php if (!$terminadas) { echo '<tr><td colspan="3">Ainda não houve guerras.</td></tr>'; } ?>
</table>

<h2>Ranking de frags (30 dias)</h2>
<table class="fo-tabela">
	<tr><th>#</th><th>Personagem</th><th>Jogadores mortos</th></tr>
	<?php foreach ($frags as $i => $f) { ?>
	<tr>
		<td><?php echo $i + 1; ?></td>
		<td><b><a href="<?php echo getLink('characters') . '/' . urlencode($f['nome']); ?>"><?php echo fo_h($f['nome']); ?></a></b>
			<small>(level <?php echo (int)$f['level']; ?>, <?php echo fo_h($VOC[(int)$f['vocation']] ?? '-'); ?>)</small></td>
		<td><?php echo (int)$f['n']; ?></td>
	</tr>
	<?php } ?>
	<?php if (!$frags) { echo '<tr><td colspan="3">Ninguém matou jogadores nos últimos 30 dias.</td></tr>'; } ?>
</table>
