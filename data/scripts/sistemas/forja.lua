--[[
	Forja (Exaltation Forge) do Tibia atual.

	Tier de um item: 0 a 10, limitado pela classificacao do item (data/lib/canary/forja_dados.lua, gerado por
	tools/gerar_forja.py): classe 1 -> tier 1, classe 2 -> 2, classe 3 -> 3, classe 4 -> 10.
	Recursos: dust (no KV do jogador, ate 225; vem ao matar monstros), exalted cores (item 37110) e ouro, com os
	precos do Canary (data/scripts/systems/item_tiers.lua do Canary).

	Fusao: o item equipado + um igual (mesmo item e mesmo tier) na mochila -> o equipado sobe um tier.
	  Custa 100 dust, o ouro e os cores do tier. 50% de chance; se falhar, o item da mochila se perde.
	Transferencia: o tier do item equipado passa para um item de tier 0 da mesma classificacao na mochila, com um tier
	  a menos; o item equipado se perde. Custa 100 dust, o ouro e os cores do tier.
	Efeitos (como no Tibia): arma -> Onslaught (chance de +60% de dano); armadura -> Ruse (chance de desviar).
	  Capacete (Momentum), pernas (Transcendence) e botas (Amplification) ainda sem efeito.

	Comandos (em zona de protecao):
	  !forja                      mostra dust, cores e os tiers dos itens equipados
	  !forja fundir <parte>       !forja transferir <parte>
	  partes: cabeca, amuleto, armadura, arma, escudo, pernas, botas, anel
]]

if not FORJA_CLASSIFICACAO then
	dofile("data/lib/canary/forja_dados.lua")
end

local CORE = 37110
local DUST_MAX = 225
local DUST_CUSTO = 100
local CHANCE = 50
local MAX_TIER = {1, 2, 3, 10}
-- [classe][tier de destino] = {ouro, cores}
local PRECO = {
	{{25000, 1}},
	{{750000, 1}, {5000000, 1}},
	{{4000000, 1}, {10000000, 2}, {20000000, 3}},
	{{8000000, 1}, {20000000, 2}, {40000000, 5}, {65000000, 10}, {100000000, 15}, {250000000, 25}, {750000000, 35},
		{2500000000, 50}, {8000000000, 60}, {15000000000, 85}},
}
-- chance (%) do efeito por tier: Onslaught e Ruse
local CHANCE_EFEITO = {0.5, 1.05, 1.7, 2.45, 3.3, 4.25, 5.3, 6.45, 7.7, 9.05}

local PARTES = {cabeca = CONST_SLOT_HEAD, amuleto = CONST_SLOT_NECKLACE, armadura = CONST_SLOT_ARMOR, arma = CONST_SLOT_LEFT,
	escudo = CONST_SLOT_RIGHT, pernas = CONST_SLOT_LEGS, botas = CONST_SLOT_FEET, anel = CONST_SLOT_RING}
local ORDEM = {"cabeca", "amuleto", "armadura", "arma", "escudo", "pernas", "botas", "anel"}

function Item.getTierOT(self)
	return tonumber(self:getCustomAttribute("tier")) or 0
end

local function setTier(item, t)
	if t > 0 then
		item:setCustomAttribute("tier", t)
	else
		item:removeCustomAttribute("tier")
	end
end

local function dust(player)
	return player:kv():scoped("forja"):get("dust") or 0
end

local function addDust(player, n)
	local kv = player:kv():scoped("forja")
	kv:set("dust", math.max(0, math.min(DUST_MAX, (kv:get("dust") or 0) + n)))
end

-- o primeiro item da mochila (e containers dentro) com este id e tier
local function acharNaMochila(player, id, tier, classe)
	local bp = player:getSlotItem(CONST_SLOT_BACKPACK)
	if not bp or not bp:isContainer() then
		return nil
	end
	local fila = {bp}
	while #fila > 0 do
		local c = table.remove(fila, 1)
		for i = 0, c:getSize() - 1 do
			local it = c:getItem(i)
			if it then
				if it:isContainer() then
					fila[#fila + 1] = it
				end
				if (id and it:getId() == id or (not id and FORJA_CLASSIFICACAO[it:getId()] == classe)) and it:getTierOT() == tier then
					return it
				end
			end
		end
	end
end

local function cobrar(player, ouro, cores)
	if dust(player) < DUST_CUSTO then
		return false, string.format("Voce precisa de %d dust (tem %d).", DUST_CUSTO, dust(player))
	end
	if player:getItemCount(CORE) < cores then
		return false, string.format("Voce precisa de %d exalted core(s).", cores)
	end
	if player:getMoney() + player:getBankBalance() < ouro then
		return false, string.format("Voce precisa de %d de ouro (na mochila ou no banco).", ouro)
	end
	-- tira do banco o que faltar na mochila
	local mochila = math.min(player:getMoney(), ouro)
	player:removeMoney(mochila)
	if ouro > mochila then
		player:setBankBalance(player:getBankBalance() - (ouro - mochila))
	end
	if cores > 0 then
		player:removeItem(CORE, cores)
	end
	addDust(player, -DUST_CUSTO)
	return true
end

-- efeitos dos tiers
SISTEMA_DANO.ataque[#SISTEMA_DANO.ataque + 1] = function(player, monstro, d)
	local arma = player:getSlotItem(CONST_SLOT_LEFT)
	local t = arma and arma:getTierOT() or 0
	if t > 0 and math.random(10000) <= CHANCE_EFEITO[t] * 100 then
		d.p = d.p * 1.6
		d.s = d.s * 1.6
		monstro:getPosition():sendMagicEffect(CONST_ME_CRITICAL_DAMAGE or CONST_ME_EXPLOSIONHIT)
	end
end

SISTEMA_DANO.defesa[#SISTEMA_DANO.defesa + 1] = function(player, monstro, d)
	local armadura = player:getSlotItem(CONST_SLOT_ARMOR)
	local t = armadura and armadura:getTierOT() or 0
	if t > 0 and math.random(10000) <= CHANCE_EFEITO[t] * 100 then
		d.p, d.s = 0, 0
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
	end
end

-- dust ao matar monstros (3% de chance, 1 a 3)
local morte = CreatureEvent("SistemaForjaKill")
function morte.onKill(player, alvo)
	if alvo:isMonster() and not alvo:getMaster() and math.random(100) <= 3 then
		local n = math.random(3)
		addDust(player, n)
		player:sendTextMessage(MESSAGE_STATUS_DEFAULT, string.format("Voce ganhou %d dust da forja (%d/%d).", n, dust(player), DUST_MAX))
	end
	return true
end
morte:register()

local entrar = CreatureEvent("SistemaForjaLogin")
function entrar.onLogin(player)
	player:registerEvent("SistemaForjaKill")
	return true
end
entrar:register()

-- tier no "look"
local olhar = EventCallback
olhar.onLook = function(player, thing, position, distance, description)
	if thing:isItem() then
		local t = thing:getTierOT()
		if t > 0 then
			description = description .. string.format("\nTier %d.", t)
		end
	end
	return description
end
olhar:register(1)

-- usado pela janela do cliente (janela_forja.lua)
FORJA_OT = {CORE = CORE, DUST_MAX = DUST_MAX, DUST_CUSTO = DUST_CUSTO, CHANCE = CHANCE, MAX_TIER = MAX_TIER, PRECO = PRECO,
	PARTES = PARTES, ORDEM = ORDEM, CHANCE_EFEITO = CHANCE_EFEITO, dust = dust, acharNaMochila = acharNaMochila}

local function resumo(player)
	local linhas = {string.format("Forja: %d/%d dust, %d exalted core(s).", dust(player), DUST_MAX, player:getItemCount(CORE)), ""}
	for _, parte in ipairs(ORDEM) do
		local it = player:getSlotItem(PARTES[parte])
		local classe = it and FORJA_CLASSIFICACAO[it:getId()]
		if classe then
			linhas[#linhas + 1] = string.format("%s - %s: tier %d de %d", parte, it:getName(), it:getTierOT(), MAX_TIER[classe])
		end
	end
	linhas[#linhas + 1] = ""
	linhas[#linhas + 1] = "!forja fundir <parte>: o item equipado + um igual na mochila (mesmo tier) -> sobe um tier (50%)."
	linhas[#linhas + 1] = "!forja transferir <parte>: o tier do equipado vai (com um a menos) para um item de tier 0 da mesma classe na mochila."
	return table.concat(linhas, "\n")
end

local cmd = TalkAction("!forja", "!forge")
COMANDOS_OT.forja = function(player, words, param)
	local acao, parte = param:lower():match("^%s*(%S*)%s*(%S*)")
	if acao == "" then
		player:showTextDialog(3502, resumo(player))
		return false
	end
	local tile = Tile(player:getPosition())
	if not (tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)) then
		player:sendCancelMessage("Use a forja numa zona de protecao.")
		return false
	end
	local item = PARTES[parte] and player:getSlotItem(PARTES[parte])
	local classe = item and FORJA_CLASSIFICACAO[item:getId()]
	if not classe then
		player:sendCancelMessage("Equipe um item que possa ir para a forja e diga a parte (ex.: !forja fundir arma).")
		return false
	end
	local tier = item:getTierOT()
	if acao == "fundir" then
		if tier >= MAX_TIER[classe] then
			player:sendCancelMessage("Esse item ja esta no tier maximo.")
			return false
		end
		local outro = acharNaMochila(player, item:getId(), tier)
		if not outro then
			player:sendCancelMessage(string.format("Ponha na mochila outro %s de tier %d.", item:getName(), tier))
			return false
		end
		local preco = PRECO[classe][tier + 1]
		local ok, erro = cobrar(player, preco[1], preco[2])
		if not ok then
			player:sendCancelMessage(erro)
			return false
		end
		outro:remove(1)
		if math.random(100) <= CHANCE then
			setTier(item, tier + 1)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Fusao feita: %s agora e tier %d.", item:getName(), tier + 1))
			player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
		else
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "A fusao falhou: o segundo item se perdeu.")
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
		end
	elseif acao == "transferir" then
		if tier < 2 then
			player:sendCancelMessage("So da para transferir de um item de tier 2 ou mais (o destino fica com um a menos).")
			return false
		end
		local destino = acharNaMochila(player, nil, 0, classe)
		if not destino then
			player:sendCancelMessage("Ponha na mochila um item de tier 0 da mesma classificacao.")
			return false
		end
		local preco = PRECO[classe][tier]
		local ok, erro = cobrar(player, preco[1], preco[2])
		if not ok then
			player:sendCancelMessage(erro)
			return false
		end
		setTier(destino, tier - 1)
		item:remove(1)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Transferencia feita: %s agora e tier %d.", destino:getName(), tier - 1))
		player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	end
	return false
end
cmd.onSay = COMANDOS_OT.forja
cmd:separator(" ")
cmd:register()
