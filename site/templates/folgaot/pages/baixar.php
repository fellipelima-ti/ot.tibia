<?php
defined('MYAAC') or die('Direct access not allowed!');
$title = 'Baixar cliente';
$ip = htmlspecialchars($config['lua']['ip'] ?? '127.0.0.1');
$porta = (int)($config['lua']['loginProtocolPort'] ?? 7171);
if (is_file(BASE . 'downloads/porta.txt')) {
	$porta = (int)trim(file_get_contents(BASE . 'downloads/porta.txt')) ?: $porta;
}

// cliente publicado em /downloads/ dentro do site (FolgaOt.zip, e o instalador se houver)
$zip = BASE . 'downloads/FolgaOt.zip';
$temZip = is_file($zip);
$instalador = BASE . 'downloads/FolgaOt-Instalador.exe';
$temInstalador = is_file($instalador);
$tamInstalador = $temInstalador ? number_format(filesize($instalador) / 1048576, 0, ',', '.') . ' MB' : '';
if ($temZip) {
	$tamanho = number_format(filesize($zip) / 1048576, 0, ',', '.') . ' MB';
	$data = date('d/m/Y', filemtime($zip));
	$versao = is_file(BASE . 'downloads/versao.txt') ? trim(file_get_contents(BASE . 'downloads/versao.txt')) : '';
	$host = is_file(BASE . 'downloads/host.txt') ? trim(file_get_contents(BASE . 'downloads/host.txt')) : '';
	if ($host !== '') {
		$ip = htmlspecialchars($host);
	}
}
// cliente Android: copia no proprio site (publicar-cliente.sh) ou o Release do GitHub
$apk = BASE . 'downloads/FolgaOt.apk';
$temApk = is_file($apk);
$apkLink = $temApk ? BASE_URL . 'downloads/FolgaOt.apk' : 'https://github.com/fellipelima-ti/ot.tibia/releases/download/cliente-android/FolgaOt.apk';
$apkInfo = $temApk ? number_format(filesize($apk) / 1048576, 0, ',', '.') . ' MB &middot; ' . date('d/m/Y', filemtime($apk)) : '';
// quem abre a pagina no celular Android ve o Android primeiro
$ehAndroid = stripos($_SERVER['HTTP_USER_AGENT'] ?? '', 'android') !== false;
?>
<?php function folgaCartaoAndroid($apkLink, $apkInfo) { ?>
	<div class="fo-card fo-card-dourado" id="android">
		<h3>FolgaOt no celular (Android) &middot; beta</h3>
		<p>O mesmo cliente, com os gráficos do Tibia atual, joystick na tela e botões de toque. Para celulares Android 5 ou mais novo.</p>
		<p style="text-align:center;margin:14px 0;">
			<a href="<?php echo $apkLink; ?>" download
			   style="display:inline-block;padding:12px 28px;font-size:16px;font-weight:bold;color:#2b1a00;text-decoration:none;border-radius:8px;background:linear-gradient(#ffe27a,#e0a526);border:1px solid #8a5d10;">
				Baixar FolgaOt.apk (Android)<?php echo $apkInfo !== '' ? ' &mdash; ' . $apkInfo : ''; ?>
			</a>
		</p>
		<ol>
			<li>Baixe o <b>FolgaOt.apk</b> no celular e abra.</li>
			<li>Se o Android pedir, permita <b>instalar apps desta fonte</b>.</li>
			<li>Abra o FolgaOt e entre com a conta criada aqui no site.</li>
		</ol>
		<p style="font-size:12px;opacity:.8;">Na primeira vez o app prepara os gráficos (cerca de 100 MB), o que leva alguns segundos. Os arquivos do jogo se atualizam sozinhos, como no computador.</p>
	</div>
<?php } ?>
<div class="fo-hero"><h1>Baixar cliente</h1><p>Para jogar, você precisa do cliente Tibia 8.60. O recomendado é o OTClient FolgaOt, já configurado para o servidor.</p></div>

<div class="fo-cards">
<?php if ($ehAndroid) folgaCartaoAndroid($apkLink, $apkInfo); ?>
	<div class="fo-card fo-card-dourado">
		<h3>OTClient FolgaOt para Windows (recomendado)</h3>
		<p>Gráficos do Tibia atual, montarias, os efeitos novos e as janelas de Bestiário, Prey, Forja, Imbuement e Mercado. Já vem apontado para o servidor.</p>
<?php if ($temInstalador): ?>
		<p style="text-align:center;margin:18px 0;">
			<a href="<?php echo BASE_URL; ?>downloads/FolgaOt-Instalador.exe" download
			   style="display:inline-block;padding:14px 34px;font-size:18px;font-weight:bold;color:#2b1a00;text-decoration:none;border-radius:8px;background:linear-gradient(#ffe27a,#e0a526);border:1px solid #8a5d10;box-shadow:0 2px 6px rgba(0,0,0,.5);">
				Instalar FolgaOt (Windows) &mdash; <?php echo $tamInstalador; ?>
			</a>
		</p>
		<p style="text-align:center;font-size:12px;opacity:.8;">Atualizado em <?php echo $data; ?><?php echo $versao !== '' ? ' &middot; versão ' . htmlspecialchars($versao) : ''; ?></p>
		<ol>
			<li>Baixe e abra o <b>FolgaOt-Instalador.exe</b> (não precisa ser administrador).</li>
			<li>Clique em <b>Avançar</b> até o fim: o jogo fica com atalho na área de trabalho e no menu Iniciar.</li>
			<li>Entre com a conta criada aqui no site.</li>
		</ol>
		<p><b>Atualização automática:</b> toda vez que você abre o FolgaOt ele confere se tem novidade, baixa só o que mudou e reinicia sozinho. Não precisa baixar de novo.</p>
		<p style="font-size:12px;opacity:.8;">Se o Windows mostrar "O Windows protegeu o computador", clique em <b>Mais informações</b> &rarr; <b>Executar assim mesmo</b>.
		Prefere sem instalar? <a href="<?php echo BASE_URL; ?>downloads/FolgaOt.zip" download>Baixe o .zip</a> (<?php echo $tamanho; ?>), extraia e rode <b>otclient_gl_x64.exe</b>.</p>
<?php elseif ($temZip): ?>
		<p style="text-align:center;margin:18px 0;">
			<a href="<?php echo BASE_URL; ?>downloads/FolgaOt.zip" download
			   style="display:inline-block;padding:14px 34px;font-size:18px;font-weight:bold;color:#2b1a00;text-decoration:none;border-radius:8px;background:linear-gradient(#ffe27a,#e0a526);border:1px solid #8a5d10;box-shadow:0 2px 6px rgba(0,0,0,.5);">
				Baixar FolgaOt (Windows) &mdash; <?php echo $tamanho; ?>
			</a>
		</p>
		<p style="text-align:center;font-size:12px;opacity:.8;">Atualizado em <?php echo $data; ?><?php echo $versao !== '' ? ' &middot; versão ' . htmlspecialchars($versao) : ''; ?></p>
		<ol>
			<li>Baixe o arquivo e extraia (botão direito &rarr; <b>Extrair tudo</b>).</li>
			<li>Abra a pasta <b>FolgaOt</b> e rode <b>otclient_gl_x64.exe</b>.</li>
			<li>Entre com a conta criada aqui no site.</li>
		</ol>
		<p style="font-size:12px;opacity:.8;">Se o Windows mostrar "O Windows protegeu o computador", clique em <b>Mais informações</b> &rarr; <b>Executar assim mesmo</b>.</p>
<?php else: ?>
		<p>O download ainda não foi publicado. Fale com a equipe.</p>
<?php endif; ?>
	</div>
<?php if (!$ehAndroid) folgaCartaoAndroid($apkLink, $apkInfo); ?>
	<div class="fo-card">
		<h3>Tibia 8.60 original</h3>
		<p>Também funciona, mas com os gráficos antigos, sem montarias e sem as janelas dos sistemas (use os comandos, como <code>!prey</code> e <code>!bestiario</code>).</p>
		<p>Use um IP changer com o IP e a porta abaixo.</p>
	</div>
</div>

<table class="fo-tabela">
	<tr><th>Dado</th><th>Valor</th></tr>
	<tr><td>IP</td><td><code><?php echo $ip; ?></code></td></tr>
	<tr><td>Porta</td><td><code><?php echo $porta; ?></code></td></tr>
	<tr><td>Versão</td><td><code>8.60</code></td></tr>
</table>
