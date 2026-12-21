<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Monstros';

// Monstros do FolgaOt: dados de tools/extrair_site.lua (os monstros do Canary) e imagens de tools/gerar_imagens_site.py,
// gerados pelo instalar-site.sh em /folgaot-dados/site.json, /images/monstros e /images/items.
$arq = BASE . 'folgaot-dados/site.json';
$versao = is_file($arq) ? filemtime($arq) : 0;
?>
<div class="fo-hero">
	<h1>Monstros</h1>
	<p>Todos os monstros do FolgaOt: vida, experiência, onde encontrar, fraquezas e o loot de cada um.
	No jogo, o Bestiário (Cyclopedia) mostra o seu progresso com cada monstro.</p>
</div>
<?php if (!$versao) { ?>
	<div class="fo-aviso">A lista de monstros ainda não foi gerada. Rode <code>./instalar-site.sh</code> no servidor.</div>
<?php return; } ?>

<div class="fo-best-filtros">
	<input type="text" id="mo-busca" placeholder="Buscar monstro (ex.: dragon lord)..." />
	<select id="mo-classe"><option value="">Todas as classes</option></select>
	<select id="mo-tipo">
		<option value="">Monstros e bosses</option>
		<option value="m">Só monstros</option>
		<option value="b">Só bosses</option>
	</select>
	<select id="mo-ordem">
		<option value="nome">Ordem: nome</option>
		<option value="exp">Ordem: mais experiência</option>
		<option value="vida">Ordem: mais vida</option>
	</select>
</div>
<p class="fo-best-total" id="mo-total"></p>
<div class="mo-grade" id="mo-lista"></div>
<p class="fo-best-mais"><button type="button" id="mo-mais" class="fo-botao fo-botao-dourado">Mostrar mais</button></p>

<div class="mo-detalhe" id="mo-detalhe" hidden>
	<div class="mo-caixa">
		<button type="button" class="mo-fechar" id="mo-fechar">&times;</button>
		<div id="mo-conteudo"></div>
	</div>
</div>

<style>
.mo-grade { display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: 8px; margin: 8px 0; }
.mo-card { cursor: pointer; text-align: center; padding: 8px 6px; border-radius: 8px; background: rgba(0, 0, 0, .25);
	border: 1px solid rgba(214, 170, 90, .25); }
.mo-card:hover { border-color: rgba(214, 170, 90, .7); }
.mo-card img { width: 64px; height: 64px; object-fit: contain; image-rendering: pixelated; }
.mo-card .mo-nome { font-weight: bold; font-size: 13px; }
.mo-card .mo-sub { font-size: 11px; opacity: .8; }
.mo-boss { color: #ff8a6a; font-size: 11px; font-weight: bold; }
.mo-detalhe { position: fixed; inset: 0; background: rgba(0, 0, 0, .7); z-index: 50; display: flex; align-items: center;
	justify-content: center; padding: 16px; }
.mo-detalhe[hidden] { display: none; }
.mo-caixa { position: relative; max-width: 720px; width: 100%; max-height: 90vh; overflow: auto; background: #1b1412;
	border: 1px solid rgba(214, 170, 90, .5); border-radius: 10px; padding: 16px; }
.mo-fechar { position: absolute; right: 10px; top: 6px; background: none; border: 0; color: #e8dccb; font-size: 26px; cursor: pointer; }
.mo-topo { display: flex; gap: 14px; align-items: center; }
.mo-topo img { width: 96px; height: 96px; object-fit: contain; image-rendering: pixelated; }
.mo-dados { display: grid; grid-template-columns: repeat(auto-fill, minmax(140px, 1fr)); gap: 6px; margin: 10px 0; }
.mo-dados div { background: rgba(0, 0, 0, .25); border-radius: 6px; padding: 6px 8px; font-size: 13px; }
.mo-el span { display: inline-block; margin: 2px 6px 2px 0; padding: 2px 6px; border-radius: 4px; background: rgba(0, 0, 0, .3); font-size: 12px; }
.mo-loot { display: grid; grid-template-columns: repeat(auto-fill, minmax(200px, 1fr)); gap: 4px; }
.mo-loot div { display: flex; align-items: center; gap: 6px; font-size: 12px; background: rgba(0, 0, 0, .2); border-radius: 4px; padding: 2px 6px; }
.mo-loot img { width: 32px; height: 32px; image-rendering: pixelated; }
</style>

<script>
(function () {
	var BASE = <?php echo json_encode(BASE_URL); ?>;
	var V = <?php echo (int)$versao; ?>;
	var porPagina = 60, mostrando = porPagina, todos = [], itemPorNome = {}, nomePorId = {};
	function esc(s) { return String(s).replace(/[&<>"]/g, function (c) { return {'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;'}[c]; }); }
	function arquivo(n) { return n.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, ''); }
	function num(n) { return Number(n || 0).toLocaleString('pt-BR'); }
	function el(id) { return document.getElementById(id); }

	function filtrados() {
		var b = el('mo-busca').value.toLowerCase().trim(), c = el('mo-classe').value, t = el('mo-tipo').value, o = el('mo-ordem').value;
		var l = todos.filter(function (m) {
			return (!b || m.nome.toLowerCase().indexOf(b) >= 0) && (!c || m.classe === c) && (!t || (t === 'b') === !!m.boss);
		});
		l.sort(function (x, y) {
			if (o === 'exp') return y.exp - x.exp;
			if (o === 'vida') return y.vida - x.vida;
			return x.nome.localeCompare(y.nome);
		});
		return l;
	}

	function desenhar() {
		var l = filtrados();
		el('mo-total').textContent = num(l.length) + ' monstro(s).';
		el('mo-lista').innerHTML = l.slice(0, mostrando).map(function (m, i) {
			return '<div class="mo-card" data-n="' + esc(m.nome) + '"><img loading="lazy" src="' + BASE + 'images/monstros/' + arquivo(m.nome) +
				'.png?v=' + V + '" alt="" onerror="this.style.visibility=\'hidden\'" /><div class="mo-nome">' + esc(m.nome) + '</div>' +
				'<div class="mo-sub">' + num(m.exp) + ' exp &middot; ' + num(m.vida) + ' vida</div>' + (m.boss ? '<div class="mo-boss">BOSS</div>' : '') + '</div>';
		}).join('');
		el('mo-mais').style.display = l.length > mostrando ? '' : 'none';
	}

	function chance(c) {
		var p = c / 1000;
		return (p >= 1 ? p.toFixed(p >= 10 ? 0 : 1) : p.toFixed(2)).replace('.', ',') + '%';
	}

	function abrir(nome) {
		var m = todos.filter(function (x) { return x.nome === nome; })[0];
		if (!m) return;
		var el2 = (m.elementos || []).map(function (e) {
			return '<span style="color:' + (e[1] > 0 ? '#ff9a8a' : '#8ad08a') + '">' + esc(e[0]) + ' ' + (e[1] > 0 ? '+' : '') + e[1] + '%</span>';
		}).join('') || '<span>sem fraquezas nem resistências</span>';
		var loot = (m.loot || []).slice().sort(function (a, b) { return b[2] - a[2]; }).map(function (l) {
			var id = l[1] || itemPorNome[(l[0] || '').toLowerCase()] || 0;
			var nomeItem = l[0] || nomePorId[id] || ('item ' + id);
			return '<div>' + (id ? '<img loading="lazy" src="' + BASE + 'images/items/' + id + '.png" alt="" />' : '') +
				'<span>' + (l[3] > 1 ? '1-' + l[3] + ' ' : '') + esc(nomeItem) + ' <small>(' + chance(l[2]) + ')</small></span></div>';
		}).join('') || '<p>Sem loot.</p>';
		el('mo-conteudo').innerHTML = '<div class="mo-topo"><img src="' + BASE + 'images/monstros/' + arquivo(m.nome) + '.png?v=' + V +
			'" alt="" onerror="this.style.visibility=\'hidden\'" /><div><h2 style="margin:0">' + esc(m.nome) + '</h2>' +
			(m.boss ? '<div class="mo-boss">BOSS</div>' : '') + (m.classe ? '<div>' + esc(m.classe) + (m.estrelas ? ' &middot; ' + '&#9733;'.repeat(m.estrelas) : '') + '</div>' : '') + '</div></div>' +
			'<div class="mo-dados"><div>Vida: <b>' + num(m.vida) + '</b></div><div>Experiência: <b>' + num(m.exp) + '</b></div>' +
			'<div>Velocidade: <b>' + num(m.vel) + '</b></div><div>Armadura: <b>' + num(m.armadura) + '</b></div>' +
			(m.mortes ? '<div>Bestiário: <b>' + num(m.mortes) + '</b> mortes</div>' : '') + '</div>' +
			'<h3>Dano que recebe</h3><div class="mo-el">' + el2 + '</div>' +
			(m.locais ? '<h3>Onde encontrar</h3><p>' + esc(m.locais) + '</p>' : '') +
			'<h3>Loot</h3><div class="mo-loot">' + loot + '</div>';
		el('mo-detalhe').hidden = false;
	}

	el('mo-lista').addEventListener('click', function (ev) {
		var c = ev.target.closest('.mo-card');
		if (c) abrir(c.getAttribute('data-n'));
	});
	el('mo-fechar').onclick = function () { el('mo-detalhe').hidden = true; };
	el('mo-detalhe').addEventListener('click', function (ev) { if (ev.target === el('mo-detalhe')) el('mo-detalhe').hidden = true; });
	el('mo-mais').onclick = function () { mostrando += porPagina; desenhar(); };
	['mo-busca', 'mo-classe', 'mo-tipo', 'mo-ordem'].forEach(function (id) {
		el(id).addEventListener(id === 'mo-busca' ? 'input' : 'change', function () { mostrando = porPagina; desenhar(); });
	});

	Promise.all([
		fetch(BASE + 'folgaot-dados/site.json?v=' + V).then(function (r) { return r.json(); }),
		fetch(BASE + 'folgaot-itens/itens.json?v=' + V).then(function (r) { return r.json(); }).catch(function () { return {}; })
	]).then(function (r) {
		todos = (r[0].monstros || []).filter(function (m) { return m.vida > 0; });
		for (var id in r[1]) { var n = r[1][id].toLowerCase(); nomePorId[id] = r[1][id]; if (!itemPorNome[n]) itemPorNome[n] = +id; }
		var classes = {};
		todos.forEach(function (m) { if (m.classe) classes[m.classe] = 1; });
		Object.keys(classes).sort().forEach(function (c) {
			var o = document.createElement('option'); o.value = c; o.textContent = c; el('mo-classe').appendChild(o);
		});
		desenhar();
	});
})();
</script>
