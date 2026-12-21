-- FolgaOt - Mercador de Loot (um perto do templo de cada cidade; o servidor cria ao ligar:
-- data/scripts/sistemas/mercador_loot.lua). Compra de uma vez todo o loot que tem preco
-- (data/lib/folgaot/precos_loot.lua, gerada por tools/gerar_precos_loot.py com os precos dos NPCs).
--   vender loot     vende tudo o que tem preco dentro da LootFOC (todas as paginas)
--   vender mochila  vende tudo o que tem preco dentro da mochila (fora a LootFOC)
--   preco <item>    diz quanto o mercador paga
-- O dinheiro vai para o banco. Itens com nome proprio (raros, de quest) nao sao vendidos.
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
local pendente = {} -- cid -> orcamento

local function vendavel(item)
	return PRECOS[item:getId()] and not item:isContainer() and not item:hasAttribute(ITEM_ATTRIBUTE_NAME)
end

local function ehLootFoc(item)
	return item:isContainer() and item:getActionId() == LOOTFOC_ACTION
end

-- junta os itens com preco de um container (e das bolsas dentro dele; pula a LootFOC quando pedido)
local function juntar(container, lista, pularLootFoc, prof)
	if prof > 6 then
		return
	end
	for i = 0, container:getSize() - 1 do
		local item = container:getItem(i)
		if item then
			if item:isContainer() then
				if not (pularLootFoc and ehLootFoc(item)) then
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
		if not bolsa or not ehLootFoc(bolsa) then
			return nil, "Voce nao tem a LootFOC. Compre na Store ou use {vender mochila}."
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

local function formatar(n)
	local s = tostring(n)
	while true do
		local novo, k = s:gsub("^(%d+)(%d%d%d)", "%1.%2")
		s = novo
		if k == 0 then
			break
		end
	end
	return s
end

local function creatureSayCallback(cid, type, msg)
	if not npcHandler:isFocused(cid) then
		return false
	end
	local player = Player(cid)
	local texto = msg:lower()

	if texto:find("vender loot") or texto:find("vender mochila") or texto:find("sell loot") then
		local onde = texto:find("mochila") and "mochila" or "loot"
		local o, erro = orcamento(player, onde)
		if not o then
			npcHandler:say(erro, cid)
			return true
		end
		pendente[cid] = o
		npcHandler:say(string.format("Achei %d itens que eu compro, por %s gold no total. O dinheiro vai para o seu banco. Fechado? ({sim})",
			o.qtd, formatar(o.total)), cid)
		npcHandler.topic[cid] = 1
		return true
	end

	if npcHandler.topic[cid] == 1 and (texto == "sim" or texto == "yes") then
		npcHandler.topic[cid] = 0
		local o = pendente[cid]
		pendente[cid] = nil
		if not o then
			return true
		end
		local total, qtd = 0, 0
		for _, item in ipairs(o.lista) do
			-- confere de novo (o jogador pode ter mexido nos itens)
			if item:getParent() and vendavel(item) and item:getTopParent() == player then
				local valor = PRECOS[item:getId()] * item:getCount()
				local n = item:getCount()
				if item:remove() then
					total = total + valor
					qtd = qtd + n
				end
			end
		end
		player:setBankBalance(player:getBankBalance() + total)
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
		npcHandler:say(string.format("Negocio fechado: %d itens por %s gold. Seu saldo no banco: %s gold.",
			qtd, formatar(total), formatar(player:getBankBalance())), cid)
		return true
	elseif npcHandler.topic[cid] == 1 then
		npcHandler.topic[cid] = 0
		pendente[cid] = nil
		npcHandler:say("Tudo bem, fica para outra hora.", cid)
		return true
	end

	local nome = texto:match("^pre[c\231]o%s+(.+)$") or texto:match("^pre\195\167o%s+(.+)$")
	if nome then
		local it = ItemType(nome)
		if not it or it:getId() == 0 then
			npcHandler:say("Nao conheco esse item.", cid)
		elseif PRECOS[it:getId()] then
			npcHandler:say(string.format("Pago %s gold por cada %s.", formatar(PRECOS[it:getId()]), it:getName()), cid)
		else
			npcHandler:say("Esse eu nao compro.", cid)
		end
		return true
	end
	return true
end

npcHandler:setMessage(MESSAGE_GREET, "Ola, |PLAYERNAME|! Compro todo o seu loot de uma vez: diga {vender loot} (o que esta na LootFOC) ou {vender mochila}. Para saber o valor de um item: {preco} nome do item.")
npcHandler:setMessage(MESSAGE_FAREWELL, "Volte com mais loot!")
npcHandler:setMessage(MESSAGE_WALKAWAY, "Volte com mais loot!")
npcHandler:setCallback(CALLBACK_MESSAGE_DEFAULT, creatureSayCallback)
npcHandler:addModule(FocusModule:new())
