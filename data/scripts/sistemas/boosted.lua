--[[
	FolgaOt - monstro e boss do dia (boosted creature / boosted boss, como no Tibia atual)
	Todo dia (muda a meia-noite) sai um monstro que nasce no mapa e um boss com recompensa, iguais para todos:
	  - monstro do dia: o dobro de experiencia e o loot sai duas vezes;
	  - boss do dia: cada participante ganha um sorteio extra de recompensa (recompensa_boss.lua).
	Aviso no login, !boosted no jogo e na pagina inicial do site (tabela folgaot_boosted).
]]

BOOSTED_OT = BOOSTED_OT or {dia = -1, monstro = "", boss = ""}

local MONSTRO_MIN_LUGARES = 15   -- o monstro do dia nasce em pelo menos estes lugares do mapa
local MONSTRO_MIN_EXP = 100      -- e da pelo menos esta experiencia (nada de rato)

local function bossesDoMapa()
	local nascem = {}
	local f = io.open("data/world/otservbr-spawn.xml", "r")
	if f then
		for nome in f:read("*a"):gmatch('<monster name="([^"]+)"') do
			nascem[nome:lower()] = true
		end
		f:close()
	end
	local lista, todos = {}, {}
	for nome in pairs(FOLGAOT_BOSSES_RECOMPENSA or {}) do
		local mt = MonsterType(nome)
		if mt and (mt:outfit().lookType or 0) > 0 then
			todos[#todos + 1] = mt:name()
			if nascem[nome] then
				lista[#lista + 1] = mt:name()
			end
		end
	end
	if #lista < 5 then
		lista = todos
	end
	table.sort(lista)
	return lista
end

local function salvar()
	local function olhar(nome)
		local mt = nome ~= "" and MonsterType(nome)
		local o = mt and mt:outfit() or {}
		return o.lookType or 0
	end
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_boosted` (
		`id` tinyint unsigned NOT NULL, `dia` int NOT NULL DEFAULT 0,
		`monstro` varchar(100) NOT NULL DEFAULT '', `monstro_look` smallint unsigned NOT NULL DEFAULT 0,
		`boss` varchar(100) NOT NULL DEFAULT '', `boss_look` smallint unsigned NOT NULL DEFAULT 0,
		PRIMARY KEY (`id`)) ENGINE=InnoDB DEFAULT CHARSET=utf8]])
	db.query(string.format("REPLACE INTO `folgaot_boosted` (`id`, `dia`, `monstro`, `monstro_look`, `boss`, `boss_look`) VALUES (1, %d, %s, %d, %s, %d)",
		BOOSTED_OT.dia, db.escapeString(BOOSTED_OT.monstro), olhar(BOOSTED_OT.monstro), db.escapeString(BOOSTED_OT.boss), olhar(BOOSTED_OT.boss)))
end

local function sortear()
	local dia = folgaotDia()
	if dia == BOOSTED_OT.dia then
		return false
	end
	local monstros = {}
	for _, m in ipairs(folgaotMonstrosDoMapa(MONSTRO_MIN_LUGARES)) do
		if m.exp >= MONSTRO_MIN_EXP then
			monstros[#monstros + 1] = m.nome
		end
	end
	local bosses = bossesDoMapa()
	BOOSTED_OT.dia = dia
	BOOSTED_OT.monstro = #monstros > 0 and monstros[folgaotSorteio(dia * 31 + 7, #monstros)] or ""
	BOOSTED_OT.boss = #bosses > 0 and bosses[folgaotSorteio(dia * 17 + 3, #bosses)] or ""
	salvar()
	print(string.format(">> Boosted de hoje: %s (monstro) e %s (boss).", BOOSTED_OT.monstro, BOOSTED_OT.boss))
	return true
end

function BOOSTED_OT.ehMonstro(nome)
	return BOOSTED_OT.monstro ~= "" and nome:lower() == BOOSTED_OT.monstro:lower()
end

function BOOSTED_OT.ehBoss(nome)
	return BOOSTED_OT.boss ~= "" and nome:lower() == BOOSTED_OT.boss:lower()
end

-- o login do Canary ja avisa quando estas funcoes devolvem um nome
function Game.getBoostedCreature()
	return BOOSTED_OT.monstro
end

function Game.getBoostedBoss()
	return BOOSTED_OT.boss
end

local inicio = GlobalEvent("FolgaOtBoostedInicio")
function inicio.onStartup()
	sortear()
	return true
end
inicio:register()

-- virou o dia com o servidor ligado: sorteia de novo e avisa quem esta online
local relogio = GlobalEvent("FolgaOtBoostedDia")
function relogio.onThink(interval)
	if sortear() then
		Game.broadcastMessage(string.format("Novo dia no FolgaOt! Monstro do dia: %s (dobro de experiencia e de loot). Boss do dia: %s (recompensa extra).",
			BOOSTED_OT.monstro, BOOSTED_OT.boss), MESSAGE_EVENT_ADVANCE)
	end
	return true
end
relogio:interval(60000)
relogio:register()

local xp = EventCallback
xp.onGainExperience = function(player, source, exp, rawExp)
	if source and source:isMonster() and not source:getMaster() and BOOSTED_OT.ehMonstro(source:getName()) then
		return exp * 2
	end
	return exp
end
xp:register()

local loot = EventCallback
loot.onDropLoot = function(monster, corpse)
	if monster:getMaster() or not BOOSTED_OT.ehMonstro(monster:getName()) then
		return
	end
	if not Player(corpse:getCorpseOwner()) then
		return
	end
	for _, item in ipairs(monster:getType():getLoot()) do
		corpse:createLootItem(item)
	end
end
loot:register(-1)

local comando = TalkAction("!boosted")
function comando.onSay(player, words, param)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
		"[Boosted] Monstro do dia: %s (dobro de experiencia e de loot). Boss do dia: %s (recompensa extra para quem ajudar a matar). Muda a meia-noite.",
		BOOSTED_OT.monstro ~= "" and BOOSTED_OT.monstro or "-", BOOSTED_OT.boss ~= "" and BOOSTED_OT.boss or "-"))
	return false
end
comando:register()
