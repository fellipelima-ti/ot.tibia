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
