--[[
	Funcoes de jogador, vocacao e NPC que os scripts do Canary usam e o TFS 1.5 nao tem.
	O que existe no Tibia atual mas nao no 8.60 (store inbox, icones, familiar...) responde "nao tem" sem dar erro;
	o que da para guardar (montarias compradas, pontos de tarefa) fica no KV do jogador (data/lib/canary/kv.lua).
]]

-- constantes do Bestiario e do Bosstiary (Canary: creatures_definitions.hpp e io_bosstiary.hpp)
local RACAS = {"AMPHIBIC", "AQUATIC", "BIRD", "CONSTRUCT", "DEMON", "DRAGON", "ELEMENTAL", "FEY", "GIANT", "HUMAN", "HUMANOID",
	"LYCANTHROPE", "MAGICAL", "MAMMAL", "PLANT", "REPTILE", "SLIME", "UNDEAD", "VERMIN", "EXTRA_DIMENSIONAL", "INKBORN"}
BESTY_RACE_NONE = BESTY_RACE_NONE or 0
for i, nome in ipairs(RACAS) do
	_G["BESTY_RACE_" .. nome] = _G["BESTY_RACE_" .. nome] or i
end
RARITY_BANE = RARITY_BANE or 0
RARITY_ARCHFOE = RARITY_ARCHFOE or 1
RARITY_NEMESIS = RARITY_NEMESIS or 2

if not Player then
	return
end

local function definir(classe, nome, f)
	if classe and not rawget(classe, nome) then
		classe[nome] = f
	end
end

-- vocacao
definir(Vocation, "getBaseId", function(self)
	local d = self:getDemotion()
	if d and d:getId() ~= 0 then
		return d:getId()
	end
	return self:getId()
end)
definir(Player, "isPromoted", function(self)
	local v = self:getVocation()
	local d = v and v:getDemotion()
	return d ~= nil and d:getId() ~= 0 and d:getId() ~= v:getId()
end)

-- coisas do Tibia atual que o 8.60 nao tem
definir(Player, "getStoreInbox", function() return nil end)
definir(Player, "sendBlessStatus", function() return true end)
definir(Player, "setIcon", function() return true end)
definir(Player, "removeIcon", function() return true end)
definir(Player, "getIcon", function() return nil end)
definir(Player, "isVip", function() return false end)
definir(Player, "getVipDays", function() return 0 end)
definir(Player, "hasFamiliar", function() return false end)
definir(Player, "addFamiliar", function() return false end)
definir(Player, "getFamiliarLooktype", function() return 0 end)
definir(Player, "setFamiliarLooktype", function() return true end)
definir(Player, "removeFamiliar", function() return true end)
definir(Player, "openStore", function() return true end)
definir(Player, "openMarket", function() return true end)
definir(Player, "openStash", function() return true end)
definir(Player, "getStashCount", function() return 0 end)
-- travar o movimento (quests do Canary e namelock): o TFS nao tem; o jogador continua andando
definir(Player, "setMoveLocked", function() return true end)
definir(Player, "isMoveLocked", function() return false end)
definir(Player, "canReceiveLoot", function() return true end)
definir(Player, "getTransferableCoins", function() return 0 end)
definir(Player, "getOfflineTrainingSkill", function() return -1 end)
definir(Player, "setOfflineTrainingSkill", function() return true end)
definir(Player, "sendBosstiaryCooldownTimer", function() return true end)
definir(Player, "updateSupplyTracker", function() return true end)
definir(Player, "setSpecialContainersAvailable", function() return true end)
definir(Player, "getPronoun", function(self) return self:getSex() == PLAYERSEX_FEMALE and "she" or "he" end)
definir(Player, "hasGroupFlag", function(self, flag) return self:getGroup():hasFlag(flag) end)
definir(Player, "getFreeBackpackSlots", function(self)
	local bp = self:getSlotItem(CONST_SLOT_BACKPACK)
	return bp and bp:isContainer() and (bp:getCapacity() - bp:getSize()) or 0
end)

-- montarias: o 8.60 nao desenha montaria; a compra fica guardada para quando o cliente tiver (etapa 8)
definir(Player, "hasMount", function(self, id) return self:kv():scoped("montarias"):get(tostring(id)) == true end)
definir(Player, "addMount", function(self, id) self:kv():scoped("montarias"):set(tostring(id), true) return true end)
definir(Player, "removeMount", function(self, id) self:kv():scoped("montarias"):remove(tostring(id)) return true end)

-- pontos de tarefa (Hunting Tasks) guardados no KV
definir(Player, "getTaskHuntingPoints", function(self) return self:kv():scoped("tarefas"):get("pontos") or 0 end)
definir(Player, "addTaskHuntingPoints", function(self, n) local k = self:kv():scoped("tarefas") k:set("pontos", (k:get("pontos") or 0) + n) return true end)
definir(Player, "removeTaskHuntingPoints", function(self, n)
	local k = self:kv():scoped("tarefas")
	local atual = k:get("pontos") or 0
	if atual < n then return false end
	k:set("pontos", atual - n)
	return true
end)

-- NPC: moeda da loja
if Npc then
	definir(Npc, "getCurrency", function() return ITEM_GOLD_COIN end)
end
