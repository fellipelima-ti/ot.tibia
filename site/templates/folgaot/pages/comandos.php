<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Comandos';
$grupos = [
	'Sistemas' => [
		['!diario', 'pega a recompensa diária (7 dias seguidos; o prêmio cresce a cada dia)'],
		['!bestiario [monstro]', 'seu bestiário e os pontos de charm (no cliente FolgaOt: Cyclopedia)'],
		['!bosstiary [boss]', 'seu bosstiary e os pontos de boss'],
		['!charm', 'charms: !charm desbloquear &lt;charm&gt;, !charm usar &lt;charm&gt;, &lt;monstro&gt;, !charm tirar &lt;charm&gt;'],
		['!prey', 'seus 3 espaços de prey: !prey lista &lt;espaço&gt;, !prey escolher &lt;espaço&gt; &lt;n&gt;, !prey trocar, !prey bonus'],
		['!imbuir', 'imbuements perto de um imbuing shrine (no cliente FolgaOt: use o shrine)'],
		['!forja', 'Exaltation Forge: !forja fundir &lt;parte&gt;, !forja transferir &lt;parte&gt; (em zona de proteção)'],
		['!mercado', 'Mercado (em zona de proteção): !mercado &lt;item&gt;, vender, comprar, minhas, cancelar'],
	],
	'Caça e tarefas' => [
		['!boosted', 'monstro do dia (dobro de experiência e loot) e boss do dia (recompensa extra)'],
		['!eventos', 'próximos eventos: fim de semana com +50% de experiência, invasões às 15h e às 21h'],
		['!tarefa', 'tarefas de caça: !tarefa escolher &lt;espaço&gt; &lt;n&gt; [grande], !tarefa coletar &lt;espaço&gt;, !tarefa loja'],
		['!task', 'tasks do seu level: !task &lt;nome&gt;, !task diaria, !task cancelar'],
		['!missao', 'missão do dia: !missao coletar, !missao trocar'],
		['!soulseal', 'abre a lista de soulseals: troque soulseals pela soul core de uma criatura (luta no Soul Pit)'],
		['!animus', 'as almas que você dominou no Soul Pit e o bônus de experiência'],
		['Task Board', 'no cliente FolgaOt, botão Task Hunt: tarefa do dia, tarefas da semana e loja'],
	],
	'Loot e itens' => [
		['!autoloot', 'VIP: !autoloot add &lt;item&gt;, remove &lt;item&gt;, gold (moedas para o banco), limpar'],
		['Alt+Q', 'Quick Loot: pega o loot dos corpos em volta (ou botão direito no corpo &gt; Loot corpse)'],
		['!lootfoc', 'a LootFOC: bolsa que não pesa, com 1.017 espaços'],
		['!stash', 'o que você guardou no Supply Stash'],
	],
	'Personagem' => [
		['!roda', 'resumo dos pontos da Wheel of Destiny (!roda zerar, em zona de proteção)'],
	],
	'Conta e casa' => [
		['!vip', 'seu VIP e as vantagens: !vip comprar 30, !vip recompensa'],
		['!coins', 'saldo de FolgaCoins da conta'],
		['!store', 'saldo e como abrir a Store (no cliente FolgaOt: botão Store)'],
		['!hireling', 'seus hirelings: !hireling recolher, !hireling roupa &lt;nome&gt;'],
		['!embrulhar', 'guarda de novo no kit o móvel para onde você está olhando'],
	],
	'Guilds' => [
		['!guerra', 'guerras da guild; o líder usa !guerra declarar &lt;guild&gt;, &lt;frags&gt; · aceitar · recusar · cancelar · render'],
	],
	'Montarias' => [
		['!montar', 'monta ou desmonta (no cliente FolgaOt: Ctrl+R)'],
		['!montarias', 'lista as suas montarias'],
	],
	'Assistente (o bot do FolgaOt)' => [
		['Ctrl+J', 'abre o Assistente: cura, combate com rotação de magias, suporte, equipamento, cavebot e outros'],
		['Montar rotação / Montar cura', 'na aba Combate ou Cura: preenche a lista com as magias da sua vocação e level'],
	],
	'Suporte' => [
		['!ticket &lt;mensagem&gt;', 'abre um chamado com a equipe (ou use a janela Suporte / a página Suporte do site)'],
		['!tickets', 'mostra os seus chamados'],
	],
	'Partes do equipamento' => [
		['cabeca, amuleto, armadura, arma, escudo, pernas, botas, anel', 'os nomes usados em !imbuir e !forja'],
	],
];
?>
<div class="fo-hero"><h1>Comandos</h1><p>Digite no chat do jogo. No cliente FolgaOt, a maioria dos sistemas também tem janela.</p></div>
<?php foreach ($grupos as $nome => $lista) { ?>
<h2><?php echo $nome; ?></h2>
<table class="fo-tabela">
	<tr><th style="width:38%">Comando</th><th>O que faz</th></tr>
	<?php foreach ($lista as $c) { ?>
	<tr><td><code><?php echo $c[0]; ?></code></td><td><?php echo $c[1]; ?></td></tr>
	<?php } ?>
</table>
<?php } ?>
