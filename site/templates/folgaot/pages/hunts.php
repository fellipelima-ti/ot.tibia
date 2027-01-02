<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Números das hunts';

// Medias reais das hunts dos jogadores nos ultimos 30 dias (data/scripts/sistemas/tracker_numeros.lua grava as
// sessoes de pelo menos 10 minutos e 20 abates na tabela folgaot_hunt_sessoes).
if (!function_exists('fo_h')) {
	function fo_h($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }
}
$VOCS = [0 => 'Todas', 1 => 'Sorcerer', 2 => 'Druid', 3 => 'Paladin', 4 => 'Knight', 9 => 'Monk'];
$voc = isset($_GET['voc']) ? (int)$_GET['voc'] : 0;
if (!isset($VOCS[$voc])) { $voc = 0; }
$ordem = ($_GET['ordem'] ?? 'exp') === 'lucro' ? 'lucro' : 'exp';

echo '<div class="fo-hero"><h1>Números das hunts</h1><p>Média real do que os jogadores conseguem em cada hunt nos últimos 30 dias: experiência por hora, lucro por hora (loot menos poções) e mortes. Só contam caçadas de pelo menos 10 minutos.</p></div>';

$tabela = false;
try {
	$tabela = (bool)$db->query("SHOW TABLES LIKE 'folgaot_hunt_sessoes'")->fetch();
} catch (Throwable $e) {
}
if (!$tabela) {
	echo '<div class="fo-aviso">Ainda não há números: eles aparecem depois das primeiras caçadas.</div>';
	return;
}

echo '<p>Vocação: ';
foreach ($VOCS as $id => $nome) {
	$link = '?subtopic=hunts&voc=' . $id . '&ordem=' . $ordem;
	echo $id === $voc ? '<b>' . $nome . '</b> ' : '<a href="' . $link . '">' . $nome . '</a> ';
}
echo ' &middot; Ordenar por: ' . ($ordem === 'exp' ? '<b>experiência</b> <a href="?subtopic=hunts&voc=' . $voc . '&ordem=lucro">lucro</a>'
	: '<a href="?subtopic=hunts&voc=' . $voc . '&ordem=exp">experiência</a> <b>lucro</b>') . '</p>';

$desde = time() - 30 * 86400;
$filtroVoc = $voc ? ' AND `vocacao` = ' . $voc : '';
$ordemSql = $ordem === 'lucro' ? 'lucro_h' : 'exp_h';
$q = $db->query("SELECT `hunt`, COUNT(*) AS sessoes, COUNT(DISTINCT `player_id`) AS jogadores,
	ROUND(AVG(`level`)) AS nivel, MIN(`level`) AS nivel_min, MAX(`level`) AS nivel_max,
	SUM(`exp`) / SUM(`segundos`) * 3600 AS exp_h,
	(SUM(`loot`) - SUM(`suprimentos`)) / SUM(`segundos`) * 3600 AS lucro_h,
	SUM(`mortes`) / SUM(`segundos`) * 3600 AS mortes_h,
	SUM(`abates`) / SUM(`segundos`) * 3600 AS abates_h
	FROM `folgaot_hunt_sessoes` WHERE `criado` >= $desde $filtroVoc
	GROUP BY `hunt` HAVING sessoes >= 2 ORDER BY $ordemSql DESC LIMIT 60")->fetchAll();
if (!$q) {
	echo '<div class="fo-aviso">Ainda não há caçadas suficientes' . ($voc ? ' de ' . $VOCS[$voc] : '') . ' nos últimos 30 dias.</div>';
	return;
}
$fmt = function ($n) {
	$n = (float)$n;
	if (abs($n) >= 1000000) { return number_format($n / 1000000, 1, ',', '.') . ' kk'; }
	if (abs($n) >= 1000) { return number_format($n / 1000, 0, ',', '.') . ' k'; }
	return number_format($n, 0, ',', '.');
};
echo '<table class="fo-tabela" style="width:100%"><tr><th>Hunt (monstro principal)</th><th>Level</th><th>Exp/hora</th><th>Lucro/hora</th><th>Mortes/hora</th><th>Abates/hora</th><th>Caçadas</th></tr>';
foreach ($q as $h) {
	$lucro = (float)$h['lucro_h'];
	echo '<tr><td><b>' . fo_h($h['hunt']) . '</b></td>';
	echo '<td>' . (int)$h['nivel'] . ' <small>(' . (int)$h['nivel_min'] . '-' . (int)$h['nivel_max'] . ')</small></td>';
	echo '<td>' . $fmt($h['exp_h']) . '</td>';
	echo '<td style="color:' . ($lucro >= 0 ? '#5fbf5f' : '#e06060') . '">' . $fmt($lucro) . '</td>';
	echo '<td>' . number_format((float)$h['mortes_h'], 2, ',', '.') . '</td>';
	echo '<td>' . number_format((float)$h['abates_h'], 0, ',', '.') . '</td>';
	echo '<td>' . (int)$h['sessoes'] . ' <small>(' . (int)$h['jogadores'] . ' jog.)</small></td></tr>';
}
echo '</table><p><small>Lucro = valor do loot que caiu (preço do Mercador de Loot e moedas) menos as poções gastas. Hunts com menos de 2 caçadas não aparecem.</small></p>';
