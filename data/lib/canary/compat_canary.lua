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

SERVER_NAME = SERVER_NAME or (configManager and configKeys and configManager.getString(configKeys.SERVER_NAME)) or "FolgaOt"
IsRetroPVP = IsRetroPVP or function() return false end

-- KV do Canary (progresso das quests novas), guardado no banco
dofile("data/lib/canary/kv.lua")

-- Zone do Canary (areas do mapa com regras proprias: salas de boss, Soul War, Soul Pit...). Implementada em Lua:
-- cada zona e uma lista de retangulos (addArea, subtractArea); quem esta dentro vem das criaturas a vista da area.
-- Os eventos de entrar e sair (ZoneEvent) sao disparados por data/scripts/sistemas/zonas.lua, que confere as zonas
-- a cada meio segundo. O "antes de entrar/sair" do Canary (barrar a entrada) nao e possivel assim e fica sem efeito.
if not Zone or not ZONAS_OT_REAL then
	ZONAS_OT_REAL = true
	ZONAS_OT = ZONAS_OT or {}
	local Z = {}
	Zone = Zone or {}
	Z.__index = function(t, k)
		local m = rawget(Z, k)
		if m ~= nil then return m end
		m = rawget(Zone, k) -- metodos de data/lib/canary/libs/systems/zones.lua (randomPosition, countMonsters...)
		if m ~= nil then return m end
		-- metodo que ainda nao existe: nao faz nada (get... devolve lista vazia, count... devolve 0)
		if type(k) == "string" and k:sub(1, 3) == "get" then return function() return {} end end
		if type(k) == "string" and k:sub(1, 5) == "count" then return function() return 0 end end
		return function() return nil end
	end

	local function caixa(de, ate)
		return {x1 = math.min(de.x, ate.x), x2 = math.max(de.x, ate.x), y1 = math.min(de.y, ate.y), y2 = math.max(de.y, ate.y),
			z1 = math.min(de.z, ate.z), z2 = math.max(de.z, ate.z)}
	end
	local function dentro(c, pos)
		return pos.x >= c.x1 and pos.x <= c.x2 and pos.y >= c.y1 and pos.y <= c.y2 and pos.z >= c.z1 and pos.z <= c.z2
	end

	function Z:getName() return self.nome end
	function Z:addArea(de, ate) self.areas[#self.areas + 1] = caixa(de, ate) return true end
	function Z:subtractArea(de, ate) self.fora[#self.fora + 1] = caixa(de, ate) return true end
	function Z:isInZone(pos)
		if not pos then return false end
		for _, c in ipairs(self.fora) do
			if dentro(c, pos) then return false end
		end
		for _, c in ipairs(self.areas) do
			if dentro(c, pos) then return true end
		end
		return false
	end
	function Z:setRemoveDestination(pos) self.destino = pos end
	function Z:getRemoveDestination() return self.destino end
	function Z:refresh() return true end

	-- criaturas dentro da zona (pelas criaturas a vista de cada retangulo, andar por andar)
	local function criaturas(self, filtro)
		local lista, vistos = {}, {}
		for _, c in ipairs(self.areas) do
			local cx, cy = math.floor((c.x1 + c.x2) / 2), math.floor((c.y1 + c.y2) / 2)
			local rx, ry = cx - c.x1 + 1, cy - c.y1 + 1
			for z = c.z1, c.z2 do
				for _, cr in ipairs(Game.getSpectators(Position(cx, cy, z), false, filtro == "player", rx, rx, ry, ry) or {}) do
					local id = cr:getId()
					if not vistos[id] and self:isInZone(cr:getPosition())
						and (filtro == nil or filtro == "player" or (filtro == "monster" and cr:isMonster()) or (filtro == "npc" and cr:isNpc())) then
						vistos[id] = true
						lista[#lista + 1] = cr
					end
				end
			end
		end
		return lista
	end
	function Z:getCreatures() return criaturas(self) end
	function Z:getPlayers() return criaturas(self, "player") end
	function Z:getMonsters() return criaturas(self, "monster") end
	function Z:getNpcs() return criaturas(self, "npc") end
	function Z:getPositions()
		local lista = {}
		for _, c in ipairs(self.areas) do
			for z = c.z1, c.z2 do
				for x = c.x1, c.x2 do
					for y = c.y1, c.y2 do
						local pos = Position(x, y, z)
						if self:isInZone(pos) then
							lista[#lista + 1] = pos
							if #lista >= 50000 then return lista end
						end
					end
				end
			end
		end
		return lista
	end
	function Z:getTiles()
		local lista = {}
		for _, pos in ipairs(self:getPositions()) do
			local tile = Tile(pos)
			if tile then lista[#lista + 1] = tile end
		end
		return lista
	end
	function Z:getItems()
		local lista = {}
		for _, tile in ipairs(self:getTiles()) do
			for _, item in ipairs(tile:getItems() or {}) do lista[#lista + 1] = item end
		end
		return lista
	end
	function Z:removePlayers()
		for _, p in ipairs(self:getPlayers()) do
			local destino = self.destino or p:getTown():getTemplePosition()
			p:teleportTo(destino)
			destino:sendMagicEffect(CONST_ME_TELEPORT)
		end
	end
	function Z:removeMonsters()
		for _, m in ipairs(self:getMonsters()) do m:remove() end
	end
	function Z:removeNpcs()
		for _, n in ipairs(self:getNpcs()) do n:remove() end
	end

	setmetatable(Zone, {__call = function(_, nome)
		nome = tostring(nome)
		ZONAS_OT[nome] = ZONAS_OT[nome] or setmetatable({nome = nome, areas = {}, fora = {}}, Z)
		return ZONAS_OT[nome]
	end})
	-- o boss pode carregar antes do script que cria a zona: devolve a zona (vazia ate ganhar areas)
	function Zone.getByName(nome) return Zone(nome) end
	function Zone.getAll()
		local lista = {}
		for _, z in pairs(ZONAS_OT) do lista[#lista + 1] = z end
		return lista
	end
	function Zone.getByPosition(pos)
		local lista = {}
		for _, z in pairs(ZONAS_OT) do
			if z:isInZone(pos) then lista[#lista + 1] = z end
		end
		return lista
	end
	if Position then
		function Position.getZones(self) return Zone.getByPosition(self) end
	end

	-- eventos das zonas (ZoneEvent do Canary): guardados aqui e disparados por data/scripts/sistemas/zonas.lua
	ZONAS_EVENTOS = ZONAS_EVENTOS or {}
	function registrarEventoZona(evento)
		if evento and evento.zone then
			ZONAS_EVENTOS[#ZONAS_EVENTOS + 1] = evento
		end
		return true
	end
end

-- Condicoes do Tibia atual que o 8.60 nao tem:
--  * CONDITION_SPELLGROUPCOOLDOWN (subid = grupo) e CONDITION_SPELLCOOLDOWN (subid = id da magia): viram as recargas
--    do servidor (player:bloquearGrupoMagia / player:recargaMagia) quando a condicao e posta num jogador;
--  * fear, root, serene, powerless, intense hex e mentor other: ainda sem efeito (a condicao "vazia" deixa os scripts
--    carregarem; as magias de monstro que as usam continuam dando o dano delas).
if Condition and not CONDICOES_OT then
	CONDICOES_OT = {}
	local FALSAS = {"CONDITION_SPELLGROUPCOOLDOWN", "CONDITION_SPELLCOOLDOWN", "CONDITION_FEARED", "CONDITION_ROOTED",
		"CONDITION_SERENE", "CONDITION_POWERLESS", "CONDITION_INTENSEHEX", "CONDITION_MENTOROTHER"}
	for i, nome in ipairs(FALSAS) do
		if _G[nome] == nil then
			_G[nome] = -1000 - i
			CONDICOES_OT[-1000 - i] = nome
		end
	end
	-- ids de magias do Tibia atual usados em CONDITION_SPELLCOOLDOWN
	local MAGIA_POR_ID = {[258] = "Divine Grenade"}
	local Falsa = {}
	Falsa.__index = function(t, k)
		local m = rawget(Falsa, k)
		if m ~= nil then return m end
		return function() return true end
	end
	function Falsa:setParameter(p, v)
		if p == CONDITION_PARAM_SUBID then self.subid = v elseif p == CONDITION_PARAM_TICKS then self.ticks = v end
		return true
	end
	function Falsa:setTicks(v) self.ticks = v return true end
	function Falsa:getTicks() return self.ticks or 0 end
	function Falsa:getType() return self.tipo end
	function Falsa:clone() return setmetatable({tipo = self.tipo, subid = self.subid, ticks = self.ticks, nome = self.nome}, Falsa) end
	function Falsa:aplicar(criatura)
		local player = criatura and criatura:getPlayer()
		if not player then return true end
		if self.nome == "CONDITION_SPELLGROUPCOOLDOWN" and player.bloquearGrupoMagia then
			player:bloquearGrupoMagia(self.subid or 1, self.ticks or 0)
		elseif self.nome == "CONDITION_SPELLCOOLDOWN" and player.recargaMagia and MAGIA_POR_ID[self.subid or 0] then
			player:recargaMagia(MAGIA_POR_ID[self.subid], self.ticks or 0)
		end
		return true
	end
	CondicaoFalsaOT = Falsa

	local mt = getmetatable(Condition)
	local criarOriginal = mt and mt.__call
	if criarOriginal then
		mt.__call = function(self, tipo, id, subid, ...)
			local nome = CONDICOES_OT[tipo]
			if nome then
				return setmetatable({tipo = tipo, nome = nome, subid = subid, ticks = 0}, Falsa)
			end
			return criarOriginal(self, tipo, id, subid, ...)
		end
	end
	local addOriginal = Creature and Creature.addCondition
	if addOriginal then
		Creature.addCondition = function(self, condicao, ...)
			if getmetatable(condicao) == Falsa then
				return condicao:aplicar(self)
			end
			return addOriginal(self, condicao, ...)
		end
	end
	local combatOriginal = Combat and Combat.addCondition
	if combatOriginal then
		Combat.addCondition = function(self, condicao, ...)
			if getmetatable(condicao) == Falsa then
				return true -- sem efeito pelo combate (a magia continua dando o dano dela)
			end
			return combatOriginal(self, condicao, ...)
		end
	end
	local removeOriginal = Creature and Creature.removeCondition
	if removeOriginal then
		Creature.removeCondition = function(self, tipo, ...)
			if CONDICOES_OT[tipo] then return true end
			return removeOriginal(self, tipo, ...)
		end
	end
	local hasOriginal = Creature and Creature.hasCondition
	if hasOriginal then
		Creature.hasCondition = function(self, tipo, ...)
			if CONDICOES_OT[tipo] then return false end
			return hasOriginal(self, tipo, ...)
		end
	end
	local getOriginal = Creature and Creature.getCondition
	if getOriginal then
		Creature.getCondition = function(self, tipo, ...)
			if CONDICOES_OT[tipo] then return nil end
			return getOriginal(self, tipo, ...)
		end
	end
end

-- Avisos do Canary para o Discord (Webhook) e canais: sem efeito aqui (os avisos do FolgaOt vao pelo jogo)
Webhook = Webhook or {sendMessage = function() return true end, send = function() return true end}
announcementChannels = announcementChannels or setmetatable({}, {__index = function() return "" end})
-- save do Canary (save_interval.lua): desligado no config; os valores so evitam o erro ao carregar
SAVE_INTERVAL_TYPE = SAVE_INTERVAL_TYPE or "hour"
SAVE_INTERVAL_CONFIG_TIME = SAVE_INTERVAL_CONFIG_TIME or 1
SAVE_INTERVAL_TIME = SAVE_INTERVAL_TIME or 60 * 60 * 1000

-- tabelas globais do Canary (data/global.lua dele)
dofile("data/lib/canary/global_canary.lua")

-- escadas de mao e bonecos de treino (listas do items.xml do Canary: tools/gerar_tipos_itens.py)
dofile("data/lib/canary/tipos_itens.lua")
if Game and not Game.getLadderIds then
	function Game.getLadderIds() return ESCADAS_OT end
end
if Game and not Game.getDummies then
	function Game.getDummies() return BONECOS_OT end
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

-- Bencaos: 8, como no Canary e no Tibia atual (1 Twist of Fate, 2-6 as cinco, 7 Heart e 8 Blood of the Mountain;
-- no C++ o bit e o id - 1). Bencao fora do intervalo vira "nao tem" em vez de uma excecao do C++.
if Player and Player.hasBlessing and not BENCAOS_OT then
	BENCAOS_OT = true
	local MAX = 8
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
MESSAGE_TRADE = MESSAGE_TRADE or MESSAGE_INFO_DESCR
Result = Result or result -- Canary: Result.getNumber(...); TFS: result.getNumber(...)
dofile("data/lib/canary/compat_jogador.lua")

-- Configuracoes do Canary que o config.lua do TFS nao tem: configKeys.X desconhecida vira o proprio nome ("X") e
-- configManager devolve o padrao do Canary (CONFIG_CANARY) ou 0/false/"" em vez de um valor qualquer.
if configKeys and configManager and not CONFIG_CANARY then
	CONFIG_CANARY = {
		ADVENTURERSBLESSING_LEVEL = 21,
		GLOBAL_SERVER_SAVE_TIME = "09:55:00", -- o mesmo do data/scripts/sistemas/server_save.lua
		GLOBAL_SERVER_SAVE_NOTIFY_DURATION = 5,
		RATE_BOSS_HEALTH = 1.0,
		RATE_SPELL_COOLDOWN = 1.0,
		RATE_EXERCISE_TRAINING_SPEED = 1.0,
		RATE_OFFLINE_TRAINING_SPEED = 1.0,
		FORGE_AMOUNT_MULTIPLIER = 3.0,
		LOYALTY_BONUS_PERCENTAGE_MULTIPLIER = 1.0,
		PARTY_SHARE_LOOT_BOOSTS_DIMINISHING_FACTOR = 0.7,
		MARKET_OFFER_DURATION = 30 * 24 * 60 * 60,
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
	configManager.getFloat = configManager.getFloat or function(k)
		if type(k) == "string" then return tonumber(CONFIG_CANARY[k]) or 0 end
		return num(k)
	end
end

-- GlobalEvent do Canary com tipos que o TFS nao tem: onSave (server save) e onPeriodChange (dia/noite).
-- Ficam guardados aqui e sao disparados por data/scripts/sistemas/eventos_globais_canary.lua.
EVENTOS_GLOBAIS_CANARY = EVENTOS_GLOBAIS_CANARY or {onSave = {}, onPeriodChange = {}}
if GlobalEvent and rawgetmetatable and not GLOBALEVENT_EXTRA_PENDENTE then
	GLOBALEVENT_EXTRA_PENDENTE = setmetatable({}, {__mode = "k"})
	local mt = rawgetmetatable("GlobalEvent")
	local anterior = mt.__newindex
	mt.__newindex = function(self, key, value)
		if EVENTOS_GLOBAIS_CANARY[key] then
			GLOBALEVENT_EXTRA_PENDENTE[self] = {tipo = key, fn = value}
			return
		end
		return anterior(self, key, value)
	end
	local registrar = GlobalEvent.register
	GlobalEvent.register = function(self, ...)
		local extra = GLOBALEVENT_EXTRA_PENDENTE[self]
		if extra then
			table.insert(EVENTOS_GLOBAIS_CANARY[extra.tipo], extra.fn)
			GLOBALEVENT_EXTRA_PENDENTE[self] = nil
			return true
		end
		return registrar(self, ...)
	end
end

-- pronomes do Canary (libs/functions/pronouns.lua): o TFS nao guarda; vem do sexo do personagem
PLAYERPRONOUN_UNSET = PLAYERPRONOUN_UNSET or 0
PLAYERPRONOUN_THEY = PLAYERPRONOUN_THEY or 1
PLAYERPRONOUN_SHE = PLAYERPRONOUN_SHE or 2
PLAYERPRONOUN_HE = PLAYERPRONOUN_HE or 3
PLAYERPRONOUN_ZE = PLAYERPRONOUN_ZE or 4
if Player and not Player.getPronoun then
	function Player.getPronoun(self)
		return self:getSex() == PLAYERSEX_FEMALE and PLAYERPRONOUN_SHE or PLAYERPRONOUN_HE
	end
end

-- Forja do Canary (monstros influenced/fiendish): o TFS nao tem; sem monstros fiendish, a lib carrega e o
-- "find fiend" responde que nao ha nenhum
FORGE_NORMAL_MONSTER = FORGE_NORMAL_MONSTER or 0
FORGE_INFLUENCED_MONSTER = FORGE_INFLUENCED_MONSTER or 1
FORGE_FIENDISH_MONSTER = FORGE_FIENDISH_MONSTER or 2
if Game and not Game.getFiendishMonsters then
	function Game.getFiendishMonsters() return {} end
end
if Game and not Game.getInfluencedMonsters then
	function Game.getInfluencedMonsters() return {} end
end
if Creature and not Creature.getForgeStack then
	function Creature.getForgeStack() return 0 end
end

-- sons do Tibia atual (portas, comida...): o cliente 8.60 nao tem; viram nada em vez de erro no meio do script
if Position and not Position.sendSingleSoundEffect then
	function Position.sendSingleSoundEffect() return true end
	function Position.sendDoubleSoundEffect() return true end
end
if Creature and not Creature.sendSingleSoundEffect then
	function Creature.sendSingleSoundEffect() return true end
	function Creature.sendDoubleSoundEffect() return true end
end

-- Monk (Tibia atual): tipo de magia e virtudes, com os numeros do Canary
MonkSpell_None, MonkSpell_Builder, MonkSpell_Spender = MonkSpell_None or 0, MonkSpell_Builder or 1, MonkSpell_Spender or 2
Virtue_None, Virtue_Harmony, Virtue_Justice, Virtue_Sustain = Virtue_None or 0, Virtue_Harmony or 1, Virtue_Justice or 2, Virtue_Sustain or 3

-- Jogador: funcoes do Canary ligadas a telas/recursos do cliente novo (sem efeito no 8.60) ou a sistemas
-- que o FolgaOt faz de outro jeito. Sem elas o login.lua, a comida e a morte paravam no meio.
if Player then
	local nada = {"updateFood", "takeScreenshot", "setBaseXpGain", "setStaminaXpBoost", "setGrindingXpBoost",
		"setRemoveBossTime", "sendUpdateContainer"}
	for _, nome in ipairs(nada) do
		if not Player[nome] then
			Player[nome] = function() return true end
		end
	end
	if not Player.getRewardList then
		function Player.getRewardList() return {} end
	end
	-- exercise weapons: 0/1 como no Canary
	TREINANDO_CANARY = TREINANDO_CANARY or {}
	if not Player.setTraining then
		function Player.setTraining(self, valor) TREINANDO_CANARY[self:getId()] = valor and 1 or nil return true end
		function Player.isTraining(self) return TREINANDO_CANARY[self:getId()] or 0 end
	end
end
if Vocation and not Vocation.getBaseAttackSpeed and Vocation.getAttackSpeed then
	Vocation.getBaseAttackSpeed = Vocation.getAttackSpeed
end
if Item and not Item.actor then
	function Item.actor() return true end
end
if Game and not Game.getBoostedCreature then
	-- o FolgaOt nao tem criatura/boss boosted do Canary: o login.lua so mostra a mensagem quando houver
	function Game.getBoostedCreature() return "" end
	function Game.getBoostedBoss() return "" end
end

-- Canary (modules/lib/modules.lua): addEvent que so roda se o jogador ainda estiver online
if not addPlayerEvent then
	function addPlayerEvent(callable, delay, playerId, ...)
		local player = Player(playerId)
		if not player then
			return false
		end
		addEvent(function(callable, playerId, ...)
			local player = Player(playerId)
			if player then
				pcall(callable, player, ...)
			end
		end, delay, callable, player.uid, ...)
	end
end

-- Outros metodos do Canary usados por scripts (varredura dos scripts que chamam metodos inexistentes).
-- Os que existem com outro nome viram apelido; os de sistemas que o FolgaOt nao tem (forja fiendish, hazard,
-- loyalty, wheel, tela do cliente novo) devolvem o valor "sem nada" para o script seguir.
local function definirSe(classe, nome, f)
	if classe and rawget(classe, nome) == nil and not (getmetatable(classe) and false) then
		local ok, atual = pcall(function() return classe[nome] end)
		if not ok or atual == nil then
			classe[nome] = f
		end
	end
end
local function sempre(valor) return function() return valor end end

if ItemType then
	definirSe(ItemType, "getStackSize", function(self) return self:isStackable() and 100 or 1 end)
	definirSe(ItemType, "isQuiver", function(self) return self.getWeaponType and self:getWeaponType() == WEAPON_QUIVER or false end)
	definirSe(ItemType, "getImbuementSlot", sempre(0))
end
if Position then
	definirSe(Position, "toString", function(self) return string.format("(%d, %d, %d)", self.x, self.y, self.z) end)
end
if Container then
	definirSe(Container, "getMaxCapacity", function(self) return self:getCapacity() end)
end
if Creature then
	definirSe(Creature, "getID", function(self) return self:getId() end)
	definirSe(Creature, "isDead", function(self) return self:getHealth() <= 0 end)
	definirSe(Creature, "sendCreatureAppear", sempre(true))
	-- velocidade fixa (boss Goshnar's Greed): muda a velocidade ate o valor pedido
	definirSe(Creature, "setSpeed", function(self, valor)
		return self:changeSpeed((valor or 0) - self:getSpeed())
	end)
	TRAVA_DIRECAO_CANARY = TRAVA_DIRECAO_CANARY or {}
	definirSe(Creature, "setDirectionLocked", function(self, v) TRAVA_DIRECAO_CANARY[self:getId()] = v or nil return true end)
	definirSe(Creature, "isDirectionLocked", function(self) return TRAVA_DIRECAO_CANARY[self:getId()] == true end)
end
if MonsterType then
	definirSe(MonsterType, "getTypeName", function(self) return self:getName() end)
	definirSe(MonsterType, "bossRace", sempre(""))
	definirSe(MonsterType, "isForgeCreature", sempre(false))
	definirSe(MonsterType, "BestiaryStars", sempre(0))
	definirSe(MonsterType, "Bestiaryrace", sempre(0))
	definirSe(MonsterType, "BestiarytoKill", sempre(0))
end
if Monster then
	definirSe(Monster, "getMonsterForgeClassification", sempre(FORGE_NORMAL_MONSTER or 0))
	definirSe(Monster, "isForgeable", sempre(false))
	definirSe(Monster, "getTimeToChangeFiendish", sempre(0))
	definirSe(Monster, "clearFiendishStatus", sempre(true))
	definirSe(Monster, "immune", sempre(false))
	for _, nome in ipairs({"addReflectElement", "hazard", "hazardCrit", "hazardDodge", "hazardDamageBoost",
		"hazardDefenseBoost", "criticalChance", "criticalDamage", "addAttackSpell"}) do
		definirSe(Monster, nome, sempre(true))
	end
end
if Item then
	definirSe(Item, "setOwner", sempre(true))
	definirSe(Item, "canReceiveAutoCarpet", sempre(false))
end
if Player then
	-- raids contam jogadores ativos: sem o tempo parado do Canary, todo jogador online conta
	definirSe(Player, "getIdleTime", sempre(0))
	definirSe(Player, "getCharmChance", sempre(0))
	definirSe(Player, "getCharmMonsterType", sempre(nil))
	definirSe(Player, "getForgeDusts", sempre(0))
	definirSe(Player, "addForgeDusts", sempre(true))
	definirSe(Player, "getForgeDustLevel", sempre(100))
	definirSe(Player, "getLoyaltyPoints", sempre(0))
	definirSe(Player, "getLoyaltyBonus", sempre(0))
	definirSe(Player, "getVipTime", sempre(0))
	definirSe(Player, "getGrindingXpBoost", sempre(0))
	for _, nome in ipairs({"setLoyaltyBonus", "setLoyaltyTitle", "setHazardSystemPoints", "updateConcoction",
		"addAnimusMastery", "openForge"}) do
		definirSe(Player, nome, sempre(true))
	end
end

-- FolgaCoins (FOC): a moeda do FolgaOt, guardada na conta (accounts.coins, igual ao FolgaOt antigo) e
-- valendo para todos os personagens dela. As "tibia coins" e "transferable coins" do Canary sao a mesma FOC.
FOLGACOINS = FOLGACOINS or {}
function FOLGACOINS.saldo(accountId)
	local r = db.storeQuery("SELECT `coins` FROM `accounts` WHERE `id` = " .. tonumber(accountId))
	if not r then
		return 0
	end
	local v = result.getNumber(r, "coins")
	result.free(r)
	return v
end
function FOLGACOINS.adicionar(accountId, quantidade)
	quantidade = math.floor(tonumber(quantidade) or 0)
	if quantidade == 0 then
		return true
	end
	if quantidade < 0 then
		return FOLGACOINS.remover(accountId, -quantidade)
	end
	return db.query(string.format("UPDATE `accounts` SET `coins` = `coins` + %d WHERE `id` = %d", quantidade, tonumber(accountId)))
end
function FOLGACOINS.remover(accountId, quantidade)
	quantidade = math.floor(tonumber(quantidade) or 0)
	if quantidade <= 0 then
		return true
	end
	if FOLGACOINS.saldo(accountId) < quantidade then
		return false
	end
	return db.query(string.format("UPDATE `accounts` SET `coins` = `coins` - %d WHERE `id` = %d AND `coins` >= %d",
		quantidade, tonumber(accountId), quantidade))
end
if Player then
	function Player.getFolgaCoins(self) return FOLGACOINS.saldo(self:getAccountId()) end
	function Player.addFolgaCoins(self, n) return FOLGACOINS.adicionar(self:getAccountId(), n) end
	function Player.removeFolgaCoins(self, n) return FOLGACOINS.remover(self:getAccountId(), n) end
	Player.getTibiaCoins, Player.getTransferableCoins = Player.getFolgaCoins, Player.getFolgaCoins
	Player.addTibiaCoins, Player.addTransferableCoins = Player.addFolgaCoins, Player.addFolgaCoins
	Player.removeTibiaCoins, Player.removeTransferableCoins = Player.removeFolgaCoins, Player.removeFolgaCoins
end

-- grupos do Canary (mesmos ids do data/XML/groups.xml)
GROUP_TYPE_NONE, GROUP_TYPE_NORMAL, GROUP_TYPE_TUTOR = GROUP_TYPE_NONE or 0, GROUP_TYPE_NORMAL or 1, GROUP_TYPE_TUTOR or 2
GROUP_TYPE_SENIORTUTOR, GROUP_TYPE_GAMEMASTER = GROUP_TYPE_SENIORTUTOR or 3, GROUP_TYPE_GAMEMASTER or 4
GROUP_TYPE_COMMUNITYMANAGER, GROUP_TYPE_GOD = GROUP_TYPE_COMMUNITYMANAGER or 5, GROUP_TYPE_GOD or 6

-- VIP do FolgaOt (como no FolgaOt antigo): fica na conta (accounts.vip_ate = fim em segundos) e vale para todos os
-- personagens dela. Comandos e vantagens em data/scripts/sistemas/vip_lootfoc.lua; os NPCs de barco nao cobram do VIP.
FOLGAOT_VIP = FOLGAOT_VIP or {
	pacotes = {{dias = 30, preco = 30}, {dias = 90, preco = 80}}, -- dias e preco em FOC
	bonusExp = 30,        -- % a mais de experiencia de monstros
	viagemGratis = true,  -- NPCs de barco/tapete nao cobram
	recompensa = {gold = 20000, pocoes = 30, cada = 7, coinsExtra = 5}, -- !vip recompensa (uma por dia por conta)
}
FOLGAOT_VIP.cache = FOLGAOT_VIP.cache or {}
function FOLGAOT_VIP.fim(accountId, semCache)
	local c = FOLGAOT_VIP.cache[accountId]
	if c and not semCache and os.time() - c.quando < 60 then
		return c.fim
	end
	local fim = 0
	local r = db.storeQuery("SELECT `vip_ate` FROM `accounts` WHERE `id` = " .. tonumber(accountId))
	if r then
		fim = result.getNumber(r, "vip_ate")
		result.free(r)
	end
	FOLGAOT_VIP.cache[accountId] = {fim = fim, quando = os.time()}
	return fim
end
function FOLGAOT_VIP.adicionar(accountId, dias)
	local ok = db.query(string.format("UPDATE `accounts` SET `vip_ate` = GREATEST(`vip_ate`, %d) + %d WHERE `id` = %d",
		os.time(), math.floor(dias * 86400), tonumber(accountId)))
	FOLGAOT_VIP.cache[accountId] = nil
	return ok
end
if Player then
	function Player.isVip(self) return FOLGAOT_VIP.fim(self:getAccountId()) > os.time() end
	function Player.getVipTime(self) return FOLGAOT_VIP.fim(self:getAccountId()) end
	function Player.getVipDays(self)
		local resto = FOLGAOT_VIP.fim(self:getAccountId()) - os.time()
		return resto > 0 and math.ceil(resto / 86400) or 0
	end
end

LIGHT_STATE_DAY = LIGHT_STATE_DAY or 0
LIGHT_STATE_NIGHT = LIGHT_STATE_NIGHT or 1
LIGHT_STATE_SUNSET = LIGHT_STATE_SUNSET or 2
LIGHT_STATE_SUNRISE = LIGHT_STATE_SUNRISE or 3

-- periodo do dia pelo relogio do Tibia (mesmos limites do game.h: 06:00, 08:00, 18:00, 20:00)
function periodoDoDiaCanary()
	local t = getWorldTime()
	if t >= 360 and t < 480 then
		return LIGHT_STATE_SUNRISE
	elseif t >= 480 and t < 1080 then
		return LIGHT_STATE_DAY
	elseif t >= 1080 and t < 1200 then
		return LIGHT_STATE_SUNSET
	end
	return LIGHT_STATE_NIGHT
end

if TalkAction and not TalkAction.groupType then
	-- Canary: "normal" = qualquer jogador; outro grupo = so equipe
	function TalkAction.groupType(self, grupo)
		if grupo ~= "normal" and self.access then
			self:access(true)
		end
		return true
	end
end

if Item and not Item.setDuration then
	-- item:setDuration(minDuration, maxDuration = 0, decayTo = 0, showDuration = true) - duracao em segundos
	function Item.setDuration(self, minimo, maximo)
		local duracao = minimo or 0
		if maximo and maximo > duracao then
			duracao = math.random(duracao, maximo)
		end
		return self:setAttribute(ITEM_ATTRIBUTE_DURATION, duracao * 1000)
	end
end

if Game and not Game.getSoulCoreItems then
	local soulCores
	function Game.getSoulCoreItems()
		if not soulCores then
			soulCores = {}
			for id = 40000, 65000 do
				local it = ItemType(id)
				if it and it:getId() == id and it:getName():sub(-10) == " soul core" then
					soulCores[#soulCores + 1] = it
				end
			end
		end
		return soulCores
	end
end

-- O login do Canary chama DailyReward.init; o FolgaOt tem a recompensa diaria propria (sistemas/recompensa_diaria.lua)
DailyReward = DailyReward or {}
DailyReward.init = DailyReward.init or function() end
