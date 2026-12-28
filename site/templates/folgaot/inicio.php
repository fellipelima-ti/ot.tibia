<?php
defined('MYAAC') or die('Direct access not allowed!');
/*
 * FolgaOt - topo da pagina inicial (aparece acima das noticias): servidor agora, como comecar, rates, destaques
 * do mundo (ultimas mortes e personagens novos) e os sistemas do FolgaOt. So le o banco e o config.lua.
 */
global $db, $status, $config;

$fi = ['online' => !empty($status['online']), 'jogadores' => (int)($status['players'] ?? 0), 'recorde' => 0,
	'personagens' => 0, 'contas' => 0, 'mortes' => [], 'novos' => []];
try {
	$r = $db->query("SELECT `value` FROM `server_config` WHERE `config` = 'players_record'")->fetch();
	$fi['recorde'] = $r ? (int)$r['value'] : 0;
	$fi['personagens'] = (int)$db->query("SELECT COUNT(*) AS n FROM `players` WHERE `group_id` = 1 AND `name` NOT LIKE '% Sample' AND `deletion` = 0")->fetch()['n'];
	$fi['contas'] = (int)$db->query("SELECT COUNT(*) AS n FROM `accounts`")->fetch()['n'];
	$fi['mortes'] = $db->query("SELECT p.`name`, d.`level`, d.`killed_by`, d.`is_player`, d.`time` FROM `player_deaths` d
		JOIN `players` p ON p.`id` = d.`player_id` WHERE p.`group_id` = 1 ORDER BY d.`time` DESC LIMIT 5")->fetchAll();
	$fi['novos'] = $db->query("SELECT `name`, `level`, `vocation` FROM `players` WHERE `group_id` = 1 AND `name` NOT LIKE '% Sample'
		AND `deletion` = 0 ORDER BY `id` DESC LIMIT 5")->fetchAll();
} catch (Throwable $e) {
}
// monstro e boss do dia (data/scripts/sistemas/boosted.lua grava em folgaot_boosted)
$fiBoost = null;
try {
	$q = $db->query("SELECT `monstro`, `boss` FROM `folgaot_boosted` WHERE `id` = 1");
	$fiBoost = $q ? $q->fetch() : null;
} catch (Throwable $e) {
}
$fiEventos = [];
try {
	$q = $db->query("SELECT `quando`, `texto`, `hoje` FROM `folgaot_eventos` ORDER BY `ordem` LIMIT 6");
	$fiEventos = $q ? $q->fetchAll() : [];
} catch (Throwable $e) {
}
$fiImg = fn($n) => BASE_URL . 'images/monstros/' . trim(preg_replace('/[^a-z0-9]+/', '_', strtolower($n)), '_') . '.png';
$fiCfg = [];
if (is_file(SYSTEM . 'pages/folgaot_config.php')) {
	require_once SYSTEM . 'pages/folgaot_config.php';
	$fiCfg = folgaConfigLua();
}
$fiX = fn($v) => 'x' . rtrim(rtrim(number_format((float)$v, 2, ',', ''), '0'), ',');
$fiExpIni = $fiCfg['stages'][0]['mult'] ?? ($fiCfg['rateExp'] ?? null);
$fiExpFim = !empty($fiCfg['stages']) ? end($fiCfg['stages'])['mult'] : $fiExpIni;
$fiVoc = config('vocations') ?? [];
$fiQuando = function (int $t): string {
	$d = time() - $t;
	if ($d < 3600) return 'há ' . max(1, (int)floor($d / 60)) . ' min';
	if ($d < 86400) return 'há ' . (int)floor($d / 3600) . ' h';
	return 'há ' . (int)floor($d / 86400) . ' dia' . ($d >= 172800 ? 's' : '');
};
$fiSistemas = [
	['☸', 'Wheel of Destiny', 'A roda de talentos do Tibia atual, com gemas, revelações e magias melhoradas.', 'personagem'],
	['📋', 'Task Board', 'Tarefa do dia, tarefas da semana, talismã e soulseals, na janela oficial.', 'caca'],
	['🎯', 'Prey e Hunting Tasks', 'Bônus de experiência, dano e loot nos monstros que você escolher.', 'caca'],
	['🜂', 'Soul Pit', 'Vença a alma de uma criatura e ganhe experiência extra contra ela para sempre.', 'personagem'],
	['🔥', 'Forja e Imbuements', 'Encante e melhore os seus itens como no Tibia de hoje.', 'itens'],
	['📊', 'Analytics e Quick Loot', 'Lucro por hora, dano e cura na janela oficial; loot com Alt+Q.', 'caca'],
	['🛡', 'Guerras de guild', 'Declare guerra, mate sem caveira e acompanhe o placar no jogo e no site.', 'pvp'],
	['🤖', 'Assistente', 'Cavebot, cura e rotação de magias já no cliente: sem programa de fora.', 'conta'],
];
?>
<section class="fo-ini-hero">
	<div class="fo-ini-hero-texto">
		<h1>Bem-vindo ao FolgaOt</h1>
		<p>O Tibia de hoje no 8.60: o mapa atual, os monstros, as quests e os sistemas novos, com cliente próprio e experiência rápida no começo.</p>
		<div class="fo-ini-botoes">
			<a class="fo-botao fo-botao-vermelho" href="<?php echo getLink('account/create'); ?>">Criar conta grátis</a>
			<a class="fo-botao fo-botao-dourado" href="<?php echo getLink('baixar'); ?>">Baixar para Windows</a>
			<a class="fo-botao fo-botao-dourado" href="<?php echo getLink('baixar'); ?>#android">&#128241; Baixar para Android</a>
		</div>
	</div>
	<div class="fo-ini-status">
		<?php if ($fi['online']) { ?>
			<div class="fo-ini-status-on">&#9679; Servidor online</div>
			<div class="fo-ini-numero"><?php echo $fi['jogadores']; ?></div>
			<div class="fo-ini-rot">jogando agora</div>
		<?php } else { ?>
			<div class="fo-ini-status-off">&#9679; Servidor offline</div>
			<div class="fo-ini-rot">Volta já: acompanhe nas notícias.</div>
		<?php } ?>
		<div class="fo-ini-mini">
			<span><b><?php echo number_format($fi['personagens'], 0, ',', '.'); ?></b> personagens</span>
			<span>recorde <b><?php echo $fi['recorde']; ?></b> online</span>
		</div>
	</div>
</section>

<section class="fo-ini-passos">
	<a href="<?php echo getLink('account/create'); ?>"><span>1</span><b>Crie a conta</b><small>e confirme o email</small></a>
	<a href="<?php echo getLink('baixar'); ?>"><span>2</span><b>Baixe o cliente</b><small>já vem configurado</small></a>
	<a href="<?php echo getLink('comandos'); ?>"><span>3</span><b>Entre e jogue</b><small>veja os comandos</small></a>
</section>

<?php if ($fiExpIni !== null) { ?>
<section class="fo-ini-rates">
	<div><small>Experiência</small><b><?php echo $fiX($fiExpIni); ?> → <?php echo $fiX($fiExpFim); ?></b></div>
	<div><small>Skills</small><b><?php echo $fiX($fiCfg['rateSkill']); ?></b></div>
	<div><small>Magic level</small><b><?php echo $fiX($fiCfg['rateMagic']); ?></b></div>
	<div><small>Loot</small><b><?php echo $fiX($fiCfg['rateLoot']); ?></b></div>
	<a href="<?php echo getLink('ots-info'); ?>">todas as informações »</a>
</section>
<?php } ?>

<?php if ($fiBoost && ($fiBoost['monstro'] !== '' || $fiBoost['boss'] !== '')) { ?>
<section class="fo-ini-boost">
	<?php if ($fiBoost['monstro'] !== '') { ?>
	<a href="<?php echo getLink('monstros'); ?>" class="fo-ini-boost-card">
		<img src="<?php echo $fiImg($fiBoost['monstro']); ?>" alt="" onerror="this.style.visibility='hidden'" />
		<div><small>Monstro do dia</small><b><?php echo htmlspecialchars($fiBoost['monstro']); ?></b><span>dobro de experiência e de loot</span></div>
	</a>
	<?php } ?>
	<?php if ($fiBoost['boss'] !== '') { ?>
	<a href="<?php echo getLink('monstros'); ?>" class="fo-ini-boost-card fo-ini-boost-boss">
		<img src="<?php echo $fiImg($fiBoost['boss']); ?>" alt="" onerror="this.style.visibility='hidden'" />
		<div><small>Boss do dia</small><b><?php echo htmlspecialchars($fiBoost['boss']); ?></b><span>recompensa extra para quem ajudar</span></div>
	</a>
	<?php } ?>
</section>
<?php } ?>

<?php if ($fiEventos) { ?>
<section class="fo-ini-bloco fo-ini-eventos">
	<h2>Próximos eventos</h2>
	<?php foreach ($fiEventos as $ev) { ?>
		<p class="<?php echo $ev['hoje'] ? 'hoje' : ''; ?>"><b><?php echo htmlspecialchars(ucfirst(strtr($ev['quando'], ['sabado' => 'sábado', 'terca' => 'terça']))); ?></b>
			<span><?php echo htmlspecialchars(strtr($ev['texto'], ['Invasao' => 'Invasão', 'Dragoes' => 'Dragões', 'Demonios' => 'Demônios', 'experiencia' => 'experiência', 'Terca' => 'Terça', 'Sabado' => 'Sábado', 'sabado' => 'sábado'])); ?></span></p>
	<?php } ?>
	<small class="fo-ini-vazio">Horário de Brasília · no jogo: !eventos</small>
</section>
<?php } ?>

<section class="fo-ini-colunas">
	<div class="fo-ini-bloco">
		<h2>Últimas mortes</h2>
		<?php if (empty($fi['mortes'])) { ?><p class="fo-ini-vazio">Ninguém morreu ainda. Por enquanto.</p><?php } ?>
		<?php foreach ($fi['mortes'] as $m) { ?>
			<p><a href="<?php echo getLink('characters/' . urlencode($m['name'])); ?>"><?php echo htmlspecialchars($m['name']); ?></a>
				<span>morreu no level <?php echo (int)$m['level']; ?> para <?php echo htmlspecialchars($m['killed_by'] === 'field item' ? 'fogo/campo' : $m['killed_by']); ?></span>
				<small><?php echo $fiQuando((int)$m['time']); ?></small></p>
		<?php } ?>
		<a class="fo-ini-mais" href="<?php echo getLink('last-kills'); ?>">ver todas »</a>
	</div>
	<div class="fo-ini-bloco">
		<h2>Novos aventureiros</h2>
		<?php if (empty($fi['novos'])) { ?><p class="fo-ini-vazio">Seja o primeiro!</p><?php } ?>
		<?php foreach ($fi['novos'] as $n) { ?>
			<p><a href="<?php echo getLink('characters/' . urlencode($n['name'])); ?>"><?php echo htmlspecialchars($n['name']); ?></a>
				<span>level <?php echo (int)$n['level']; ?> · <?php echo htmlspecialchars($fiVoc[$n['vocation']] ?? ''); ?></span></p>
		<?php } ?>
		<a class="fo-ini-mais" href="<?php echo getLink('highscores'); ?>">ver o ranking »</a>
	</div>
</section>

<section>
	<h2>Só no FolgaOt <a class="fo-ini-mais" href="<?php echo getLink('sistemas'); ?>">todos os sistemas »</a></h2>
	<div class="fo-ini-sistemas">
		<?php foreach ($fiSistemas as $s) { ?>
			<a href="<?php echo getLink('sistemas') . '#' . $s[3]; ?>"><span><?php echo $s[0]; ?></span><b><?php echo $s[1]; ?></b><small><?php echo $s[2]; ?></small></a>
		<?php } ?>
	</div>
</section>

<h2 class="fo-ini-titulo-noticias">Notícias</h2>
