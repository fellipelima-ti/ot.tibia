--[[
	OT Tibia - roda os NPCs do Canary (opentibiabr) no TFS 1.5 (importados por tools/importar_npcs_canary.py)

	Os NPCs do Canary usam a mesma base de dialogo do TFS (KeywordHandler, NpcHandler, modulos), mas chamam tudo com
	(npc, creature) e usam funcoes que o nosso servidor nao tem. Aqui:
	  - a biblioteca de NPC do Canary (data/npc/lib/canary/) e carregada num ambiente proprio (CanaryNpc.base), para nao
	    mexer na biblioteca dos nossos NPCs (KeywordHandler, NpcHandler etc. continuam os nossos para eles);
	  - cada NPC convertido roda num ambiente filho do CanaryNpc.base;
	  - Game.createNpcType e os metodos do Canary (npc:setPlayerInteraction, npc:isInTalkRange, npc:openShopWindow com a
	    loja do npcConfig.shop...) sao imitados;
	  - CanaryNpc.ligar() cria as funcoes que o TFS chama (onCreatureAppear, onCreatureSay, onThink...).
]]

if CanaryNpc then
	return
end

CanaryNpc = {interacoes = {}, lojas = {}}
local C = CanaryNpc

-- nomes que a biblioteca do Canary so define se estiverem vazios (os nossos NPCs tem os deles)
local BLOQUEADOS = {NpcHandler = true, KeywordHandler = true, Modules = true, NpcDialog = true}

C.base = setmetatable({}, {__index = function(_, k)
	if BLOQUEADOS[k] then
		return nil
	end
	return _G[k]
end})
local B = C.base

-- ------------------------------------------------------------------ funcoes do Canary que o TFS nao tem
B.logger = {
	error = function(fmt, ...) print("[NPC Canary] " .. tostring(fmt)) end,
	warn = function(fmt, ...) print("[NPC Canary] " .. tostring(fmt)) end,
	info = function() end,
	debug = function() end,
	trace = function() end,
}
B.NpcDialogProfessionByName = {}
B.SPEECHBUBBLE_NONE, B.SPEECHBUBBLE_NORMAL, B.SPEECHBUBBLE_TRADE, B.SPEECHBUBBLE_QUEST = 0, 1, 2, 3
B.SPEECHBUBBLE_COMPASS, B.SPEECHBUBBLE_NORMAL2, B.SPEECHBUBBLE_NORMAL3, B.SPEECHBUBBLE_HIRELING = 4, 5, 6, 7
B.getFormattedWorldTime = getFormattedWorldTime or function()
	local t = getWorldTime and getWorldTime() or 0
	return string.format("%02d:%02d", math.floor(t / 60), t % 60)
end
B.Blessings = Blessings or {
	getBlessingCost = function(level) return 2000 + math.max(0, level - 30) * 200 end,
	getPvpBlessingCost = function(level) return 2000 + math.max(0, level - 30) * 200 end,
}
B.MsgContains = function(message, keyword)
	return msgcontains(message, keyword)
end

if not string.titleCase then
	string.titleCase = function(str)
		return (str:gsub("(%a)([%w_']*)", function(first, rest) return first:upper() .. rest:lower() end))
	end
end
B.DATA_DIRECTORY = "data"
B.IsTravelFree = function() return false end

local function idDe(c)
	if type(c) == "number" then
		return c
	end
	return c and c:getId() or 0
end

-- interacao (foco) com varios jogadores ao mesmo tempo
local function inter(npc)
	local id = npc:getId()
	C.interacoes[id] = C.interacoes[id] or {}
	return C.interacoes[id]
end

local function focar(npc)
	for pid in pairs(inter(npc)) do
		if Player(pid) then
			doNpcSetCreatureFocus(pid)
			return
		end
	end
	doNpcSetCreatureFocus(0)
end

function Npc.isInteractingWithPlayer(self, player)
	return inter(self)[idDe(player)] ~= nil
end

function Npc.setPlayerInteraction(self, player, topic)
	inter(self)[idDe(player)] = topic or 0
	focar(self)
	return true
end

function Npc.removePlayerInteraction(self, player)
	inter(self)[idDe(player)] = nil
	focar(self)
	return true
end

function Npc.isInTalkRange(self, pos, range)
	local p = self:getPosition()
	range = range or 4
	return pos and pos.z == p.z and math.abs(pos.x - p.x) <= range and math.abs(pos.y - p.y) <= range
end

function Npc.turnToCreature(self, creature)
	local c = type(creature) == "number" and Creature(creature) or creature
	if not c then
		return false
	end
	local a, b = self:getPosition(), c:getPosition()
	local dx, dy = b.x - a.x, b.y - a.y
	local d
	if math.abs(dx) > math.abs(dy) then
		d = dx > 0 and DIRECTION_EAST or DIRECTION_WEST
	else
		d = dy > 0 and DIRECTION_SOUTH or DIRECTION_NORTH
	end
	self:setDirection(d)
	return true
end

function Npc.isMerchant(self)
	local l = C.lojas[self:getName():lower()]
	return l ~= nil and #l > 0
end

-- loja do Canary (npcConfig.shop) na janela de trade do TFS
-- item com storageKey/storageValue (ex.: trofeus do Grizzly Adams por rank) so aparece e so negocia com quem tem o storage
local function liberado(player, it)
	if not it.storageKey or not it.storageValue then return true end
	return player ~= nil and player:getStorageValue(it.storageKey) >= it.storageValue
end

local function comprar(cid, itemid, subType, amount, ignoreCap, inBackpacks)
	local player = Player(cid)
	local npc = Npc()
	local loja = npc and C.lojas[npc:getName():lower()] or {}
	local item
	for _, it in ipairs(loja) do
		if it.id == itemid and (it.buy or 0) > 0 and liberado(player, it) then item = it break end
	end
	if not player or not item then
		return false
	end
	local total = amount * item.buy
	if player:getTotalMoney() < total then
		player:sendCancelMessage("You don't have enough money.")
		return false
	end
	local feitos = doNpcSellItem(cid, itemid, amount, item.subType or 1, ignoreCap, inBackpacks, ITEM_BACKPACK or 2854)
	if feitos < amount then
		player:sendCancelMessage(feitos == 0 and "You do not have enough capacity or room." or "You do not have enough capacity for all items.")
		if feitos == 0 then
			return false
		end
	end
	player:removeTotalMoney(feitos * item.buy)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("Bought %dx %s for %d gold.", feitos, item.name, feitos * item.buy))
	return true
end

local function vender(cid, itemid, subType, amount, ignoreEquipped)
	local player = Player(cid)
	local npc = Npc()
	local loja = npc and C.lojas[npc:getName():lower()] or {}
	local item
	for _, it in ipairs(loja) do
		if it.id == itemid and (it.sell or 0) > 0 and liberado(player, it) then item = it break end
	end
	if not player or not item then
		return false
	end
	if not ItemType(itemid):isFluidContainer() then
		subType = -1
	end
	if not player:removeItem(itemid, amount, subType, ignoreEquipped) then
		player:sendCancelMessage("You do not have this object.")
		return false
	end
	player:addMoney(amount * item.sell)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("Sold %dx %s for %d gold.", amount, item.name, amount * item.sell))
	return true
end

local abrirOriginal = Npc.openShopWindow
function Npc.openShopWindow(self, player, ...)
	if type(player) == "userdata" and select("#", ...) == 0 then
		local loja = C.lojas[self:getName():lower()]
		if not loja or #loja == 0 then
			return false
		end
		local visivel = {}
		for _, it in ipairs(loja) do
			if liberado(player, it) then
				visivel[#visivel + 1] = it
			end
		end
		return openShopWindow(player:getId(), visivel, comprar, vender)
	end
	return abrirOriginal(self, player, ...)
end

local fecharOriginal = Npc.closeShopWindow
function Npc.closeShopWindow(self, player)
	if fecharOriginal then
		return fecharOriginal(self, idDe(player))
	end
	return closeShopWindow and closeShopWindow(idDe(player))
end

if not Player.removeMoneyBank then
	function Player.removeMoneyBank(self, amount)
		return self:removeTotalMoney(amount)
	end
end
if not Player.kv then
	local vazio = {get = function() return nil end, set = function() return true end, remove = function() return true end}
	vazio.scoped = function() return vazio end
	function Player.kv(self)
		return vazio
	end
end
-- tempo restante em texto ("19 hours, 59 minutes and 58 seconds"), como no Canary
if not string.diff then
	function string.diff(segundos)
		segundos = math.max(0, math.floor(segundos))
		local partes = {}
		for _, u in ipairs({{86400, "day"}, {3600, "hour"}, {60, "minute"}, {1, "second"}}) do
			local n = math.floor(segundos / u[1])
			segundos = segundos - n * u[1]
			if n > 0 then
				partes[#partes + 1] = n .. " " .. u[2] .. (n > 1 and "s" or "")
			end
		end
		if #partes == 0 then
			return "0 seconds"
		end
		local ultimo = table.remove(partes)
		return #partes > 0 and (table.concat(partes, ", ") .. " and " .. ultimo) or ultimo
	end
end

-- ------------------------------------------------------------------ Game.createNpcType
B.Game = setmetatable({}, {__index = Game})
B.Game.createNpcType = function(nome)
	local t = {nome = nome}
	function t.register(self, config)
		self.config = config or {}
		local loja = {}
		for _, s in ipairs(self.config.shop or {}) do
			if s.clientId and (s.buy or s.sell) then
				loja[#loja + 1] = {id = s.clientId, subType = s.count or s.subType or 0, buy = s.buy or 0, sell = s.sell or 0, name = s.itemName or ItemType(s.clientId):getName(),
					storageKey = s.storageKey, storageValue = s.storageValue}
			end
		end
		C.lojas[(self.config.name or nome):lower()] = loja
		return true
	end
	C.atual = t
	return t
end

-- ------------------------------------------------------------------ carrega a biblioteca do Canary no ambiente proprio
for _, arq in ipairs({"npc", "npc_handler", "keyword_handler", "modules", "custom_modules", "bank_system"}) do
	local f, err = loadfile("data/npc/lib/canary/" .. arq .. ".lua")
	if f then
		setfenv(f, B)
		local ok, e = pcall(f)
		if not ok then
			print("[NPC Canary] erro em " .. arq .. ".lua: " .. tostring(e))
		end
	else
		print("[NPC Canary] nao carregou " .. arq .. ".lua: " .. tostring(err))
	end
end

-- storages do Canary (Storage.*): os NPCs rodam num Lua separado do data/scripts, entao carregam aqui tambem
for _, arq in ipairs({"data/lib/canary/storages.lua", "data/lib/canary/compat_canary.lua"}) do
	local ok, erro = pcall(dofile, arq)
	if not ok then
		print("[NPC Canary] nao carregou " .. arq .. ": " .. tostring(erro))
	end
end

-- ambiente de cada NPC convertido
function C.ambiente()
	return setmetatable({}, {__index = B})
end

-- cria as funcoes que o TFS chama no script do NPC, ligadas ao npcType do Canary
function C.ligar(env)
	local t = C.atual
	C.atual = nil
	if not t then
		print("[NPC Canary] script sem Game.createNpcType")
		return
	end
	local function npcAtual()
		return Npc()
	end
	onCreatureAppear = function(cid)
		local c = Creature(cid)
		if t.onAppear and c and c:isPlayer() then t.onAppear(npcAtual(), c) end
	end
	onCreatureDisappear = function(cid)
		local c = Creature(cid)
		local npc = npcAtual()
		if npc then inter(npc)[cid] = nil end
		if t.onDisappear and c then t.onDisappear(npc, c) end
	end
	onCreatureSay = function(cid, tipo, msg)
		local c = Creature(cid)
		if t.onSay and c and c:isPlayer() then t.onSay(npcAtual(), c, tipo, msg) end
	end
	onThink = function()
		if t.onThink then t.onThink(npcAtual(), 1000) end
	end
	onPlayerCloseChannel = function(cid)
		local c = Creature(cid)
		if t.onCloseChannel and c then t.onCloseChannel(npcAtual(), c) end
	end
	onPlayerEndTrade = function(cid)
		local c = Creature(cid)
		if t.onCloseChannel and c then t.onCloseChannel(npcAtual(), c) end
	end
end
