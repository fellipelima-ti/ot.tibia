function onUpdateDatabase()
	print("> Updating database to version 32 (FolgaCoins: accounts.coins, como no FolgaOt antigo)")
	local resultId = db.storeQuery("SHOW COLUMNS FROM `accounts` LIKE 'coins'")
	if resultId then
		result.free(resultId)
	else
		db.query("ALTER TABLE `accounts` ADD `coins` int unsigned NOT NULL DEFAULT '0'")
	end
	return true
end
