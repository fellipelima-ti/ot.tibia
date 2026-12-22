-- FolgaOt - Hireling (ajudante da casa). Criado pelo servidor nas casas (data/scripts/sistemas/hirelings.lua).
-- Faz de tudo: banqueiro ({saldo}, {depositar} 1000 / tudo, {sacar} 1000), vendedor de suprimentos ({trade}),
-- comprador de loot ({vender loot} da LootFOC ou {vender mochila}, precos do Mercador de Loot) e cozinheiro (os gourmet
-- dishes estao no {trade}: +skill, haste, cura e mana por 1 hora).
if not FOLGAOT_PRECOS_LOOT then
	dofile("data/lib/folgaot/precos_loot.lua")
end

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)
NpcSystem.parseParameters(npcHandler)

function onCreatureAppear(cid)              npcHandler:onCreatureAppear(cid)            end
function onCreatureDisappear(cid)           npcHandler:onCreatureDisappear(cid)         end
function onCreatureSay(cid, type, msg)      npcHandler:onCreatureSay(cid, type, msg)    end
function onThink()                          npcHandler:onThink()                        end

local PRECOS = FOLGAOT_PRECOS_LOOT or {}
local LOOTFOC_ACTION = 47600
local pendente = {}

local function formatar(n)
	local s = tostring(math.floor(n))
	while true do
		local novo, k = s:gsub("^(%d+)(%d%d%d)", "%1.%2")
		s = novo
		if k == 0 then break end
	end
	return s
end

-- ----------------------------------------------------------------- loja (suprimentos e pratos)
local shopModule = ShopModule:new()
npcHandler:addModule(shopModule)
local VENDE = {
	{"health potion", 266, 50}, {"mana potion", 268, 56}, {"strong health potion", 236, 115}, {"strong mana potion", 237, 93},
	{"great health potion", 239, 225}, {"great mana potion", 238, 144}, {"great spirit potion", 7642, 228},
	{"ultimate health potion", 7643, 379}, {"ultimate mana potion", 23373, 438}, {"ultimate spirit potion", 23374, 438},
	{"supreme health potion", 23375, 625},
	{"sudden death rune", 3155, 135}, {"great fireball rune", 3191, 57}, {"avalanche rune", 3161, 57},
	{"thunderstorm rune", 3202, 52}, {"stone shower rune", 3175, 37}, {"ultimate healing rune", 3160, 175},
	{"magic wall rune", 3180, 116}, {"paralyse rune", 3165, 700},
	{"ham", 3582, 8}, {"meat", 3577, 5}, {"brown mushroom", 3725, 10},
	{"roasted wyvern wings", 29408, 15000}, {"carrot pie", 29409, 15000}, {"tropical marinated tiger", 29410, 15000},
	{"delicatessen salad", 29411, 15000}, {"chilli con carniphila", 29412, 10000}, {"carrion casserole", 29414, 5000},
	{"consecrated beef", 29415, 5000},
}
for _, v in ipairs(VENDE) do
	shopModule:addBuyableItem({v[1]}, v[2], v[3], 1, v[1])
end

-- ----------------------------------------------------------------- compra de loot (como o Mercador de Loot)
local function vendavel(item)
	return PRECOS[item:getId()] and not item:isContainer() and not item:hasAttribute(ITEM_ATTRIBUTE_NAME)
end

local function juntar(container, lista, pularLootFoc, prof)
	if prof > 6 then return end
	for i = 0, container:getSize() - 1 do
		local item = container:getItem(i)
		if item then
			if item:isContainer() then
				if not (pularLootFoc and item:getActionId() == LOOTFOC_ACTION) then
					juntar(item, lista, pularLootFoc, prof + 1)
				end
			elseif vendavel(item) then
				lista[#lista + 1] = item
			end
		end
	end
end

local function orcamento(player, onde)
	local lista = {}
	if onde == "loot" then
		local bolsa = player:getSlotItem(CONST_SLOT_LOOTFOC)
		if not bolsa or not bolsa:isContainer() then
			return nil, "Voce nao tem a LootFOC. Diga {vender mochila}."
		end
		juntar(bolsa, lista, false, 0)
	else
		local mochila = player:getSlotItem(CONST_SLOT_BACKPACK)
		if not mochila or not mochila:isContainer() then
			return nil, "Voce nao esta com mochila."
		end
		juntar(mochila, lista, true, 0)
	end
	local total, qtd = 0, 0
	for _, item in ipairs(lista) do
		total = total + PRECOS[item:getId()] * item:getCount()
		qtd = qtd + item:getCount()
	end
	if qtd == 0 then
		return nil, "Nao achei nada que eu compre ai."
	end
	return {lista = lista, total = total, qtd = qtd}
end

local function creatureSayCallback(cid, type, msg)
	if not npcHandler:isFocused(cid) then
		return false
	end
	local player = Player(cid)
	local texto = msg:lower()

	-- banco
	if texto == "saldo" or texto == "balance" then
		npcHandler:say("Seu saldo no banco: " .. formatar(player:getBankBalance()) .. " gold.", cid)
		return true
	end
	local dep = texto:match("^depositar%s+(.+)$") or texto:match("^deposit%s+(.+)$")
	if dep then
		local valor = (dep == "tudo" or dep == "all") and player:getMoney() or math.floor(tonumber(dep) or 0)
		if valor <= 0 or not player:removeMoney(valor) then
			npcHandler:say("Voce nao tem esse dinheiro com voce.", cid)
		else
			player:setBankBalance(player:getBankBalance() + valor)
			npcHandler:say("Depositei " .. formatar(valor) .. " gold. Saldo: " .. formatar(player:getBankBalance()) .. ".", cid)
		end
		return true
	end
	local saq = texto:match("^sacar%s+(.+)$") or texto:match("^withdraw%s+(.+)$")
	if saq then
		local valor = math.floor(tonumber(saq) or 0)
		if valor <= 0 or player:getBankBalance() < valor then
			npcHandler:say("Seu saldo nao chega a isso.", cid)
		else
			player:setBankBalance(player:getBankBalance() - valor)
			player:addMoney(valor)
			npcHandler:say("Aqui estao " .. formatar(valor) .. " gold. Saldo: " .. formatar(player:getBankBalance()) .. ".", cid)
		end
		return true
	end

	-- compra de loot
	if texto:find("vender loot") or texto:find("vender mochila") then
		local o, erro = orcamento(player, texto:find("mochila") and "mochila" or "loot")
		if not o then
			npcHandler:say(erro, cid)
			return true
		end
		pendente[cid] = o
		npcHandler:say(string.format("Compro %d itens por %s gold (vai para o banco). Fechado? ({sim})", o.qtd, formatar(o.total)), cid)
		npcHandler.topic[cid] = 1
		return true
	end
	if npcHandler.topic[cid] == 1 then
		npcHandler.topic[cid] = 0
		local o = pendente[cid]
		pendente[cid] = nil
		if (texto == "sim" or texto == "yes") and o then
			local total, qtd = 0, 0
			for _, item in ipairs(o.lista) do
				if item:getParent() and vendavel(item) and item:getTopParent() == player then
					local valor, n = PRECOS[item:getId()] * item:getCount(), item:getCount()
					if item:remove() then total, qtd = total + valor, qtd + n end
				end
			end
			player:setBankBalance(player:getBankBalance() + total)
			npcHandler:say(string.format("Negocio fechado: %d itens por %s gold.", qtd, formatar(total)), cid)
		else
			npcHandler:say("Tudo bem.", cid)
		end
		return true
	end
	return true
end

npcHandler:setMessage(MESSAGE_GREET, "Ola, |PLAYERNAME|! Sou o ajudante desta casa: {saldo}, {depositar} / {sacar}, {trade} (pocoes, runas e pratos), {vender loot} ou {vender mochila}.")
npcHandler:setMessage(MESSAGE_FAREWELL, "Ate logo!")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Ate logo!")
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
