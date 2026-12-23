<?php
/** FolgaOt - estagios de experiencia (lidos do config.lua; substitui a pagina do MyAAC, que so entendia o stages.xml) */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/folgaot_config.php';
$title = 'Estágios de experiência';
$c = folgaConfigLua();
?>
<h1>Estágios de experiência</h1>
<p>No FolgaOt a experiência é rápida no começo e vai diminuindo nos levels altos. O multiplicador vale para cada monstro que você mata.</p>
<?php if (empty($c['stages'])): ?>
	<p>Experiência: <b>x<?php echo (float)$c['rateExp']; ?></b> em todos os levels.</p>
<?php else: ?>
	<table class="fo-tabela">
		<tr><th>Levels</th><th>Experiência</th></tr>
		<?php foreach ($c['stages'] as $s): ?>
			<tr>
				<td><?php echo $s['max'] === null ? $s['min'] . ' ou mais' : $s['min'] . ' a ' . $s['max']; ?></td>
				<td><b style="color: var(--dourado)">x<?php echo rtrim(rtrim(number_format($s['mult'], 2, ',', ''), '0'), ','); ?></b></td>
			</tr>
		<?php endforeach; ?>
	</table>
<?php endif; ?>
<div class="fo-aviso">Bônus por cima disso: <b>VIP</b>, <b>Prey</b> de experiência, <b>boosted creature</b> do dia e os eventos de experiência dobrada do calendário.</div>
<p>Skills: <b>x<?php echo (float)$c['rateSkill']; ?></b> · Magic level: <b>x<?php echo (float)$c['rateMagic']; ?></b> · Loot: <b>x<?php echo (float)$c['rateLoot']; ?></b></p>
