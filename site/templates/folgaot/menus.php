<?php
// Menus padrao do tema (o admin do MyAAC pode mudar depois em Menus)
return [
	MENU_CATEGORY_NEWS => [
		'Notícias' => 'news',
		'Arquivo de notícias' => 'news/archive',
		'Mudanças' => 'change-log',
	],
	7 => [
		'Sistemas do FolgaOt' => 'sistemas',
		'Comandos' => 'comandos',
		'Regras' => 'regras',
	],
	MENU_CATEGORY_ACCOUNT => [
		'Minha conta' => 'account/manage',
		'Suporte' => 'suporte',
		'Criar conta' => 'account/create',
		'Perdi minha conta' => 'account/lost',
		'Baixar cliente' => 'baixar',
	],
	MENU_CATEGORY_COMMUNITY => [
		'Personagens' => 'characters',
		'Quem está online' => 'online',
		'Ranking' => 'highscores',
		'Rankings do FolgaOt' => 'rankings',
		'Últimas mortes' => 'last-kills',
		'Casas' => 'houses',
		'Mercado' => 'mercado',
		'Guilds' => 'guilds',
		'Guerras e PvP' => 'guerras',
		'Equipe' => 'team',
	],
	MENU_CATEGORY_LIBRARY => [
		'Monstros' => 'monstros',
		'Números das hunts' => 'hunts',
		'Magias' => 'magias',
		'Informações do servidor' => 'ots-info',
		'Estágios de experiência' => 'exp-stages',
		'Tabela de experiência' => 'exp-table',
		'Perguntas frequentes' => 'faq',
	],
];
