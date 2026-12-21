function onUpdateDatabase()
	print("> Updating database to version 31 (accounts.recruiter do Canary)")
	local resultId = db.storeQuery("SHOW COLUMNS FROM `accounts` LIKE 'recruiter'")
	if resultId then
		result.free(resultId)
	else
		db.query("ALTER TABLE `accounts` ADD `recruiter` int NOT NULL DEFAULT '0'")
	end
	return true
end
