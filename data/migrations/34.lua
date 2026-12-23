function onUpdateDatabase()
	print("> Updating database to version 34 (bencaos do Tibia atual: 8 bencaos em players.blessings)")
	db.query("ALTER TABLE `players` MODIFY `blessings` smallint unsigned NOT NULL DEFAULT '0'")
	return true
end
