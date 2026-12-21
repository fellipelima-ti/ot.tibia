<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Regras';
$regras = [
	'Respeite os outros jogadores. Ofensas, racismo e assédio dão banimento.',
	'Bot: só é permitido o Assistente que já vem no cliente FolgaOt (botão Assistente ou Ctrl+J). Programas externos de bot, macro ou trapaça (MageBot, ElfBot, NeoBot, vBot e parecidos) são proibidos.',
	'Proibido usar bugs. Achou um? Avise a equipe.',
	'Nomes ofensivos ou que imitem a equipe (GM, God, Admin) serão trocados ou banidos.',
	'Vender personagens ou itens por dinheiro real fora do jogo é proibido.',
	'Nunca passe sua senha para ninguém. A equipe nunca pede a sua senha.',
	'Decisões da equipe devem ser respeitadas. Reclamações devem ser feitas com educação.',
];
?>
<div class="fo-hero"><h1>Regras do FolgaOt</h1><p>Jogando aqui, você concorda com estas regras.</p></div>
<table class="fo-tabela">
	<tr><th style="width:40px">#</th><th>Regra</th></tr>
	<?php foreach ($regras as $i => $r) { ?>
	<tr><td><?php echo $i + 1; ?></td><td><?php echo $r; ?></td></tr>
	<?php } ?>
</table>
