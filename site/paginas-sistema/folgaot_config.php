<?php
defined('MYAAC') or die('Direct access not allowed!');
// FolgaOt - le o config.lua do servidor (inclusive a tabela experienceStages, que o MyAAC nao entende)
function folgaConfigLua(): array
{
	global $config;
	static $r = null;
	if ($r !== null) {
		return $r;
	}
	$arq = rtrim($config['server_path'] ?? '', '/') . '/config.lua';
	$texto = is_file($arq) ? (string)file_get_contents($arq) : '';
	$num = function (string $chave, $padrao = null) use ($texto) {
		if (preg_match('/^\s*' . preg_quote($chave, '/') . '\s*=\s*([0-9*\s.]+?)\s*(?:--.*)?$/m', $texto, $m)) {
			$v = 1;
			foreach (explode('*', $m[1]) as $f) {
				$v *= (float)trim($f);
			}
			return $v;
		}
		return $padrao;
	};
	$txt = function (string $chave, $padrao = null) use ($texto) {
		return preg_match('/^\s*' . preg_quote($chave, '/') . '\s*=\s*"([^"]*)"/m', $texto, $m) ? $m[1] : $padrao;
	};
	$stages = [];
	if (preg_match('/^\s*experienceStages\s*=\s*\{(.*?)^\}/ms', $texto, $m)) {
		preg_match_all('/\{([^{}]*)\}/', preg_replace('/--[^\n]*/', '', $m[1]), $linhas);
		foreach ($linhas[1] as $l) {
			preg_match('/minlevel\s*=\s*(\d+)/', $l, $a);
			preg_match('/maxlevel\s*=\s*(\d+)/', $l, $b);
			preg_match('/multiplier\s*=\s*([\d.]+)/', $l, $c);
			if ($a && $c) {
				$stages[] = ['min' => (int)$a[1], 'max' => $b ? (int)$b[1] : null, 'mult' => (float)$c[1]];
			}
		}
	}
	$r = [
		'stages' => $stages,
		'rateExp' => $num('rateExp', 1), 'rateSkill' => $num('rateSkill', 1), 'rateMagic' => $num('rateMagic', 1),
		'rateLoot' => $num('rateLoot', 1), 'rateSpawn' => $num('rateSpawn', 1),
		'worldType' => $txt('worldType', 'pvp'), 'protectionLevel' => $num('protectionLevel', 1),
		'pzLocked' => $num('pzLocked', 60000), 'whiteSkullTime' => $num('whiteSkullTime', 900),
		'killsToRedSkull' => $num('killsToRedSkull', 3), 'killsToBlackSkull' => $num('killsToBlackSkull', 6),
		'timeToDecreaseFrags' => $num('timeToDecreaseFrags', 86400), 'houseRentPeriod' => $txt('houseRentPeriod', 'never'),
		'serverName' => $txt('serverName', 'FolgaOt'), 'port' => $num('loginProtocolPort', 7171),
		'maxPlayers' => $num('maxPlayers', 0),
	];
	return $r;
}
