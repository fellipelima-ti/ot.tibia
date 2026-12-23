<?php
defined('MYAAC') or die('Direct access not allowed!');

// FolgaOt - layout do site
require_once __DIR__ . '/traducao.php';
$menus = get_template_menus();
if (empty($menus) && is_array(config('menus'))) {
	// primeira vez com este tema: cria os menus padrao (menus.php) no banco
	\MyAAC\Plugins::installMenus('folgaot', config('menus'));
	$folgaCache = \MyAAC\Cache\Cache::getInstance();
	if ($folgaCache->enabled() && method_exists($folgaCache, 'delete')) {
		$folgaCache->delete('template_menus_folgaot');
	}
	$menus = get_template_menus();
}

// Top 5 por level (sem GMs e sem os personagens-modelo do site)
$folgaTop = [];
try {
	$q = $db->query("SELECT `name`, `level`, `vocation` FROM `players` WHERE `group_id` = 1 AND `name` NOT LIKE '% Sample' ORDER BY `level` DESC, `experience` DESC LIMIT 5");
	if ($q) {
		foreach ($q->fetchAll() as $r) {
			$folgaTop[] = $r;
		}
	}
} catch (Throwable $e) {
}

$folgaVocacoes = config('vocations') ?? [];
$folgaUri = trim(explode('?', URI)[0] ?? '', '/');
?>
<!DOCTYPE html>
<html lang="pt-br">
<head>
	<?php echo template_place_holder('head_start'); ?>
	<meta name="viewport" content="width=device-width, initial-scale=1" />
	<link rel="apple-touch-icon" href="/apple-touch-icon.png" />
	<link rel="preconnect" href="https://fonts.googleapis.com" />
	<link href="https://fonts.googleapis.com/css2?family=Cinzel:wght@600;800&family=Open+Sans:wght@400;600;700&display=swap" rel="stylesheet" />
	<link rel="stylesheet" href="<?php echo $template_path; ?>/style.css" type="text/css" />
	<script type="text/javascript" src="tools/basic.js"></script>
	<script>
	// abertura animada: so na primeira pagina da visita (e nunca para quem pede menos animacao)
	try {
		if (sessionStorage.getItem('foIntroVisto') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches)) {
			document.documentElement.classList.add('fo-intro-off');
		}
	} catch (e) { document.documentElement.classList.add('fo-intro-off'); }
	</script>
	<?php echo template_place_holder('head_end'); ?>
</head>
<body>
<?php echo template_place_holder('body_start'); ?>

<div id="fo-intro" aria-hidden="true">
	<div class="fo-intro-brilho"></div>
	<div class="fo-intro-brasas"></div>
	<div class="fo-intro-centro">
		<div class="fo-intro-arte" style="background-image:url(<?php echo $template_path; ?>/images/topo.jpg)"></div>
		<div class="fo-intro-frase">Jogue, evolua e faça parte dessa aventura</div>
		<div class="fo-intro-barra"><span></span></div>
		<div class="fo-intro-pular">clique para entrar</div>
	</div>
</div>

<header class="fo-topo">
	<a href="<?php echo getLink('news'); ?>" class="fo-topo-arte" style="background-image:url(<?php echo $template_path; ?>/images/topo.jpg)" aria-label="<?php echo htmlspecialchars($config['lua']['serverName']); ?>"></a>
	<div class="fo-topo-botoes">
		<a class="fo-botao fo-botao-vermelho" href="<?php echo getLink('account/create'); ?>">Criar conta</a>
		<a class="fo-botao fo-botao-dourado" href="<?php echo getLink('baixar'); ?>">Baixar cliente</a>
	</div>
</header>

<nav class="fo-menu">
	<input type="checkbox" id="fo-menu-abrir" class="fo-menu-abrir" />
	<label for="fo-menu-abrir" class="fo-menu-icone">&#9776; Menu</label>
	<ul>
	<?php foreach ($config['menu_categories'] as $id => $cat) {
		if (empty($menus[$id])) {
			continue;
		}
		$ativo = false;
		foreach ($menus[$id] as $link) {
			if ($link['link'] !== '' && $folgaUri !== '' && strpos($folgaUri, trim($link['link'], '/')) === 0) {
				$ativo = true;
			}
		}
		if ($id == MENU_CATEGORY_NEWS && $folgaUri === '') {
			$ativo = true;
		}
		?>
		<li class="<?php echo $ativo ? 'ativo' : ''; ?>">
			<span><?php echo htmlspecialchars($cat['name']); ?></span>
			<div class="fo-submenu">
			<?php foreach ($menus[$id] as $link) { ?>
				<a href="<?php echo $link['link_full']; ?>" <?php echo $link['target_blank']; ?>><?php echo $link['name']; ?></a>
			<?php } ?>
			</div>
		</li>
	<?php } ?>
	</ul>
</nav>

<div class="fo-corpo">
	<aside class="fo-lateral">
		<section class="fo-caixa">
			<h3>Minha conta</h3>
			<?php if ($logged) { ?>
				<p class="fo-ola">Ola, <b><?php echo htmlspecialchars($account_logged->getName() ?: $account_logged->getEmail()); ?></b>!</p>
				<a class="fo-link" href="<?php echo getLink('account/manage'); ?>">Gerenciar conta</a>
				<a class="fo-link" href="<?php echo getLink('account/character/create'); ?>">Criar personagem</a>
				<a class="fo-link" href="<?php echo getLink('account/password'); ?>">Trocar senha</a>
				<a class="fo-link" href="<?php echo getLink('account/logout'); ?>">Sair</a>
			<?php } else { ?>
				<form action="<?php echo getLink('account/manage'); ?>" method="post" class="fo-login">
					<?php echo csrf(true); ?>
					<input type="text" name="account_login" placeholder="Conta" maxlength="30" />
					<input type="password" name="password_login" placeholder="Senha" maxlength="29" />
					<button type="submit" class="fo-botao fo-botao-vermelho">Entrar</button>
				</form>
				<a class="fo-link" href="<?php echo getLink('account/create'); ?>">Criar conta</a>
				<a class="fo-link" href="<?php echo getLink('account/lost'); ?>">Esqueci a senha</a>
			<?php } ?>
		</section>

		<section class="fo-caixa">
			<h3>Servidor</h3>
			<?php if ($status['online']) { ?>
				<p class="fo-status fo-online">&#9679; Online</p>
				<p><b><?php echo (int)$status['players']; ?></b> jogadores online</p>
				<?php if (!empty($status['uptimeReadable'])) { ?><p>Ligado há <?php echo $status['uptimeReadable']; ?></p><?php } ?>
			<?php } else { ?>
				<p class="fo-status fo-offline">&#9679; Offline</p>
			<?php } ?>
			<p class="fo-ip">IP: <b><?php echo htmlspecialchars($config['lua']['ip'] ?? '127.0.0.1'); ?></b> &middot; Versão 8.60</p>
		</section>
	</aside>

	<main class="fo-conteudo">
		<div class="fo-trilha"><a href="<?php echo getLink('news'); ?>"><?php echo htmlspecialchars($config['lua']['serverName']); ?></a> &raquo; <?php echo substr(folgaTraduzir('>' . $title . '<'), 1, -1); ?></div>
		<div class="fo-pagina">
			<?php if ($folgaUri === '' || $folgaUri === 'news') { include __DIR__ . '/inicio.php'; } ?>
			<?php echo tickers() . template_place_holder('center_top') . folgaTraduzir($content); ?>
		</div>
	</main>

	<aside class="fo-lateral">
		<section class="fo-caixa">
			<h3>Top 5 level</h3>
			<?php if (count($folgaTop) == 0) { ?>
				<p>Ninguém no ranking ainda.</p>
			<?php } else { ?>
				<ol class="fo-top">
				<?php foreach ($folgaTop as $i => $p) { ?>
					<li><a href="<?php echo getPlayerLink($p['name'], false); ?>"><?php echo htmlspecialchars($p['name']); ?></a>
						<span><?php echo (int)$p['level']; ?> &middot; <?php echo htmlspecialchars($folgaVocacoes[$p['vocation']] ?? ''); ?></span></li>
				<?php } ?>
				</ol>
				<a class="fo-link" href="<?php echo getLink('highscores'); ?>">Ranking completo</a>
			<?php } ?>
		</section>

		<section class="fo-caixa fo-destaque">
			<h3>Só no FolgaOt</h3>
			<a class="fo-link" href="<?php echo getLink('sistemas'); ?>">&#9733; Tibia atual no 8.60</a>
			<a class="fo-link" href="<?php echo getLink('rankings'); ?>">&#9819; Rankings: bestiário e bosses</a>
			<a class="fo-link" href="<?php echo getLink('mercado'); ?>">&#9878; Mercado: itens à venda</a>
			<a class="fo-link" href="<?php echo getLink('comandos'); ?>">&#10148; Todos os comandos</a>
		</section>
	</aside>
</div>

<footer class="fo-rodape">
	<p><?php echo folgaTraduzir(template_footer()); ?></p>
</footer>

<script>
(function () {
	var intro = document.getElementById('fo-intro');
	if (!intro || document.documentElement.classList.contains('fo-intro-off')) {
		if (intro) intro.remove();
		return;
	}
	document.documentElement.classList.add('fo-intro-ativa');
	var brasas = intro.querySelector('.fo-intro-brasas');
	for (var i = 0; i < 40; i++) {
		var b = document.createElement('span');
		b.style.left = (Math.random() * 100) + '%';
		b.style.animationDelay = (Math.random() * 3) + 's';
		b.style.animationDuration = (2.5 + Math.random() * 2.5) + 's';
		var t = 2 + Math.random() * 4;
		b.style.width = b.style.height = t + 'px';
		brasas.appendChild(b);
	}
	var fechou = false;
	function fechar() {
		if (fechou) return;
		fechou = true;
		try { sessionStorage.setItem('foIntroVisto', '1'); } catch (e) {}
		intro.classList.add('fo-intro-saindo');
		document.documentElement.classList.remove('fo-intro-ativa');
		setTimeout(function () { intro.remove(); }, 900);
	}
	intro.addEventListener('click', fechar);
	document.addEventListener('keydown', fechar, { once: true });
	setTimeout(fechar, 3600);
})();
</script>
<?php echo template_place_holder('body_end'); ?>
</body>
</html>
