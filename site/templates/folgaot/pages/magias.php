<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Magias';

// Magias e runas do FolgaOt: dados de tools/extrair_site.lua (as magias do Canary), em /folgaot-dados/site.json.
$arq = BASE . 'folgaot-dados/site.json';
$versao = is_file($arq) ? filemtime($arq) : 0;
?>
<div class="fo-hero">
	<h1>Magias e runas</h1>
	<p>As magias e runas do Tibia atual no FolgaOt, com o level, a mana e a recarga de cada uma.
	No cliente FolgaOt, o Assistente monta a rotação de ataque e a cura com elas (Ctrl+J).</p>
</div>
<?php if (!$versao) { ?>
	<div class="fo-aviso">A lista de magias ainda não foi gerada. Rode <code>./instalar-site.sh</code> no servidor.</div>
<?php return; } ?>

<div class="fo-mag-vocs" id="mg-vocs">
	<button type="button" data-v="" class="ativo">Todas</button>
	<button type="button" data-v="knight">Knight</button>
	<button type="button" data-v="paladin">Paladin</button>
	<button type="button" data-v="sorcerer">Sorcerer</button>
	<button type="button" data-v="druid">Druid</button>
	<button type="button" data-v="monk">Monk</button>
</div>
<div class="fo-best-filtros">
	<input type="text" id="mg-busca" placeholder="Buscar magia ou palavras (ex.: exori)..." />
	<select id="mg-tipo">
		<option value="">Todos os tipos</option>
		<option value="attack">Ataque</option>
		<option value="healing">Cura</option>
		<option value="support">Suporte</option>
		<option value="rune">Runas</option>
	</select>
</div>
<p class="fo-best-total" id="mg-total"></p>
<table class="fo-tabela" id="mg-tabela">
	<thead><tr><th></th><th>Magia</th><th>Palavras</th><th>Level</th><th>Mana</th><th>Recarga</th><th>Vocações</th></tr></thead>
	<tbody></tbody>
</table>

<style>
.fo-mag-vocs { display: flex; flex-wrap: wrap; gap: 6px; margin: 8px 0; }
.fo-mag-vocs button { padding: 6px 12px; border-radius: 6px; border: 1px solid rgba(214, 170, 90, .4); background: rgba(0, 0, 0, .3);
	color: #e8dccb; cursor: pointer; }
.fo-mag-vocs button.ativo { background: rgba(214, 170, 90, .25); color: #ffd98a; }
#mg-tabela img { width: 32px; height: 32px; image-rendering: pixelated; }
#mg-tabela td small { opacity: .75; }
</style>

<script>
(function () {
	var BASE = <?php echo json_encode(BASE_URL); ?>;
	var V = <?php echo (int)$versao; ?>;
	var todas = [], voc = '';
	var GRUPO = {attack: 'ataque', healing: 'cura', support: 'suporte'};
	function esc(s) { return String(s).replace(/[&<>"]/g, function (c) { return {'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;'}[c]; }); }
	function el(id) { return document.getElementById(id); }
	// "knight;true" e "elite knight;true" -> knight
	function vocacoes(m) {
		var v = {};
		(m.vocacoes || []).forEach(function (s) {
			s = String(s).split(';')[0].toLowerCase();
			['knight', 'paladin', 'sorcerer', 'druid', 'monk'].forEach(function (b) { if (s.indexOf(b) >= 0) v[b] = 1; });
		});
		return Object.keys(v);
	}
	function desenhar() {
		var b = el('mg-busca').value.toLowerCase().trim(), t = el('mg-tipo').value;
		var l = todas.filter(function (m) {
			var vs = m._vocs;
			return (!voc || vs.indexOf(voc) >= 0 || (m.tipo === 'rune' && vs.length === 0)) &&
				(!t || (t === 'rune' ? m.tipo === 'rune' : (m.grupo === t && m.tipo !== 'rune'))) &&
				(!b || m.nome.toLowerCase().indexOf(b) >= 0 || m.palavras.toLowerCase().indexOf(b) >= 0);
		});
		l.sort(function (x, y) { return (x.level - y.level) || x.nome.localeCompare(y.nome); });
		el('mg-total').textContent = l.length + ' magia(s) e runa(s).';
		el('mg-tabela').querySelector('tbody').innerHTML = l.map(function (m) {
			var img = m.runa ? '<img loading="lazy" src="' + BASE + 'images/items/' + m.runa + '.png" alt="" />' : '';
			var nome = m.nome.replace(/\b\w/g, function (c) { return c.toUpperCase(); });
			return '<tr><td>' + img + '</td><td><b>' + esc(nome) + '</b><br><small>' + (m.tipo === 'rune' ? 'runa' : (GRUPO[m.grupo] || '-')) +
				(m.premium ? ' &middot; premium' : '') + '</small></td><td>' + (m.palavras ? '<code>' + esc(m.palavras) + '</code>' : '-') + '</td>' +
				'<td>' + m.level + (m.ml ? '<br><small>ML ' + m.ml + '</small>' : '') + '</td><td>' + (m.mana || '-') + '</td>' +
				'<td>' + (m.recarga ? (m.recarga / 1000).toString().replace('.', ',') + ' s' : '-') + '</td>' +
				'<td><small>' + (m._vocs.length ? m._vocs.join(', ') : 'todas') + '</small></td></tr>';
		}).join('');
	}
	el('mg-vocs').addEventListener('click', function (ev) {
		var b = ev.target.closest('button');
		if (!b) return;
		voc = b.getAttribute('data-v');
		el('mg-vocs').querySelectorAll('button').forEach(function (x) { x.classList.toggle('ativo', x === b); });
		desenhar();
	});
	el('mg-busca').addEventListener('input', desenhar);
	el('mg-tipo').addEventListener('change', desenhar);
	fetch(BASE + 'folgaot-dados/site.json?v=' + V).then(function (r) { return r.json(); }).then(function (d) {
		todas = (d.magias || []).map(function (m) { m._vocs = vocacoes(m); return m; });
		desenhar();
	});
})();
</script>
