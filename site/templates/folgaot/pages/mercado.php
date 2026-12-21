<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Mercado';

// Ofertas do Mercado do jogo (tabela mercado_ot, data/scripts/sistemas/mercado.lua). Aqui so se consulta: comprar e
// vender e no jogo. Nomes e imagens dos itens: tools/gerar_imagens_site.py (o instalar-site.sh poe em /folgaot-itens).
if (!function_exists('fo_h')) {
	function fo_h($s) { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }
}
$nomes = [];
$arqNomes = BASE . 'folgaot-itens/itens.json';
if (is_file($arqNomes)) {
	$nomes = json_decode(file_get_contents($arqNomes), true) ?: [];
}
$busca = trim((string)($_GET['busca'] ?? ''));
$ordem = (string)($_GET['ordem'] ?? 'barato');
$ofertas = [];
try {
	$ofertas = $db->query('SELECT `id`, `nome_vendedor`, `item`, `quantidade`, `preco`, `criado` FROM `mercado_ot`
		ORDER BY ' . ($ordem === 'novo' ? '`id` DESC' : ($ordem === 'caro' ? '`preco` DESC' : '`preco` ASC')) . ' LIMIT 2000')->fetchAll(PDO::FETCH_ASSOC);
} catch (Throwable $e) {
	$ofertas = []; // tabela ainda nao criada (o servidor cria no primeiro uso do mercado)
}
$lista = [];
foreach ($ofertas as $o) {
	$nome = $nomes[(string)$o['item']] ?? ('item ' . (int)$o['item']);
	if ($busca === '' || stripos($nome, $busca) !== false || stripos($o['nome_vendedor'], $busca) !== false) {
		$o['nome'] = $nome;
		$lista[] = $o;
	}
}
if ($ordem === 'nome') {
	usort($lista, function ($a, $b) { return strcasecmp($a['nome'], $b['nome']); });
}
$lista = array_slice($lista, 0, 300);
?>
<div class="fo-hero">
	<h1>Mercado</h1>
	<p>O que os jogadores estão vendendo agora no Mercado do FolgaOt. Para comprar ou vender, entre no jogo numa zona de
	proteção (templo ou depot) e abra o <b>Mercado</b> (botão no cliente FolgaOt ou <code>!mercado</code>).
	O vendedor recebe no banco, mesmo desligado.</p>
</div>

<form method="get" action="<?php echo getLink('mercado'); ?>" class="fo-best-filtros">
	<input type="text" name="busca" value="<?php echo fo_h($busca); ?>" placeholder="Buscar item ou vendedor (ex.: boots of haste)..." />
	<select name="ordem" onchange="this.form.submit()">
		<?php foreach (['barato' => 'menor preço', 'caro' => 'maior preço', 'novo' => 'mais novas', 'nome' => 'nome do item'] as $k => $v) { ?>
		<option value="<?php echo $k; ?>"<?php echo $k === $ordem ? ' selected' : ''; ?>>Ordem: <?php echo $v; ?></option>
		<?php } ?>
	</select>
	<button type="submit" class="fo-botao fo-botao-dourado">Buscar</button>
</form>
<p class="fo-best-total"><?php echo count($lista); ?> oferta(s)<?php echo $busca !== '' ? ' para "' . fo_h($busca) . '"' : ''; ?>.</p>

<div class="fo-merc-lista">
	<?php foreach ($lista as $o) { ?>
	<div class="fo-merc-item">
		<div class="fo-merc-img"><img src="<?php echo BASE_URL; ?>images/items/<?php echo (int)$o['item']; ?>.png" alt="" loading="lazy" onerror="this.style.visibility='hidden'" /></div>
		<div class="fo-merc-info">
			<div class="fo-merc-nome"><?php echo fo_h($o['nome']); ?></div>
			<div class="fo-merc-sub"><?php echo number_format((int)$o['quantidade'], 0, ',', '.'); ?>x &middot; <?php echo fo_h($o['nome_vendedor']); ?></div>
		</div>
		<div class="fo-merc-preco"><?php echo number_format((int)$o['preco'], 0, ',', '.'); ?><small>gold cada</small></div>
	</div>
	<?php } ?>
	<?php if (!$lista) { echo '<p class="fo-merc-vazio">Nenhuma oferta' . ($busca !== '' ? ' com esse nome' : ' no momento') . '.</p>'; } ?>
</div>

<style>
.fo-merc-lista { display: grid; grid-template-columns: repeat(auto-fill, minmax(260px, 1fr)); gap: 8px; margin: 8px 0; }
.fo-merc-item { display: flex; align-items: center; gap: 10px; padding: 8px 10px; border-radius: 8px;
	background: rgba(0, 0, 0, .25); border: 1px solid rgba(214, 170, 90, .25); }
.fo-merc-img { width: 40px; height: 40px; flex: none; display: flex; align-items: center; justify-content: center;
	background: rgba(0, 0, 0, .3); border-radius: 6px; }
.fo-merc-img img { max-width: 32px; max-height: 32px; image-rendering: pixelated; }
.fo-merc-info { min-width: 0; flex: 1; }
.fo-merc-nome { font-weight: bold; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.fo-merc-sub { font-size: 12px; opacity: .8; }
.fo-merc-preco { text-align: right; white-space: nowrap; font-weight: bold; color: #e8c46a; }
.fo-merc-preco small { display: block; font-weight: normal; font-size: 11px; opacity: .8; color: inherit; }
.fo-merc-vazio { opacity: .8; padding: 12px 0; }
</style>
