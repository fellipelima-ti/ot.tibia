<?php
/** FolgaOt - informacoes do servidor (lidas do config.lua; substitui a pagina do MyAAC) */
defined('MYAAC') or die('Direct access not allowed!');
require_once __DIR__ . '/folgaot_config.php';
$title = 'Informações do servidor';
$c = folgaConfigLua();
$x = fn($v) => 'x' . rtrim(rtrim(number_format((float)$v, 2, ',', ''), '0'), ',');
$tipos = ['pvp' => 'PvP aberto', 'no-pvp' => 'Sem PvP', 'pvp-enforced' => 'PvP hardcore'];
$aluguel = ['daily' => 'diário', 'weekly' => 'semanal', 'monthly' => 'mensal', 'yearly' => 'anual'];
$endereco = preg_replace('/:\d+$/', '', $_SERVER['HTTP_HOST'] ?? '');
$primeiro = $c['stages'][0]['mult'] ?? $c['rateExp'];
$ultimo = !empty($c['stages']) ? end($c['stages'])['mult'] : $c['rateExp'];
?>
<h1>Informações do servidor</h1>
<div class="fo-cards">
	<div class="fo-card fo-card-dourado"><h3>Experiência</h3><p class="fo-preco"><?php echo $x($primeiro); ?> → <?php echo $x($ultimo); ?></p>
		<p>Por estágios: <a href="<?php echo getLink('exp-stages'); ?>">ver a tabela</a></p></div>
	<div class="fo-card"><h3>Skills e magic</h3><p class="fo-preco"><?php echo $x($c['rateSkill']); ?></p><p>Magic level <?php echo $x($c['rateMagic']); ?></p></div>
	<div class="fo-card"><h3>Loot</h3><p class="fo-preco"><?php echo $x($c['rateLoot']); ?></p><p>Respawn <?php echo $x($c['rateSpawn']); ?></p></div>
	<div class="fo-card"><h3>Mundo</h3><p class="fo-preco"><?php echo $tipos[$c['worldType']] ?? 'PvP'; ?></p><p>PvP a partir do level <?php echo (int)$c['protectionLevel']; ?></p></div>
</div>

<h2>Como conectar</h2>
<table class="fo-tabela">
	<tr><td>Cliente</td><td>OTClient FolgaOt (recomendado: <a href="<?php echo getLink('baixar'); ?>">baixar</a>) ou Tibia 8.60</td></tr>
	<tr><td>Endereço</td><td><b><?php echo htmlspecialchars($endereco); ?></b> · porta <?php echo (int)$c['port']; ?></td></tr>
	<tr><td>Versão</td><td>8.60, com o mapa, os monstros e os sistemas do Tibia atual</td></tr>
	<tr><td>Online</td><td>24 horas, com server save diário</td></tr>
</table>

<h2>PvP e caveiras</h2>
<table class="fo-tabela">
	<tr><td>Battle (PZ lock)</td><td><?php echo round($c['pzLocked'] / 1000); ?> segundos</td></tr>
	<tr><td>Caveira branca</td><td><?php echo round($c['whiteSkullTime'] / 60); ?> minutos</td></tr>
	<tr><td>Caveira vermelha</td><td><?php echo (int)$c['killsToRedSkull']; ?> mortes injustas</td></tr>
	<tr><td>Caveira preta</td><td><?php echo (int)$c['killsToBlackSkull']; ?> mortes injustas</td></tr>
	<tr><td>Cada frag some depois de</td><td><?php echo round($c['timeToDecreaseFrags'] / 3600); ?> horas</td></tr>
</table>

<h2>Outros</h2>
<table class="fo-tabela">
	<tr><td>Casas</td><td><?php echo isset($aluguel[$c['houseRentPeriod']]) ? 'aluguel ' . $aluguel[$c['houseRentPeriod']] : 'sem aluguel'; ?> · compre no jogo ou no leilão do site</td></tr>
	<tr><td>Moeda da Store</td><td>FolgaCoins (FOC): VIP, LootFOC, montarias, roupas e mais</td></tr>
	<tr><td>Bot</td><td>Só o Assistente do cliente FolgaOt. Veja as <a href="<?php echo getLink('regras'); ?>">Regras</a>.</td></tr>
	<tr><td>Comandos</td><td><a href="<?php echo getLink('comandos'); ?>">Lista de comandos</a> · <a href="<?php echo getLink('sistemas'); ?>">Sistemas do FolgaOt</a></td></tr>
</table>
