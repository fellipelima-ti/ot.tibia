-- Server save (era data/globalevents/scripts/serversave.lua). Virou revscript para rodar tambem os
-- eventos onSave dos scripts do Canary e zerar o contador diario das raids.
local HORARIO = CONFIG_CANARY and CONFIG_CANARY.GLOBAL_SERVER_SAVE_TIME or "09:55:00"

local function serverSave()
	if executarEventosSaveCanary then
		executarEventosSaveCanary()
	end
	if Raid and Raid.registry then
		for _, raid in pairs(Raid.registry) do
			if raid.kv then
				raid.kv:set("checks-today", 0)
				raid.kv:set("last-check-date", os.date("%Y%m%d"))
			end
		end
	end

	if configManager.getBoolean(configKeys.SERVER_SAVE_SHUTDOWN) then
		Game.setGameState(GAME_STATE_SHUTDOWN)
		return
	end

	local fechar = configManager.getBoolean(configKeys.SERVER_SAVE_CLOSE)
	if fechar then
		Game.setGameState(GAME_STATE_CLOSED)
	end
	saveServer()
	if configManager.getBoolean(configKeys.SERVER_SAVE_CLEAN_MAP) then
		cleanMap()
	end
	if fechar then
		Game.setGameState(GAME_STATE_NORMAL)
	end
end

local function aviso(restante)
	restante = restante - 60000
	if configManager.getBoolean(configKeys.SERVER_SAVE_NOTIFY_MESSAGE) then
		Game.broadcastMessage("Server is saving game in " .. (restante / 60000) .. " minute(s). Please logout.", MESSAGE_STATUS_WARNING)
	end
	if restante > 60000 then
		addEvent(aviso, 60000, restante)
	else
		addEvent(serverSave, 60000)
	end
end

local save = GlobalEvent("Server Save")

function save.onTime(interval)
	local restante = configManager.getNumber(configKeys.SERVER_SAVE_NOTIFY_DURATION) * 60000
	if configManager.getBoolean(configKeys.SERVER_SAVE_NOTIFY_MESSAGE) then
		Game.broadcastMessage("Server is saving game in " .. (restante / 60000) .. " minute(s). Please logout.", MESSAGE_STATUS_WARNING)
	end
	if restante <= 0 then
		serverSave()
	else
		addEvent(aviso, 60000, restante)
	end
	return not configManager.getBoolean(configKeys.SERVER_SAVE_SHUTDOWN)
end

save:time(HORARIO)
save:register()
