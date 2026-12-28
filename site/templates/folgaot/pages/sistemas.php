<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Sistemas do FolgaOt';

// Cada sistema: [icone, nome, descricao, como usar]. Ao mudar um sistema no servidor (data/scripts/sistemas), atualize aqui.
$link = fn($pagina, $texto) => '<a href="' . getLink($pagina) . '">' . $texto . '</a>';
$categorias = [
	'personagem' => ['Personagem', [
		['☸', 'Wheel of Destiny', 'Do level 51 em diante (promovido), 1 ponto por level nas 36 fatias da roda: vida, mana, skills, roubo de vida e mana. Com 250, 500 e 1.000 pontos num domínio vêm as revelações e as magias melhoradas (menos recarga, mais dano), e cada vocação ganha seus especiais. Gemas no Gem Atelier.', 'janela Wheel no cliente · !roda'],
		['✝', '8 bênçãos', 'As bênçãos do Tibia atual, com Heart e Blood of the Mountain. Cada bênção protetora tira 8% da perda de experiência e, a partir de 5, você não perde itens. A janela mostra quanto você perde e o histórico.', 'botão de bênçãos do inventário · NPCs e Store'],
		['🜂', 'Animus Mastery', 'Vença o Soul Pit de uma criatura para dominar a alma dela: +10% de experiência contra ela e +0,1% de experiência geral por domínio (até +4%).', '!animus · Bestiário do cliente'],
		['🐎', 'Montarias e outfits', 'As 236 montarias e os outfits do Tibia atual, ganhos nas quests ou na Store.', 'Ctrl+R · !montarias'],
	]],
	'caca' => ['Caça', [
		['🎯', 'Prey', 'Escolha monstros para ganhar bônus de dano, defesa, experiência ou loot contra eles. Coringas trocam a lista de graça.', 'janela Prey · !prey'],
		['📋', 'Task Board', 'A tarefa do dia (Bounty): 3 monstros por dificuldade, com raridade prata e ouro, prêmio de experiência, pontos e talismã (dano, roubo de vida, loot e bestiário em dobro contra o monstro da tarefa). As tarefas da semana: 6 de matar e 6 de entregar itens, com multiplicador. Lista de monstros preferidos e soulseals.', 'botão Task Hunt no cliente · !soulseal'],
		['✔', 'Hunting Tasks, tasks e missão do dia', 'Tarefas de caça com pontos e loja; tasks por level com experiência, gold e FolgaCoins; e uma missão nova por dia, com coringa de prey e FOC por 7 dias seguidos.', '!tarefa · !task · !missao'],
		['📖', 'Bestiário e Charms', 'Cada monstro que você mata conta. Completou? Pontos de charm para pôr um charm no monstro: dano elemental, esquiva ou devolver o dano.', 'Cyclopedia no cliente · !bestiario · !charm'],
		['☠', 'Bosstiary e Reward Chest', 'Cada boss tem três níveis e dá pontos de boss. Os bosses do Tibia atual dão loot para cada jogador que ajudou, conforme o dano.', '!bosstiary'],
		['⭐', 'Monstro e boss do dia', 'Todo dia um monstro com o dobro de experiência e de loot, e um boss com recompensa extra.', '!boosted · página inicial'],
		['📊', 'Analytics', 'O Hunting Analyser oficial: experiência por hora, loot, suprimentos, lucro, dano, cura e o que caiu de valioso.', 'botão Analytics no cliente'],
		['🎒', 'Quick Loot, LootFOC e autoloot', 'Botão direito no corpo > Loot corpse ou Alt+Q para pegar tudo em volta, com listas de itens aceitos ou ignorados. A LootFOC é uma bolsa que não pesa, com 1.017 espaços. Para VIP, o autoloot pega sozinho.', 'janela Quick Loot · !autoloot · !lootfoc'],
	]],
	'itens' => ['Itens', [
		['✨', 'Imbuements', 'Dano elemental, roubo de vida e mana, crítico, proteções, skills e velocidade nos seus itens, com o imbuing shrine.', 'use o shrine · !imbuir'],
		['⚒', 'Exaltation Forge', 'Junte dois itens iguais para subir o tier. Armas ganham Onslaught (golpes mais fortes) e armaduras, Ruse (desviar).', 'janela da Forja · !forja'],
		['⚖', 'Mercado', 'Venda e compre de outros jogadores, mesmo com o vendedor desligado.', 'janela no depot · ' . $link('mercado', 'ofertas no site')],
		['💰', 'Mercador de Loot e Supply Stash', 'Um Mercador de Loot perto do templo de cada cidade compra todo o loot de uma vez. O Supply Stash guarda poções, runas e produtos de criatura sem limite.', 'NPC Mercador de Loot · !stash'],
		['🏋', 'Treino', 'Exercise weapons para treinar skills e magic level num exercise dummy da casa ou dos treinadores, sem parar.', 'NPCs e Store (categoria Treino)'],
	]],
	'mundo' => ['Mundo e eventos', [
		['🗺', 'Mapa do Tibia atual', 'O mundo inteiro do Tibia de hoje: as cidades, as hunts, os monstros, os NPCs e as quests de cada lugar, inclusive a Soul War e o Soul Pit.', ''],
		['📅', 'Calendário de eventos', 'Sábado e domingo +50% de experiência, terça skills em dobro, quarta loot em dobro. Todo dia às 15h e às 21h uma cidade é invadida, em 4 ondas e com um chefe no fim.', '!eventos · página inicial'],
		['⚔', 'Raids e chefes raros', 'As raids do Tibia atual e 27 chefes raros que aparecem nas hunts de tempos em tempos.', 'fique de olho nos avisos do servidor'],
		['🏠', 'Casas e hirelings', 'Decore a casa com os móveis do Tibia atual. Hirelings (banqueiro, cozinheiro, comerciante) moram nela. Bonecos de treino, caixa de correio e shrines funcionam de verdade.', '!hireling · Store (Casa)'],
	]],
	'pvp' => ['PvP e guilds', [
		['🛡', 'Guerras de guild', 'O líder declara guerra com limite de frags; as duas guilds se matam sem caveira, com placar no jogo. Vence quem chegar ao limite.', '!guerra · ' . $link('guerras', 'Guerras e PvP')],
		['🏆', 'Rankings', 'Ranking de level, skills, bestiário, bosses, guilds e frags, no site e na janela Highscores do cliente.', $link('rankings', 'Rankings') . ' · Highscores no cliente'],
	]],
	'conta' => ['Conta, VIP e ajuda', [
		['👑', 'VIP', '+30% de experiência de monstros, barco e tapete grátis, autoloot e recompensa VIP diária.', '!vip'],
		['💎', 'FolgaCoins e Store', 'A moeda do FolgaOt vale para todos os personagens da conta. Na Store: VIP, LootFOC, poções, runas, treino, outfits, montarias e itens de casa.', 'botão Store · !coins'],
		['🎁', 'Recompensa diária', 'Entre todo dia: o prêmio cresce a cada dia seguido (gold, poções, +50% de experiência, exalted core).', 'janela Recompensa diária · !diario'],
		['🤖', 'Assistente', 'O único bot permitido: cura, rotação de magias, suporte, equipamento e cavebot que caça e explora sozinho.', 'botão Assistente · Ctrl+J'],
		['🎫', 'Suporte', 'Abra um chamado com a equipe pelo jogo ou pelo site.', '!ticket · ' . $link('suporte', 'Suporte')],
	]],
];
?>
<div class="fo-hero">
	<h1>Sistemas do FolgaOt</h1>
	<p>O Tibia atual no protocolo 8.60: o mapa, os monstros, as magias, as quests e as janelas do Tibia de hoje, ligadas ao nosso servidor.</p>
</div>

<nav class="fo-sis-indice">
	<?php foreach ($categorias as $id => $c) { ?>
		<a href="#<?php echo $id; ?>"><?php echo $c[0]; ?> <small><?php echo count($c[1]); ?></small></a>
	<?php } ?>
	<a href="<?php echo getLink('comandos'); ?>">Comandos »</a>
</nav>

<?php foreach ($categorias as $id => $c) { ?>
<h2 class="fo-sis-titulo" id="<?php echo $id; ?>"><?php echo $c[0]; ?></h2>
<div class="fo-cards">
	<?php foreach ($c[1] as $s) { ?>
	<div class="fo-card fo-sis-card">
		<h3><span class="fo-sis-icone"><?php echo $s[0]; ?></span> <?php echo $s[1]; ?></h3>
		<p><?php echo $s[2]; ?></p>
		<?php if ($s[3] !== '') { ?><div class="fo-sis-uso"><?php echo $s[3]; ?></div><?php } ?>
	</div>
	<?php } ?>
</div>
<?php } ?>
