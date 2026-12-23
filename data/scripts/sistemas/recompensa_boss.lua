--[[
	FolgaOt - recompensa dos bosses (como o Reward Chest do Tibia atual)
	Os bosses marcados com rewardBoss nos arquivos do Canary (data/scripts/monsters, flags) nao soltam loot no corpo:
	cada jogador que causou dano recebe o proprio sorteio do loot do boss. Quem deu mais dano tem mais chance em cada
	item (de 50% da chance normal, para quem deu pouco, ate 100%, para quem deu mais dano), e o bonus de loot do Prey
	nesse boss da um segundo sorteio.
	A recompensa vem numa mochila com o nome do boss: vai para a LootFOC (que nao pesa) e, para quem nao tem, para o
	depot da cidade do personagem. Sem stamina (14 h ou menos), como no Tibia, nao ha recompensa.
	Lista dos bosses: FOLGAOT_BOSSES_RECOMPENSA (montada em data/scripts/lib/register_monster_type.lua).
]]

local MOCHILA = 2854      -- backpack (20 espacos)
local STAMINA_MINIMA = 840 -- minutos (14 h)

local function sortear(mt, fator, rate)
	local itens = {}
	for _, bloco in ipairs(mt:getLoot()) do
		local chance = (bloco.chance or 0) * rate * fator
		if math.random(0, MAX_LOOTCHANCE) < chance then
			local it = ItemType(bloco.itemId)
			local n = 1
			if it:isStackable() then
				n = math.random(1, math.max(1, bloco.maxCount or 1))
			end
			itens[#itens + 1] = {id = bloco.itemId, n = n, sub = bloco.subType, it = it}
		end
	end
	return itens
end

local function novaMochila(nomeBoss)
	local m = Game.createItem(MOCHILA, 1)
	if m then
		m:setAttribute(ITEM_ATTRIBUTE_NAME, "recompensa de " .. nomeBoss)
		m:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, "Sua parte do loot de " .. nomeBoss .. " (" .. os.date("%d/%m/%Y %H:%M") .. ").")
	end
	return m
end

-- poe os itens em mochilas de 20 espacos; devolve a lista de mochilas e o texto do que ganhou
local function embalar(nomeBoss, itens)
	local mochilas, texto = {}, {}
	local atual = novaMochila(nomeBoss)
	if not atual then
		return mochilas, ""
	end
	mochilas[1] = atual
	for _, i in ipairs(itens) do
		local resto = i.n
		while resto > 0 do
			local n = i.it:isStackable() and math.min(100, resto) or 1
			local sub = i.it:isStackable() and n or ((i.it:isFluidContainer() and math.max(0, i.sub or 0)) or nil)
			local item = sub and Game.createItem(i.id, sub) or Game.createItem(i.id, 1)
			if not item then
				break
			end
			if atual:getEmptySlots() == 0 then
				atual = novaMochila(nomeBoss)
				mochilas[#mochilas + 1] = atual
			end
			atual:addItemEx(item, INDEX_WHEREEVER, FLAG_NOLIMIT)
			resto = resto - n
		end
		texto[#texto + 1] = (i.n > 1 and (i.n .. " ") or "") .. (i.n > 1 and i.it:getPluralName() ~= "" and i.it:getPluralName() or i.it:getName())
	end
	return mochilas, table.concat(texto, ", ")
end

local function entregar(player, mochilas)
	local bolsa = folgaotAcharLootFoc and folgaotAcharLootFoc(player)
	local onde
	for _, m in ipairs(mochilas) do
		local foi = false
		if bolsa and folgaotGuardarNaLootFoc then
			foi = folgaotGuardarNaLootFoc(bolsa, m)
			if foi then onde = onde or "na sua LootFOC" end
		end
		if not foi then
			local town = player:getTown()
			local depot = town and player:getDepotChest(town:getId(), true)
			if depot and depot:addItemEx(m, INDEX_WHEREEVER, FLAG_NOLIMIT) == RETURNVALUE_NOERROR then
				onde = (onde and onde ~= "na sua LootFOC") and onde or ("no depot de " .. town:getName())
			elseif player:addItemEx(m, true) == RETURNVALUE_NOERROR then
				onde = onde or "com voce"
			end
		end
	end
	return onde or "no seu depot"
end

local morte = CreatureEvent("FolgaOtRecompensaBoss")
function morte.onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
	local nome = creature:getName()
	if not (FOLGAOT_BOSSES_RECOMPENSA and FOLGAOT_BOSSES_RECOMPENSA[nome:lower()]) or creature:getMaster() then
		return true
	end
	local mt = creature:getType()
	local rate = math.max(1, configManager.getNumber(configKeys.RATE_LOOT))
	local participantes, maior = {}, 0
	for cid, d in pairs(creature:getDamageMap()) do
		local player = Player(cid)
		if player and (d.total or 0) > 0 then
			participantes[#participantes + 1] = {player = player, dano = d.total}
			maior = math.max(maior, d.total)
		end
	end
	for _, p in ipairs(participantes) do
		local player = p.player
		if player:getStamina() <= STAMINA_MINIMA then
			player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Recompensa] %s: sem recompensa (stamina baixa).", nome))
		else
			local fator = 0.5 + 0.5 * (p.dano / math.max(1, maior))
			local itens = sortear(mt, fator, rate)
			-- bonus de loot do Prey nesse boss: um segundo sorteio
			if PREY_OT and PREY_OT.bonus then
				local tipo, valor = PREY_OT.bonus(player, nome)
				if tipo == "loot" and math.random(100) <= valor then
					for _, i in ipairs(sortear(mt, fator, rate)) do
						itens[#itens + 1] = i
					end
				end
			end
			-- boss do dia (sistemas/boosted.lua): um sorteio extra para cada participante
			if BOOSTED_OT and BOOSTED_OT.ehBoss and BOOSTED_OT.ehBoss(nome) then
				for _, i in ipairs(sortear(mt, fator, rate)) do
					itens[#itens + 1] = i
				end
			end
			-- gema da Roda do Destino (sistemas/roda_gemas.lua)
			local gemaId = RODA_OT and RODA_OT.gemaBoss and RODA_OT.gemaBoss(player)
			if gemaId then
				itens[#itens + 1] = {id = gemaId, n = 1, it = ItemType(gemaId)}
			end
			if #itens == 0 then
				player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Recompensa] %s: dessa vez nao veio nada para voce.", nome))
			else
				local mochilas, texto = embalar(nome, itens)
				local onde = entregar(player, mochilas)
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Recompensa] Sua parte do loot de %s esta %s.", nome, onde))
				player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Recompensa] %s: %s.", nome, texto))
			end
		end
	end
	return true
end
morte:register()

local nascer = EventCallback
nascer.onSpawn = function(monster, position, startup, artificial)
	if FOLGAOT_BOSSES_RECOMPENSA and FOLGAOT_BOSSES_RECOMPENSA[monster:getName():lower()] then
		monster:registerEvent("FolgaOtRecompensaBoss")
	end
	return true
end
nascer:register()

-- o bau de recompensa do mapa (reward chest) explica onde fica a recompensa
local bau = Action()
function bau.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	player:sendTextMessage(MESSAGE_INFO_DESCR, "[Recompensa] No FolgaOt a sua parte do loot dos bosses vai direto para a sua LootFOC ou, se nao tiver, para o depot da sua cidade.")
	return true
end
bau:id(19250)
bau:register()
