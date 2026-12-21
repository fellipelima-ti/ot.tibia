function onUpdateDatabase()
	print("> Updating database to version 30 (tabelas do Canary: global_storage, player_hirelings, player_rewards)")
	db.query([[
		CREATE TABLE IF NOT EXISTS `global_storage` (
		  `key` varchar(32) NOT NULL,
		  `value` text NOT NULL,
		  CONSTRAINT `global_storage_unique` UNIQUE (`key`)
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8;
	]])
	db.query([[
		CREATE TABLE IF NOT EXISTS `player_hirelings` (
		  `id` int NOT NULL PRIMARY KEY AUTO_INCREMENT,
		  `player_id` int NOT NULL,
		  `name` varchar(255),
		  `active` tinyint unsigned NOT NULL DEFAULT '0',
		  `sex` tinyint unsigned NOT NULL DEFAULT '0',
		  `posx` int NOT NULL DEFAULT '0',
		  `posy` int NOT NULL DEFAULT '0',
		  `posz` int NOT NULL DEFAULT '0',
		  `lookbody` int NOT NULL DEFAULT '0',
		  `lookfeet` int NOT NULL DEFAULT '0',
		  `lookhead` int NOT NULL DEFAULT '0',
		  `looklegs` int NOT NULL DEFAULT '0',
		  `looktype` int NOT NULL DEFAULT '136',
		  FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8;
	]])
	db.query([[
		CREATE TABLE IF NOT EXISTS `player_rewards` (
		  `player_id` int NOT NULL,
		  `sid` int NOT NULL,
		  `pid` int NOT NULL DEFAULT '0',
		  `itemtype` int NOT NULL DEFAULT '0',
		  `count` int NOT NULL DEFAULT '0',
		  `attributes` blob NOT NULL,
		  CONSTRAINT `player_rewards_unique` UNIQUE (`player_id`, `sid`),
		  FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8;
	]])
	-- o banco do FolgaOt nasceu com as chaves novas do Canary: a conversao de chaves antigas
	-- (startup/storage_keys_update.lua) fica marcada como feita para nao rodar a cada boot
	local ultima = QuestKeysUpdate and QuestKeysUpdate[0] and QuestKeysUpdate[0].latest or 4
	db.query("INSERT IGNORE INTO `global_storage` (`key`, `value`) VALUES ('40000', '" .. ultima .. "')")
	return true
end
