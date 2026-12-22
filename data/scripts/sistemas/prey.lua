--[[
	Prey do Tibia atual: 3 espacos (o 3o so para conta premium). Cada espaco tem uma lista de 9 monstros sorteados;
	o jogador escolhe um e ganha um bonus contra ele:
	  dano     +X% de dano causado ao monstro
	  defesa   -X% de dano recebido do monstro
	  xp       +X% de experiencia do monstro
	  loot     X% de chance de o monstro soltar o loot de novo
	X vai de 5% a 40% (sorteado ao escolher; pode ser sorteado de novo). O bonus dura 2 horas de jogo
	(so conta o tempo fora de zona de protecao).

	Comandos:
	  !prey                       mostra os espacos
	  !prey lista <espaco>        mostra a lista de monstros do espaco (sorteia se nao tiver)
	  !prey escolher <espaco> <n> escolhe o n-esimo monstro da lista
	  !prey trocar <espaco>       sorteia uma lista nova (custa ouro; gratis a cada 20 horas)
	  !prey bonus <espaco>        sorteia outro tipo e valor de bonus (1 coringa, que renova as 2 horas; sem coringa, custa ouro)
	  !prey monstro <espaco> <nome>  escolhe qualquer monstro do bestiario (5 coringas)
	  !prey auto <espaco> <nada|bonus|travar>  quando as 2 horas acabam: bonus = 1 coringa, sorteia outro bonus e renova;
	                              travar = 5 coringas, renova com o mesmo monstro e bonus
	Coringas de prey: compradas na Store de FOC (5 por vez), guardadas no KV do jogador (prey.coringas).
	Guardado no KV do jogador: prey.<espaco>.*
]]

PREY_OT = {}
local TIPOS = {"dano", "defesa", "xp", "loot"}
local NOMES = {dano = "Damage Boost", defesa = "Damage Reduction", xp = "Bonus XP", loot = "Improved Loot"}
local DURACAO = 2 * 60 * 60
local TROCA_GRATIS = 20 * 60 * 60

local function custo(player)
	return math.max(150, player:getLevel() * 150)
end

local function espaco(player, n)
	return player:kv():scoped("prey"):scoped(tostring(n))
end

local function coringas(player)
	return player:kv():scoped("prey"):get("coringas") or 0
end

local function gastarCoringas(player, n)
	local tem = coringas(player)
	if tem < n then
		return false
	end
	player:kv():scoped("prey"):set("coringas", tem - n)
	return true
end

-- usado pela Store de FOC (data/scripts/sistemas/store_foc.lua)
function folgaotDarCoringas(player, n)
	player:kv():scoped("prey"):set("coringas", coringas(player) + n)
	return true
end

local function liberado(player, n)
	return n == 1 or n == 2 or (n == 3 and player:isPremium())
end

-- monstros que podem ser presa: os que tem bestiario (nao bosses), sorteados
local candidatos = nil
local function listaCandidatos()
	if candidatos then
		return candidatos
	end
	candidatos = {}
	for _, info in pairs(BESTIARIO_OT and BESTIARIO_OT.porRaca or {}) do
		if info.total and info.total > 0 and not info.bossRaceId and (info.estrelas or 0) > 0 then
			candidatos[#candidatos + 1] = info.nome
		end
	end
	table.sort(candidatos)
	return candidatos
end

local function sortearLista()
	local todos, lista, usados = listaCandidatos(), {}, {}
	while #lista < 9 and #lista < #todos do
		local nome = todos[math.random(#todos)]
		if not usados[nome] then
			usados[nome] = true
			lista[#lista + 1] = nome
		end
	end
	return lista
end

local function sortearBonus(kv)
	kv:set("tipo", TIPOS[math.random(#TIPOS)])
	kv:set("valor", 5 + 5 * math.random(0, 7))
end

-- bonus ativo do jogador contra este monstro: tipo, valor
function PREY_OT.bonus(player, nomeMonstro)
	nomeMonstro = nomeMonstro:lower()
	for n = 1, 3 do
		local kv = espaco(player, n)
		local m = kv:get("monstro")
		if m and m:lower() == nomeMonstro and (kv:get("tempo") or 0) > 0 then
			return kv:get("tipo"), kv:get("valor") or 0
		end
	end
end

SISTEMA_DANO.ataque[#SISTEMA_DANO.ataque + 1] = function(player, monstro, d)
	local tipo, valor = PREY_OT.bonus(player, monstro:getName())
	if tipo == "dano" then
		d.p = d.p * (1 + valor / 100)
		d.s = d.s * (1 + valor / 100)
	end
end

SISTEMA_DANO.defesa[#SISTEMA_DANO.defesa + 1] = function(player, monstro, d)
	local tipo, valor = PREY_OT.bonus(player, monstro:getName())
	if tipo == "defesa" then
		d.p = d.p * (1 - valor / 100)
		d.s = d.s * (1 - valor / 100)
	end
end

local xp = EventCallback
xp.onGainExperience = function(player, source, exp, rawExp)
	if source and source:isMonster() then
		local tipo, valor = PREY_OT.bonus(player, source:getName())
		if tipo == "xp" then
			return exp * (1 + valor / 100)
		end
	end
	return exp
end
xp:register()

local loot = EventCallback
loot.onDropLoot = function(monster, corpse)
	local player = Player(corpse:getCorpseOwner())
	if not player then
		return
	end
	if FOLGAOT_BOSSES_RECOMPENSA and FOLGAOT_BOSSES_RECOMPENSA[monster:getName():lower()] then
		return -- boss com recompensa: o bonus de loot entra na parte de cada jogador (recompensa_boss.lua)
	end
	local tipo, valor = PREY_OT.bonus(player, monster:getName())
	if tipo == "loot" and math.random(100) <= valor then
		for _, item in ipairs(monster:getType():getLoot()) do
			corpse:createLootItem(item)
		end
	end
end
loot:register(-1)

-- tempo do bonus: desconta 1 minuto por minuto fora de zona de protecao
local relogio = GlobalEvent("SistemaPreyTempo")
function relogio.onThink(interval)
	for _, player in ipairs(Game.getPlayers()) do
		local tile = Tile(player:getPosition())
		if not (tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)) then
			for n = 1, 3 do
				local kv = espaco(player, n)
				local t = kv:get("tempo") or 0
				if t > 0 and kv:get("monstro") then
					t = math.max(0, t - 60)
					kv:set("tempo", t)
					local auto = kv:get("auto") or 0
					if t == 0 and auto == 1 and gastarCoringas(player, 1) then
						sortearBonus(kv)
						kv:set("tempo", DURACAO)
						player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Prey: renovado com 1 coringa. Novo bonus contra %s: %s +%d%%.", kv:get("monstro"), NOMES[kv:get("tipo")], kv:get("valor")))
					elseif t == 0 and auto == 2 and gastarCoringas(player, 5) then
						kv:set("tempo", DURACAO)
						player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Prey: renovado com 5 coringas: %s, %s +%d%%.", kv:get("monstro"), NOMES[kv:get("tipo")], kv:get("valor")))
					elseif t == 0 then
						player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Prey: o bonus contra %s acabou. Escolha outro com !prey lista %d.", kv:get("monstro"), n))
						kv:remove("monstro")
					end
				end
			end
		end
	end
	return true
end
relogio:interval(60000)
relogio:register()

-- usado pela janela do cliente (janela_prey.lua)
PREY_OT.TIPOS, PREY_OT.NOMES, PREY_OT.DURACAO, PREY_OT.TROCA_GRATIS = TIPOS, NOMES, DURACAO, TROCA_GRATIS
PREY_OT.espaco, PREY_OT.liberado, PREY_OT.custo, PREY_OT.coringas = espaco, liberado, custo, coringas
function PREY_OT.garantirLista(player, n)
	local kv = espaco(player, n)
	if not kv:get("monstro") and not kv:get("lista") then
		kv:set("lista", sortearLista())
		kv:set("trocaGratis", os.time() + TROCA_GRATIS)
	end
end

local function resumo(player)
	local linhas = {"Prey (tempo so conta fora de zona de protecao):", ""}
	for n = 1, 3 do
		local kv = espaco(player, n)
		if not liberado(player, n) then
			linhas[#linhas + 1] = string.format("Espaco %d: so para conta premium.", n)
		elseif kv:get("monstro") then
			linhas[#linhas + 1] = string.format("Espaco %d: %s - %s +%d%% (%d min)", n, kv:get("monstro"), NOMES[kv:get("tipo")] or "?", kv:get("valor") or 0, math.floor((kv:get("tempo") or 0) / 60))
		else
			linhas[#linhas + 1] = string.format("Espaco %d: vazio. Use !prey lista %d", n, n)
		end
	end
	linhas[#linhas + 1] = ""
	linhas[#linhas + 1] = string.format("Trocar a lista ou o bonus custa %d de ouro (a lista e gratis a cada 20 horas).", custo(player))
	linhas[#linhas + 1] = string.format("Coringas de prey: %d (Store de FOC). 1 troca o bonus e renova as 2 horas: !prey bonus <espaco>. 5 escolhem qualquer monstro: !prey monstro <espaco> <nome>. Renovar sozinho: !prey auto <espaco> bonus|travar|nada.", coringas(player))
	return table.concat(linhas, "\n")
end

local cmd = TalkAction("!prey")
COMANDOS_OT.prey = function(player, words, param)
	local acao, n, k = param:match("^%s*(%S*)%s*(%d*)%s*(%d*)")
	local resto = param:match("^%s*%S+%s+%d+%s+(.-)%s*$") or ""
	n, k = tonumber(n), tonumber(k)
	acao = (acao or ""):lower()
	if acao == "" then
		player:showTextDialog(3502, resumo(player))
		return false
	end
	if not n or n < 1 or n > 3 then
		player:sendCancelMessage("Diga o espaco (1, 2 ou 3).")
		return false
	end
	if not liberado(player, n) then
		player:sendCancelMessage("O espaco 3 e so para conta premium.")
		return false
	end
	local kv = espaco(player, n)
	if acao == "lista" then
		local lista = kv:get("lista")
		if not lista then
			lista = sortearLista()
			kv:set("lista", lista)
			kv:set("trocaGratis", os.time() + TROCA_GRATIS)
		end
		local linhas = {string.format("Prey, espaco %d - escolha com !prey escolher %d <numero>:", n, n), ""}
		for i, nome in ipairs(lista) do
			linhas[#linhas + 1] = string.format("%d. %s", i, nome)
		end
		player:showTextDialog(3502, table.concat(linhas, "\n"))
	elseif acao == "escolher" then
		local lista = kv:get("lista")
		if not lista or not k or not lista[k] then
			player:sendCancelMessage("Veja a lista com !prey lista " .. n .. " e diga o numero.")
			return false
		end
		kv:set("monstro", lista[k])
		kv:set("tempo", DURACAO)
		sortearBonus(kv)
		kv:remove("lista")
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Prey: %s com %s +%d%% por 2 horas.", lista[k], NOMES[kv:get("tipo")], kv:get("valor")))
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	elseif acao == "trocar" then
		local gratis = os.time() >= (kv:get("trocaGratis") or 0)
		if not gratis and not player:removeTotalMoney(custo(player)) then
			player:sendCancelMessage(string.format("Voce precisa de %d de ouro.", custo(player)))
			return false
		end
		kv:set("lista", sortearLista())
		kv:set("trocaGratis", os.time() + TROCA_GRATIS)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Prey: lista nova. Veja com !prey lista " .. n)
	elseif acao == "bonus" then
		if not kv:get("monstro") then
			player:sendCancelMessage("Esse espaco nao tem monstro.")
			return false
		end
		local renovou = false
		if gastarCoringas(player, 1) then
			kv:set("tempo", DURACAO)
			renovou = true
		elseif not player:removeTotalMoney(custo(player)) then
			player:sendCancelMessage(string.format("Voce precisa de 1 coringa de prey ou %d de ouro.", custo(player)))
			return false
		end
		sortearBonus(kv)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Prey: novo bonus contra %s: %s +%d%%.%s", kv:get("monstro"), NOMES[kv:get("tipo")], kv:get("valor"),
			renovou and string.format(" Renovado por 2 horas (1 coringa; restam %d).", coringas(player)) or ""))
	elseif acao == "monstro" then
		local nome
		for _, c in ipairs(listaCandidatos()) do
			if c:lower() == resto:lower() then nome = c end
		end
		if not nome then
			player:sendCancelMessage("Monstro nao encontrado no bestiario (bosses nao valem). Use o nome em ingles: !prey monstro " .. n .. " dragon lord")
			return false
		end
		if not gastarCoringas(player, 5) then
			player:sendCancelMessage(string.format("Escolher qualquer monstro custa 5 coringas de prey e voce tem %d. Compre na Store.", coringas(player)))
			return false
		end
		kv:set("monstro", nome)
		kv:set("tempo", DURACAO)
		sortearBonus(kv)
		kv:remove("lista")
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Prey: %s com %s +%d%% por 2 horas (5 coringas; restam %d).", nome, NOMES[kv:get("tipo")], kv:get("valor"), coringas(player)))
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	elseif acao == "auto" then
		local modo = ({nada = 0, bonus = 1, travar = 2})[resto:lower()]
		if not modo then
			player:sendCancelMessage("Use: !prey auto " .. n .. " bonus (1 coringa) | travar (5 coringas) | nada")
			return false
		end
		kv:set("auto", modo)
		player:sendTextMessage(MESSAGE_INFO_DESCR, ({[0] = "Prey: renovar sozinho desligado.",
			[1] = "Prey: quando as 2 horas acabarem, gasta 1 coringa, sorteia outro bonus e renova.",
			[2] = "Prey: quando as 2 horas acabarem, gasta 5 coringas e renova com o mesmo monstro e bonus."})[modo])
	end
	return false
end
cmd.onSay = COMANDOS_OT.prey
cmd:separator(" ")
cmd:register()
