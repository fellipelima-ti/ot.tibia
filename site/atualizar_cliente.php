<?php
// FolgaOt - atualizacao automatica do OTClient (modulo "updater" do OTClient Redemption).
// O cliente manda um POST aqui ao abrir; a resposta lista os arquivos do cliente atual com o crc32 de cada um.
// O cliente baixa so o que mudou (de /cliente_atual/) e reinicia se precisar. O publicar-cliente.sh grava a pasta
// cliente_atual/ e a lista cliente_atual.json; aqui nada e calculado (resposta rapida).
// o OTClient precisa do Content-Length (sem ele: "Cannot read http body")
function responder($dados)
{
	$corpo = json_encode($dados);
	header('Content-Type: application/json');
	header('Cache-Control: no-store');
	header('Content-Length: ' . strlen($corpo));
	echo $corpo;
	exit;
}
$lista = __DIR__ . '/cliente_atual.json';
if (!is_file($lista)) {
	responder(['error' => 'Atualizacao indisponivel no momento.']);
}
$m = json_decode(file_get_contents($lista), true);
if (!is_array($m) || !isset($m['files'])) {
	responder(['error' => 'Lista de arquivos do cliente invalida.']);
}
// POST com JSON (o redirecionamento http -> https pode virar GET sem corpo: tudo bem, a plataforma padrao e Windows)
$dados = json_decode(file_get_contents('php://input'), true);
$plataforma = is_array($dados) && isset($dados['platform']) && is_string($dados['platform']) ? $dados['platform'] : 'WIN32-WGL';
$https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https');
$host = preg_replace('/[^A-Za-z0-9.:\-]/', '', $_SERVER['HTTP_HOST'] ?? 'localhost');
$ret = [
	'url' => ($https ? 'https' : 'http') . '://' . $host . '/cliente_atual',
	'files' => $m['files'],
	'keepFiles' => false,
];
if (strpos($plataforma, 'WIN32') === 0 && !empty($m['binary'])) {
	$ret['binary'] = $m['binary'];
}
// celular (Android): versao mais nova do APK (publicar-cliente.sh grava downloads/apk-versao.txt); o app avisa e
// mostra o link quando a dele for outra (o APK nao se atualiza sozinho)
$versaoApk = __DIR__ . '/downloads/apk-versao.txt';
if (stripos($plataforma, 'ANDROID') !== false && is_file($versaoApk)) {
	$base = ($https ? 'https' : 'http') . '://' . $host;
	$ret['apk'] = ['version' => trim(file_get_contents($versaoApk)), 'url' => $base . '/downloads/FolgaOt.apk',
		'page' => $base . '/?subtopic=baixar'];
}
responder($ret);
