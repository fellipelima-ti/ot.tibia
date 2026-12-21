function onUpdateDatabase()
	print("> Updating database to version 33 (VIP do FolgaOt: accounts.vip_ate, como no FolgaOt antigo)")
	local resultId = db.storeQuery("SHOW COLUMNS FROM `accounts` LIKE 'vip_ate'")
	if resultId then
		result.free(resultId)
	else
		db.query("ALTER TABLE `accounts` ADD `vip_ate` int unsigned NOT NULL DEFAULT '0'")
	end
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_vip_recompensa` (
		`account_id` int NOT NULL, `dia` int NOT NULL DEFAULT 0, `total` int NOT NULL DEFAULT 0,
		PRIMARY KEY (`account_id`)) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8]])
	return true
end
