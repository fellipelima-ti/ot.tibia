<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Magias';
// dados gerados por tools/gerar_magias.py (copiados pelo instalar-site.sh para /folgaot-magias)
$folgaDados = BASE . 'folgaot-magias/dados.js';
$folgaVersao = is_file($folgaDados) ? filemtime($folgaDados) : 0;
?>
<div class="fo-hero">
	<h1>Magias</h1>
	<p>Todas as magias e runas do Tibia atual no FolgaOt, com o ícone do jogo e uma prévia animada de cada uma.
	Clique numa magia para ver ela em ação. No cliente FolgaOt, o Assistente monta a rotação de ataque e a cura com elas (Ctrl+J).</p>
</div>

<?php if (!$folgaVersao): ?>
	<div class="fo-aviso">A lista de magias ainda não foi publicada. Rode <code>./instalar-site.sh</code> no servidor.</div>
<?php else: ?>
<div class="fo-mag-vocs" id="fo-mag-vocs">
	<button type="button" data-v="" class="ativo">Todas</button>
	<button type="button" data-v="knight">Knight</button>
	<button type="button" data-v="paladin">Paladin</button>
	<button type="button" data-v="sorcerer">Sorcerer</button>
	<button type="button" data-v="druid">Druid</button>
	<button type="button" data-v="monk">Monk</button>
</div>
<div class="fo-mag-cats" id="fo-mag-cats">
	<button type="button" data-c="" class="ativo">Tudo</button>
	<button type="button" data-c="ataque">&#9876; Ataque</button>
	<button type="button" data-c="cura">&#10010; Cura</button>
	<button type="button" data-c="suporte">&#10022; Suporte</button>
	<button type="button" data-c="runa">&#9673; Runas</button>
	<button type="button" data-c="conjurar">&#9879; Conjurar</button>
</div>
<div class="fo-best-filtros">
	<input type="text" id="fo-mag-busca" placeholder="Buscar magia ou palavras (ex.: exura, sudden death)..." />
	<select id="fo-mag-ordem">
		<option value="l">Ordem: level</option>
		<option value="n">Ordem: nome</option>
		<option value="m">Ordem: mana</option>
	</select>
</div>
<p class="fo-best-total" id="fo-mag-total"></p>
<div class="fo-mag-lista" id="fo-mag-lista"></div>

<div class="fo-mag-modal" id="fo-mag-modal" hidden>
	<div class="fo-mag-caixa" role="dialog" aria-modal="true">
		<button type="button" class="fo-mag-fechar" id="fo-mag-fechar" aria-label="Fechar">&times;</button>
		<div class="fo-mag-palco" id="fo-mag-palco"></div>
		<div class="fo-mag-detalhes" id="fo-mag-detalhes"></div>
	</div>
</div>

<script src="<?php echo BASE_URL; ?>folgaot-magias/dados.js?v=<?php echo $folgaVersao; ?>"></script>
<script>
(function () {
	var D = window.FOLGA_MAGIAS || [];
	// as runas do Canary vem em minusculas ("great fireball rune"): cada palavra com a primeira maiuscula
	D.forEach(function (m) { m.n = m.n.replace(/(^|[\s-])([a-z])/g, function (x, a, c) { return a + c.toUpperCase(); }); });
	var IMG = '<?php echo BASE_URL; ?>folgaot-magias/img/', V = '?v=<?php echo $folgaVersao; ?>';
	var VOCS = {knight: 'Knight', paladin: 'Paladin', sorcerer: 'Sorcerer', druid: 'Druid', monk: 'Monk', none: 'Sem vocação'};
	var CATS = {ataque: 'Ataque', cura: 'Cura', suporte: 'Suporte', runa: 'Runa', conjurar: 'Conjurar'};
	var ELEM = {fogo: 'Fogo', gelo: 'Gelo', energia: 'Energia', terra: 'Terra', sagrado: 'Sagrado', morte: 'Morte',
		fisico: 'Físico', cura: 'Cura', vida: 'Roubo de vida', mana: 'Mana', agua: 'Água'};
	var lista = document.getElementById('fo-mag-lista'), total = document.getElementById('fo-mag-total');
	var busca = document.getElementById('fo-mag-busca'), ordem = document.getElementById('fo-mag-ordem');
	var modal = document.getElementById('fo-mag-modal'), palco = document.getElementById('fo-mag-palco');
	var detalhes = document.getElementById('fo-mag-detalhes');
	var voc = '', cat = '';

	function esc(t) { return String(t).replace(/[&<>"]/g, function (c) { return {'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;'}[c]; }); }
	function fmt(n) { return Number(n).toLocaleString('pt-BR'); }

	function cartao(m, i) {
		return '<button type="button" class="fo-mag-card' + (m.x ? ' fo-mag-ex' : '') + '" data-i="' + i + '" style="--atraso:' + Math.min(i, 30) * 25 + 'ms">' +
			'<span class="fo-mag-icone fo-el-' + (m.e || 'nada') + '"><img loading="lazy" src="' + IMG + m.i + '.png' + V + '" alt=""></span>' +
			'<span class="fo-mag-info"><b>' + esc(m.n) + (m.x ? ' <span class="fo-mag-tag">FolgaOt</span>' : '') + '</b>' +
			(m.p ? '<code>' + esc(m.p) + '</code>' : '') +
			'<small>Lv ' + m.l + (m.ml ? ' &middot; ML ' + m.ml : '') + (m.m ? ' &middot; ' + fmt(m.m) + ' mana' : '') +
			' &middot; ' + CATS[m.c] + '</small></span></button>';
	}

	var filtrados = [];
	function filtrar() {
		var q = busca.value.trim().toLowerCase(), o = ordem.value;
		filtrados = D.filter(function (m) {
			if (voc && m.v.indexOf(voc) < 0) return false;
			if (cat && m.c !== cat) return false;
			return !q || m.n.toLowerCase().indexOf(q) >= 0 || m.p.toLowerCase().indexOf(q) >= 0;
		});
		filtrados.sort(function (a, b) {
			if (o === 'n') return a.n.localeCompare(b.n);
			return (a[o] - b[o]) || a.n.localeCompare(b.n);
		});
		lista.innerHTML = filtrados.map(cartao).join('');
		total.textContent = filtrados.length + (filtrados.length === 1 ? ' magia' : ' magias');
		observar();
	}

	// os cartoes aparecem deslizando conforme a pagina desce
	var obs = 'IntersectionObserver' in window ? new IntersectionObserver(function (es) {
		es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add('fo-visivel'); obs.unobserve(e.target); } });
	}, {rootMargin: '0px 0px -30px 0px'}) : null;
	function observar() {
		lista.querySelectorAll('.fo-mag-card').forEach(function (c) { obs ? obs.observe(c) : c.classList.add('fo-visivel'); });
	}

	function linha(rotulo, valor) { return valor === '' || valor == null ? '' : '<tr><th>' + rotulo + '</th><td>' + valor + '</td></tr>'; }
	function abrir(m) {
		var esc2 = Math.max(1, Math.min(2, Math.floor(Math.min(520 / m.w, 420 / m.h))));
		palco.innerHTML = '<div class="fo-mag-carregando">Carregando...</div>';
		var img = new Image();
		img.onload = function () { palco.innerHTML = ''; palco.appendChild(img); };
		img.src = IMG + m.i + '.gif' + V;
		img.width = m.w * esc2; img.height = m.h * esc2; img.alt = m.n;
		detalhes.innerHTML = '<div class="fo-mag-titulo"><span class="fo-mag-icone fo-el-' + (m.e || 'nada') + '"><img src="' + IMG + m.i + '.png' + V + '" alt=""></span><div><h2>' +
			esc(m.n) + '</h2>' + (m.x ? '<span class="fo-mag-tag">Exclusiva FolgaOt</span>' : '') + (m.d ? '<p>' + esc(m.d) + '</p>' : '') + '</div></div>' +
			(m.p ? '<p class="fo-mag-palavras" title="Clique para copiar"><code>' + esc(m.p) + '</code> <small>clique para copiar</small></p>' : '') +
			'<table class="fo-tabela">' +
			linha('Tipo', CATS[m.c]) +
			linha('Elemento', m.e ? '<span class="fo-mag-el fo-el-' + m.e + '">' + ELEM[m.e] + '</span>' : '') +
			linha(m.c === 'runa' ? 'Level para usar' : 'Level', m.l) +
			linha('Magic level', m.ml || '') +
			linha(m.c === 'runa' ? 'Mana para conjurar' : 'Mana', m.m ? fmt(m.m) : '') +
			linha('Alma', m.s || '') +
			linha('Cargas', m.cg || '') +
			linha('Cooldown', m.cd ? String(m.cd).replace('.', ',') + ' s' : '') +
			linha('Vocações', m.v.map(function (v) { return VOCS[v]; }).join(', ')) +
			linha('Premium', m.pr ? 'Sim' : '') +
			'</table>';
		var pal = detalhes.querySelector('.fo-mag-palavras');
		if (pal) pal.addEventListener('click', function () {
			if (navigator.clipboard) navigator.clipboard.writeText(m.p);
			pal.querySelector('small').textContent = 'copiado!';
		});
		modal.hidden = false;
		document.body.classList.add('fo-mag-aberto');
	}
	function fechar() { modal.hidden = true; palco.innerHTML = ''; document.body.classList.remove('fo-mag-aberto'); }

	lista.addEventListener('click', function (e) {
		var c = e.target.closest('.fo-mag-card');
		if (c) abrir(filtrados[+c.dataset.i]);
	});
	// ao passar o mouse, ja baixa a animacao
	lista.addEventListener('mouseover', function (e) {
		var c = e.target.closest('.fo-mag-card');
		if (c && !c.dataset.pre) { c.dataset.pre = 1; (new Image()).src = IMG + filtrados[+c.dataset.i].i + '.gif' + V; }
	});
	document.getElementById('fo-mag-fechar').addEventListener('click', fechar);
	modal.addEventListener('click', function (e) { if (e.target === modal) fechar(); });
	document.addEventListener('keydown', function (e) { if (e.key === 'Escape' && !modal.hidden) fechar(); });

	function grupo(id, attr, set) {
		var el = document.getElementById(id);
		el.addEventListener('click', function (e) {
			var b = e.target.closest('button');
			if (!b) return;
			el.querySelectorAll('button').forEach(function (x) { x.classList.toggle('ativo', x === b); });
			set(b.dataset[attr]);
			filtrar();
		});
	}
	grupo('fo-mag-vocs', 'v', function (v) { voc = v; });
	grupo('fo-mag-cats', 'c', function (c) { cat = c; });
	var t;
	busca.addEventListener('input', function () { clearTimeout(t); t = setTimeout(filtrar, 150); });
	ordem.addEventListener('change', filtrar);
	filtrar();
})();
</script>
<?php endif; ?>
