-- Compatibilidade com os scripts do Canary (monstros, NPCs, quests) que usam nomes que o TFS 1.5 nao tem

DATA_DIRECTORY = DATA_DIRECTORY or "data"

-- tabela VOCATION do Canary (data/libs/functions/vocation.lua)
VOCATION = {
	ID = {
		NONE = 0,
		SORCERER = 1,
		DRUID = 2,
		PALADIN = 3,
		KNIGHT = 4,
		MASTER_SORCERER = 5,
		ELDER_DRUID = 6,
		ROYAL_PALADIN = 7,
		ELITE_KNIGHT = 8,
		MONK = 9,
		EXALTED_MONK = 10,
	},
	CLIENT_ID = {
		NONE = 0,
		KNIGHT = 1,
		PALADIN = 2,
		SORCERER = 3,
		DRUID = 4,
		MONK = 5,
		ELITE_KNIGHT = 11,
		ROYAL_PALADIN = 12,
		MASTER_SORCERER = 13,
		ELDER_DRUID = 14,
		EXALTED_MONK = 15,
	},
	BASE_ID = {
		NONE = 0,
		SORCERER = 1,
		DRUID = 2,
		PALADIN = 3,
		KNIGHT = 4,
		MONK = 9,
	},
}

-- feras primais do Hazard (Canary): o sistema de Hazard entra numa etapa futura; por enquanto o monstro so nasce normal
RegisterPrimalPackBeast = RegisterPrimalPackBeast or function() end

-- cidades do mapa global (Canary: data-otservbr-global/lib/tables/town.lua)
TOWNS_LIST = {
	DAWNPORT_TUTORIAL = 1,
	DAWNPORT = 2,
	ROOKGAARD = 3,
	ISLAND_OF_DESTINY = 4,
	AB_DENDRIEL = 5,
	CARLIN = 6,
	KAZORDOON = 7,
	THAIS = 8,
	VENORE = 9,
	ANKRAHMUN = 10,
	EDRON = 11,
	FARMINE = 12,
	DARASHIA = 13,
	LIBERTY_BAY = 14,
	PORT_HOPE = 15,
	SVARGROND = 16,
	YALAHAR = 17,
	GRAY_BEACH = 18,
	KRAILOS = 19,
	RATHLETON = 20,
	ROSHAMUUL = 21,
	ISSAVI = 22,
	EVENT_ROOM = 23,
	COBRA_BASTION = 24,
	BOUNAC = 25,
	FEYRIST = 26,

	BLUE_VALLEY = 33,
}

-- No Canary um valor global que nunca foi gravado vale -1 (no TFS vinha nil e quebrava comparacoes como "> 0")
if Game and Game.getStorageValue and not CANARY_STORAGE_GLOBAL_OK then
	CANARY_STORAGE_GLOBAL_OK = true
	local original = Game.getStorageValue
	Game.getStorageValue = function(key)
		local v = original(key)
		if v == nil then
			return -1
		end
		return v
	end
end

-- arma de arremesso (estrelas, lancas): no TFS 1.5 e uma arma de distancia
WEAPON_MISSILE = WEAPON_MISSILE or WEAPON_DISTANCE

-- tempo em milissegundos (Canary: systemTime; TFS: os.mtime)
systemTime = systemTime or function()
	return os.mtime()
end

SERVER_NAME = SERVER_NAME or (configManager and configKeys and configManager.getString(configKeys.SERVER_NAME)) or "OT Tibia"
IsRetroPVP = IsRetroPVP or function() return false end

-- KV do Canary (progresso das quests novas), guardado no banco
dofile("data/lib/canary/kv.lua")

-- Zone do Canary (areas do mapa com regras proprias, ex.: Soul War). Por enquanto e so o basico para os scripts
-- carregarem; as zonas de verdade entram com os sistemas da etapa 7.
if not Zone then
	ZONAS_OT = ZONAS_OT or {}
	local Z = {}
	Z.__index = function(t, k)
		local m = rawget(Z, k)
		if m ~= nil then return m end
		-- metodo que ainda nao existe: nao faz nada (get... devolve lista vazia, count... devolve 0)
		if type(k) == "string" and k:sub(1, 3) == "get" then return function() return {} end end
		if type(k) == "string" and k:sub(1, 5) == "count" then return function() return 0 end end
		return function() return nil end
	end
	function Z:getName() return self.nome end
	function Z:addArea(de, ate) self.areas[#self.areas + 1] = {de, ate} return true end
	function Z:isInZone(pos)
		for _, a in ipairs(self.areas) do
			local de, ate = a[1], a[2]
			if pos.z >= math.min(de.z, ate.z) and pos.z <= math.max(de.z, ate.z) and pos.x >= de.x and pos.x <= ate.x and pos.y >= de.y and pos.y <= ate.y then
				return true
			end
		end
		return false
	end
	function Z:getPlayers() return {} end
	function Z:getMonsters() return {} end
	function Z:getCreatures() return {} end
	function Z:countPlayers() return 0 end
	function Z:countMonsters() return 0 end
	function Z:getPositions() return {} end
	Zone = setmetatable({}, {__call = function(_, nome)
		nome = tostring(nome)
		ZONAS_OT[nome] = ZONAS_OT[nome] or setmetatable({nome = nome, areas = {}}, Z)
		return ZONAS_OT[nome]
	end})
	function Zone.getByName(nome) return ZONAS_OT[tostring(nome)] end
end

-- Action:position(pos[, itemId]) do Canary: liga a acao ao item de uma posicao do mapa (alavancas, baus de quest...).
-- O TFS 1.5 so liga acoes por id, action id ou unique id: aqui a acao ganha um action id livre (65535 para baixo) e,
-- quando o mapa termina de carregar (data/scripts/canary_posicoes.lua), esse action id vai para o item da posicao.
if Action and not Action.position then
	ACOES_POR_POSICAO = ACOES_POR_POSICAO or {}
	local proximo = 65535
	function Action.position(self, pos, itemId)
		local aid = proximo
		proximo = proximo - 1
		ACOES_POR_POSICAO[#ACOES_POR_POSICAO + 1] = {pos = Position(pos.x, pos.y, pos.z), item = itemId, aid = aid}
		self:aid(aid)
		return true
	end
end

-- logger do Canary: logger.info("texto {}", valor)
if not logger then
	local function formatar(fmt, ...)
		local args, i = {...}, 0
		return (tostring(fmt):gsub("{[^}]*}", function()
			i = i + 1
			return tostring(args[i])
		end))
	end
	logger = {
		info = function(fmt, ...) print("[Info] " .. formatar(fmt, ...)) end,
		warn = function(fmt, ...) print("[Warning] " .. formatar(fmt, ...)) end,
		error = function(fmt, ...) print("[Error] " .. formatar(fmt, ...)) end,
		debug = function() end,
		trace = function() end,
	}
end

-- Bencaos: o TFS 8.60 tem 6 (bitset de 6); o Canary usa ate 8 (Twist of Fate, Adventurer's...).
-- Bencao fora do intervalo vira "nao tem" em vez de uma excecao do C++ (que derrubava o login).
if Player and Player.hasBlessing and not BENCAOS_OT then
	BENCAOS_OT = true
	local MAX = 6
	local tem, poe, tira = Player.hasBlessing, Player.addBlessing, Player.removeBlessing
	Player.hasBlessing = function(self, n) if type(n) ~= "number" or n < 1 or n > MAX then return false end return tem(self, n) end
	Player.addBlessing = function(self, n, ...) if type(n) ~= "number" or n < 1 or n > MAX then return false end return poe(self, n, ...) end
	Player.removeBlessing = function(self, n, ...) if type(n) ~= "number" or n < 1 or n > MAX then return false end return tira(self, n, ...) end
end

-- tipos de mensagem do Canary (protocolo 13+) que o 8.60 nao tem: usam o tipo mais parecido do 8.60
MESSAGE_FAILURE = MESSAGE_FAILURE or MESSAGE_STATUS_SMALL
MESSAGE_STATUS = MESSAGE_STATUS or MESSAGE_STATUS_SMALL
MESSAGE_LOOK = MESSAGE_LOOK or MESSAGE_INFO_DESCR
MESSAGE_LOOT = MESSAGE_LOOT or MESSAGE_INFO_DESCR
MESSAGE_LOGIN = MESSAGE_LOGIN or MESSAGE_STATUS_DEFAULT
MESSAGE_GAME_HIGHLIGHT = MESSAGE_GAME_HIGHLIGHT or MESSAGE_EVENT_ADVANCE
MESSAGE_BOOSTED_CREATURE = MESSAGE_BOOSTED_CREATURE or MESSAGE_EVENT_ADVANCE
MESSAGE_OFFLINE_TRAINING = MESSAGE_OFFLINE_TRAINING or MESSAGE_EVENT_ADVANCE
MESSAGE_EXPERIENCE = MESSAGE_EXPERIENCE or MESSAGE_EVENT_ADVANCE
MESSAGE_POTION = MESSAGE_POTION or MESSAGE_STATUS_SMALL
MESSAGE_ADMINISTRATOR = MESSAGE_ADMINISTRATOR or MESSAGE_STATUS_WARNING
dofile("data/lib/canary/compat_jogador.lua")

-- Configuracoes do Canary que o config.lua do TFS nao tem: configKeys.X desconhecida vira o proprio nome ("X") e
-- configManager devolve o padrao do Canary (CONFIG_CANARY) ou 0/false/"" em vez de um valor qualquer.
if configKeys and configManager and not CONFIG_CANARY then
	CONFIG_CANARY = {
		ADVENTURERSBLESSING_LEVEL = 21,
	}
	setmetatable(configKeys, {__index = function(_, k) return k end})
	local num, bool, str = configManager.getNumber, configManager.getBoolean, configManager.getString
	configManager.getNumber = function(k)
		if type(k) == "string" then return tonumber(CONFIG_CANARY[k]) or 0 end
		return num(k)
	end
	configManager.getBoolean = function(k)
		if type(k) == "string" then return CONFIG_CANARY[k] == true end
		return bool(k)
	end
	configManager.getString = function(k)
		if type(k) == "string" then return type(CONFIG_CANARY[k]) == "string" and CONFIG_CANARY[k] or "" end
		return str(k)
	end
end
