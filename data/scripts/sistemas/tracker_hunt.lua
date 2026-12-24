--[[
	FolgaOt - dados do Analytics oficial do cliente (modules/game_analyser: Hunting, Loot, Supply, Impact, Input,
	Drop Tracker) pelo opcode 222 (cliente/mods/folgaot_janelas). O protocolo 8.60 nao tem as mensagens de tracker
	do Tibia atual; aqui o servidor junta os eventos e manda um lote por segundo:
	  - dano causado em monstros e recebido de monstros, com o elemento (data/scripts/sistemas/combate.lua chama);
	  - cura feita pelo jogador;
	  - morte de monstro com o que caiu no corpo (Drop Tracker);
	  - loot pego do corpo (arrastado para a mochila ou pelo autoloot da LootFOC);
	  - suprimentos: pocoes e comida (player:updateSupplyTracker), cargas de runa e municao (player:pegarSuprimentos,
	    contadas no C++).
	O valor do loot e dos suprimentos o cliente calcula com os precos de NPC dos graficos do Tibia 15.25.
	O onDropLoot daqui roda com indice 9: depois do loot extra (boosted, calendario, prey, gemas, indice 0) e antes
	do autoloot (vip_lootfoc.lua, indice 10).
]]

local OPCODE = 222
local MAX_IMPACTO = 80 -- eventos de dano/cura por segundo por jogador

TRACKER_HUNT = TRACKER_HUNT or {}
local filas = {}

local ELEMENTO = {
	[COMBAT_PHYSICALDAMAGE] = 0, [COMBAT_FIREDAMAGE] = 1, [COMBAT_EARTHDAMAGE] = 2, [COMBAT_ENERGYDAMAGE] = 3,
	[COMBAT_ICEDAMAGE] = 4, [COMBAT_HOLYDAMAGE] = 5, [COMBAT_DEATHDAMAGE] = 6, [COMBAT_HEALING] = 7,
	[COMBAT_DROWNDAMAGE] = 8, [COMBAT_LIFEDRAIN] = 9, [COMBAT_MANADRAIN] = 10,
}

local function fila(player)
	local cid = player:getId()
	local f = filas[cid]
	if not f then
		f = {imp = {}, loot = {}, kill = {}, sup = {}}
		filas[cid] = f
	end
	return f
end

local function impacto(player, tipo, valor, elemento, nome)
	if not player or valor <= 0 then
		return
	end
	local f = fila(player)
	if #f.imp < MAX_IMPACTO then
		f.imp[#f.imp + 1] = {tipo, math.floor(valor), elemento or 0, nome or ""}
	end
end

function TRACKER_HUNT.causado(player, valor, tipo)
	impacto(player, 1, valor, ELEMENTO[tipo] or 0)
end

function TRACKER_HUNT.recebido(player, valor, tipo, atacante)
	impacto(player, 2, valor, ELEMENTO[tipo] or 0, atacante and atacante:getName() or "")
end

function TRACKER_HUNT.cura(player, valor)
	impacto(player, 0, valor, 7)
end

function TRACKER_HUNT.loot(player, id, quantidade)
	if not player or not id or id == 0 then
		return
	end
	local f = fila(player)
	f.loot[#f.loot + 1] = {id, math.max(1, quantidade or 1), ItemType(id):getName()}
end

function TRACKER_HUNT.suprimento(player, id, quantidade)
	if not player or not id or id == 0 then
		return
	end
	local f = fila(player)
	f.sup[id] = (f.sup[id] or 0) + (quantidade or 1)
end

-- pocoes e comida (scripts do Canary chamam antes de gastar o item)
function Player.updateSupplyTracker(self, item)
	if item then
		TRACKER_HUNT.suprimento(self, item:getId(), 1)
	end
	return true
end

-- ------------------------------------------------------------------ morte de monstro (Drop Tracker)
local morte = EventCallback
morte.onDropLoot = function(monster, corpse)
	if not corpse or not corpse:isContainer() then
		return
	end
	local player = Player(corpse:getCorpseOwner())
	if not player then
		return
	end
	local itens = {}
	for i = 0, corpse:getSize() - 1 do
		local item = corpse:getItem(i)
		if item then
			itens[#itens + 1] = {item:getId(), item:getCount()}
		end
	end
	local o = monster:getOutfit() or {}
	local f = fila(player)
	if #f.kill < 30 then
		f.kill[#f.kill + 1] = {n = monster:getName(), o = {o.lookType or 0, o.lookHead or 0, o.lookBody or 0, o.lookLegs or 0,
			o.lookFeet or 0, o.lookAddons or 0}, i = itens}
	end
end
morte:register(9) -- depois do loot extra (indice 0) e antes do autoloot (vip_lootfoc.lua, indice 10)

-- ------------------------------------------------------------------ loot pego do corpo
local function chamar(obj, metodo)
	local ok, r = pcall(function() return obj[metodo](obj) end)
	return ok and r or nil
end

-- o container (ou um container dentro dele) e um corpo caido no chao?
local function ehCorpo(cilindro)
	if not cilindro or not chamar(cilindro, "isContainer") then
		return false
	end
	local raiz = cilindro
	for _ = 1, 10 do
		local pai = chamar(raiz, "getParent")
		if not pai or not chamar(pai, "isContainer") then
			break
		end
		raiz = pai
	end
	-- corpo de monstro morto por jogador (o servidor marca o dono) ou item marcado como corpo no items.xml
	local dono = chamar(raiz, "getCorpseOwner")
	return (dono ~= nil and dono ~= 0) or ItemType(raiz:getId()):isCorpse()
end

-- o destino fica com o jogador (inventario ou mochila dele)?
local function comJogador(player, cilindro)
	if not cilindro then
		return false
	end
	if chamar(cilindro, "isPlayer") then
		return cilindro:getId() == player:getId()
	end
	local topo = chamar(cilindro, "getTopParent")
	return topo ~= nil and chamar(topo, "isPlayer") and topo:getId() == player:getId() or false
end

local mover = EventCallback
mover.onItemMoved = function(player, item, count, fromPosition, toPosition, fromCylinder, toCylinder)
	if ehCorpo(fromCylinder) and comJogador(player, toCylinder) then
		local id = item and chamar(item, "getId")
		if id then
			TRACKER_HUNT.loot(player, id, count)
		end
	end
end
mover:register()

-- ------------------------------------------------------------------ envio (um lote por segundo)
local envio = GlobalEvent("FolgaOtTrackerHunt")
function envio.onThink(interval)
	for _, player in ipairs(Game.getPlayers()) do
		local gastos = player:pegarSuprimentos()
		if gastos and next(gastos) then
			for id, n in pairs(gastos) do
				TRACKER_HUNT.suprimento(player, id, n)
			end
		end
	end
	for cid, f in pairs(filas) do
		local player = Player(cid)
		if player and (#f.imp > 0 or #f.loot > 0 or #f.kill > 0 or next(f.sup)) then
			local sup = {}
			for id, n in pairs(f.sup) do
				sup[#sup + 1] = {id, n}
			end
			enviarJanela(player, OPCODE, "lote", {imp = f.imp, loot = f.loot, kill = f.kill, sup = sup})
		end
		filas[cid] = nil
	end
	return true
end
envio:interval(1000)
envio:register()
