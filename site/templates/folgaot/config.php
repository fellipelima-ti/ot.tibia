<?php
// FolgaOt - tema do site (fundo escuro, vermelho e dourado)
$config['menu_default_links_color'] = '#e8dccb';

$config['menu_categories'] = [
	MENU_CATEGORY_NEWS => ['id' => 'news', 'name' => 'Início'],
	7 => ['id' => 'folgaot', 'name' => 'FolgaOt'],
	MENU_CATEGORY_ACCOUNT => ['id' => 'account', 'name' => 'Conta'],
	MENU_CATEGORY_COMMUNITY => ['id' => 'community', 'name' => 'Comunidade'],
	MENU_CATEGORY_LIBRARY => ['id' => 'library', 'name' => 'Biblioteca'],
];

$config['menus'] = require __DIR__ . '/menus.php';
