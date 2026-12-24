function onUpdateDatabase()
	print("> Updating database to version 35 (guerras de guild: limite de frags)")
	local resultId = db.storeQuery("SHOW COLUMNS FROM `guild_wars` LIKE 'frags_limit'")
	if resultId then
		result.free(resultId)
	else
		db.query("ALTER TABLE `guild_wars` ADD `frags_limit` smallint unsigned NOT NULL DEFAULT '50'")
	end
	return true
end
