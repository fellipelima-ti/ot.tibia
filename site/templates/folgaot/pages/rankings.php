<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Rankings';

// Rankings do FolgaOt: o progresso dos sistemas fica na tabela kv_ot do servidor (data/lib/canary/kv.lua),
// com chaves "player:<id>.bestiario.<raceId>" (mortes), "player:<id>.bestiario.pontos" (pontos de charm),
// "player:<id>.bosstiary.<bossId>" e "player:<id>.bosstiary.pontos".
if (!function_exists('fo_h')) {
	function fo_h($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }
}
$VOC = config('vocations') ?? [];
$TIPOS = [
	'bestiario' => 'Bestiário',
	'bosses' => 'Caçadores de bosses',
	'guilds' => 'Guilds (level médio)',
];
$tipo = (string)($_GET['tipo'] ?? 'bestiario');
if (!isset($TIPOS[$tipo])) { $tipo = 'bestiario'; }
$ehGuild = $tipo === 'guilds';

function fo_ranking_kv($db, $escopo) {
	$like = $db->quote('player:%.' . $escopo . '.%');
	$pontos = $db->quote('%.' . 'pontos');
	return $db->query("SELECT p.`name`, p.`level`, p.`vocation`,
			COALESCE(SUM(CASE WHEN x.`chave` LIKE $pontos THEN x.`v` END), 0) AS a,
			COALESCE(SUM(CASE WHEN x.`chave` NOT LIKE $pontos AND x.`v` > 0 THEN 1 END), 0) AS b
		FROM (SELECT CAST(SUBSTRING_INDEX(SUBSTRING_INDEX(`chave`, '.', 1), ':', -1) AS UNSIGNED) AS pid, `chave`,
			CAST(`valor` AS SIGNED) AS v FROM `kv_ot` WHERE `chave` LIKE $like) x
		JOIN `players` p ON p.`id` = x.`pid`
		WHERE p.`group_id` <= 1
		GROUP BY x.`pid` ORDER BY a DESC, b DESC LIMIT 50")->fetchAll();
}

$linhas = [];
$colunas = [];
try {
	if ($tipo === 'bestiario') {
		$colunas = ['Pontos de charm', 'Monstros descobertos'];
		$linhas = fo_ranking_kv($db, 'bestiario');
	} elseif ($tipo === 'bosses') {
		$colunas = ['Pontos de boss', 'Bosses diferentes'];
		$linhas = fo_ranking_kv($db, 'bosstiary');
	} else {
		$colunas = ['Level médio', 'Membros'];
		$linhas = $db->query('SELECT g.`name`, ROUND(AVG(p.`level`)) AS a, COUNT(*) AS b
			FROM `guild_membership` m JOIN `guilds` g ON g.`id` = m.`guild_id` JOIN `players` p ON p.`id` = m.`player_id`
			WHERE p.`group_id` <= 1 GROUP BY m.`guild_id` ORDER BY a DESC, b DESC LIMIT 50')->fetchAll();
	}
} catch (Throwable $e) {
	$linhas = []; // tabela kv_ot ainda nao criada (o servidor cria na primeira vez que liga)
}
?>
<div class="fo-hero">
	<h1>Rankings</h1>
	<p>Quem mais completou o bestiário e caçou bosses, e as guilds mais fortes. O ranking de level e skills fica em <a href="<?php echo getLink('highscores'); ?>">Ranking</a>.</p>
</div>

<p class="fo-cidades">
	<?php foreach ($TIPOS as $k => $nome) {
		$ativa = $k === $tipo ? ' style="font-weight:bold;color:var(--dourado)"' : '';
		echo '<a href="' . getLink('rankings') . '?tipo=' . $k . '"' . $ativa . '>' . fo_h($nome) . '</a> &nbsp; ';
	} ?>
</p>

<h2><?php echo fo_h($TIPOS[$tipo]); ?></h2>
<table class="fo-tabela">
	<tr><th>#</th><th><?php echo $ehGuild ? 'Guild' : 'Personagem'; ?></th>
		<?php foreach ($colunas as $c) { echo '<th>' . fo_h($c) . '</th>'; } ?></tr>
	<?php foreach ($linhas as $i => $l) { ?>
	<tr>
		<td><?php echo $i + 1; ?></td>
		<?php if ($ehGuild) { ?>
		<td><b><a href="<?php echo getLink('guilds') . '/' . urlencode($l['name']); ?>"><?php echo fo_h($l['name']); ?></a></b></td>
		<?php } else { ?>
		<td><b><a href="<?php echo getLink('characters') . '/' . urlencode($l['name']); ?>"><?php echo fo_h($l['name']); ?></a></b>
			<small>(level <?php echo (int)$l['level']; ?>, <?php echo fo_h($VOC[(int)$l['vocation']] ?? '-'); ?>)</small></td>
		<?php } ?>
		<td><?php echo number_format((int)$l['a'], 0, ',', '.'); ?></td>
		<td><?php echo number_format((int)$l['b'], 0, ',', '.'); ?></td>
	</tr>
	<?php } ?>
	<?php if (!$linhas) { echo '<tr><td colspan="4">Ainda não tem ninguém neste ranking.</td></tr>'; } ?>
</table>
