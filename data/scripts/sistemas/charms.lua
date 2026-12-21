--[[
	Charms do Bestiario: desbloquear com pontos de charm e pôr num monstro cujo verbete do bestiario esta completo.

	Ofensivos (10% de chance a cada golpe no monstro): dano extra de 5% da vida maxima do monstro, no elemento do charm.
	Defensivos contra o monstro escolhido: Dodge (10% de chance de nao levar o dano) e Parry (10% de chance de devolver
	o dano ao monstro).
	Progresso no KV do jogador: charms.<nome> = true (desbloqueado), charms.uso.<nome> = raceId do monstro.

	Comandos:
	  !charm                         lista os charms, os pontos e onde cada um esta
	  !charm desbloquear <charm>     gasta os pontos
	  !charm usar <charm>, <monstro> põe o charm num monstro (troca o lugar se ja estava em outro)
	  !charm tirar <charm>
]]

CHARMS_OT = {
	wound = {nome = "Wound", custo = 600, elemento = COMBAT_PHYSICALDAMAGE, efeito = CONST_ME_HITAREA},
	enflame = {nome = "Enflame", custo = 1000, elemento = COMBAT_FIREDAMAGE, efeito = CONST_ME_HITBYFIRE},
	poison = {nome = "Poison", custo = 600, elemento = COMBAT_EARTHDAMAGE, efeito = CONST_ME_HITBYPOISON},
	freeze = {nome = "Freeze", custo = 800, elemento = COMBAT_ICEDAMAGE, efeito = CONST_ME_ICEATTACK},
	zap = {nome = "Zap", custo = 800, elemento = COMBAT_ENERGYDAMAGE, efeito = CONST_ME_ENERGYHIT},
	curse = {nome = "Curse", custo = 900, elemento = COMBAT_DEATHDAMAGE, efeito = CONST_ME_SMALLCLOUDS},
	divine = {nome = "Divine Wrath", custo = 1500, elemento = COMBAT_HOLYDAMAGE, efeito = CONST_ME_HOLYDAMAGE},
	dodge = {nome = "Dodge", custo = 600, defesa = "dodge"},
	parry = {nome = "Parry", custo = 1000, defesa = "parry"},
}
local ORDEM = {"wound", "enflame", "poison", "freeze", "zap", "curse", "divine", "dodge", "parry"}
local CHANCE = 10

local function chaveDe(texto)
	texto = (texto or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	for k, c in pairs(CHARMS_OT) do
		if k == texto or c.nome:lower() == texto then
			return k
		end
	end
end

-- charm que o jogador pos neste monstro (raceId)
local function charmNoMonstro(player, raceId)
	local kv = player:kv():scoped("charms")
	for _, k in ipairs(ORDEM) do
		if kv:get("uso." .. k) == raceId then
			return k
		end
	end
end

local function raceDe(monstro)
	local info = BESTIARIO_OT and BESTIARIO_OT.porNome[monstro:getName():lower()]
	return info and info.raceId
end

SISTEMA_DANO.ataque[#SISTEMA_DANO.ataque + 1] = function(player, monstro, d)
	local race = raceDe(monstro)
	local k = race and charmNoMonstro(player, race)
	local c = k and CHARMS_OT[k]
	if c and c.elemento and math.random(100) <= CHANCE then
		local valor = math.floor(monstro:getMaxHealth() * 0.05)
		addEvent(function(pid, mid)
			local p, m = Player(pid), Monster(mid)
			if p and m then
				SISTEMA_DANO.extra(p, m, c.elemento, valor, c.efeito)
				p:sendTextMessage(MESSAGE_STATUS_DEFAULT, string.format("Charm %s: %d de dano extra.", c.nome, valor))
			end
		end, 100, player:getId(), monstro:getId())
	end
end

SISTEMA_DANO.defesa[#SISTEMA_DANO.defesa + 1] = function(player, monstro, d)
	local race = raceDe(monstro)
	local k = race and charmNoMonstro(player, race)
	local c = k and CHARMS_OT[k]
	if not c or not c.defesa or math.random(100) > CHANCE then
		return
	end
	if c.defesa == "dodge" then
		d.p, d.s = 0, 0
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
	elseif c.defesa == "parry" then
		local valor = d.p + d.s
		addEvent(function(pid, mid, tipo)
			local p, m = Player(pid), Monster(mid)
			if p and m then
				SISTEMA_DANO.extra(p, m, tipo, valor, CONST_ME_BLOCKHIT)
			end
		end, 100, player:getId(), monstro:getId(), d.pt)
	end
end

local function completo(player, info)
	return info and info.raceId and info.total and (player:kv():scoped("bestiario"):get(tostring(info.raceId)) or 0) >= info.total
end

local cmd = TalkAction("!charm", "!charms")
COMANDOS_OT.charm = function(player, words, param)
	local kv = player:kv():scoped("charms")
	local bkv = player:kv():scoped("bestiario")
	local acao, resto = param:match("^%s*(%S+)%s*(.-)%s*$")
	acao = acao and acao:lower()
	if acao == "desbloquear" then
		local k = chaveDe(resto)
		if not k then
			player:sendCancelMessage("Charm desconhecido. Use !charm para ver a lista.")
			return false
		end
		if kv:get(k) then
			player:sendCancelMessage("Voce ja tem esse charm.")
			return false
		end
		local pontos = bkv:get("pontos") or 0
		if pontos < CHARMS_OT[k].custo then
			player:sendCancelMessage(string.format("Voce precisa de %d pontos de charm (tem %d).", CHARMS_OT[k].custo, pontos))
			return false
		end
		bkv:set("pontos", pontos - CHARMS_OT[k].custo)
		kv:set(k, true)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Charm " .. CHARMS_OT[k].nome .. " desbloqueado.")
		return false
	elseif acao == "usar" then
		local nomeCharm, monstro = resto:match("^(.-)%s*,%s*(.+)$")
		local k = chaveDe(nomeCharm)
		local info = monstro and BESTIARIO_OT.porNome[monstro:lower()]
		if not k or not kv:get(k) then
			player:sendCancelMessage("Voce ainda nao desbloqueou esse charm.")
		elseif not info or not info.raceId then
			player:sendCancelMessage("Monstro desconhecido.")
		elseif not completo(player, info) then
			player:sendCancelMessage("Complete o bestiario de " .. info.nome .. " antes (!bestiario " .. info.nome .. ").")
		elseif charmNoMonstro(player, info.raceId) then
			player:sendCancelMessage(info.nome .. " ja tem um charm. Tire antes com !charm tirar.")
		else
			kv:set("uso." .. k, info.raceId)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Charm %s posto em %s.", CHARMS_OT[k].nome, info.nome))
		end
		return false
	elseif acao == "tirar" then
		local k = chaveDe(resto)
		if k then
			kv:remove("uso." .. k)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Charm " .. CHARMS_OT[k].nome .. " tirado.")
		end
		return false
	end
	local linhas = {string.format("Pontos de charm: %d", bkv:get("pontos") or 0), ""}
	for _, k in ipairs(ORDEM) do
		local c = CHARMS_OT[k]
		local estado = "custa " .. c.custo .. " pontos"
		if kv:get(k) then
			local race = kv:get("uso." .. k)
			local info = race and BESTIARIO_OT.porRaca[race]
			estado = info and ("em " .. info.nome) or "desbloqueado, sem monstro"
		end
		linhas[#linhas + 1] = string.format("%s: %s", c.nome, estado)
	end
	linhas[#linhas + 1] = ""
	linhas[#linhas + 1] = "!charm desbloquear <charm> | !charm usar <charm>, <monstro> | !charm tirar <charm>"
	player:showTextDialog(3502, table.concat(linhas, "\n"))
	return false
end
cmd.onSay = COMANDOS_OT.charm
cmd:separator(" ")
cmd:register()
