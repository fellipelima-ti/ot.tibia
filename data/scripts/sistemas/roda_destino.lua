--[[
	FolgaOt - Roda do Destino (Wheel of Destiny) do Tibia atual
	Do level 51 em diante, personagem promovido ganha 1 ponto por level para distribuir nas 36 fatias da roda (janela
	oficial do cliente; ponte no mod cliente/mods/folgaot_wheel, opcode 218). Os pontos so mudam em zona de protecao.
	Fatias e valores iguais aos do cliente (modules/game_wheel/classes/bonus.lua):
	  dedicacao (cada ponto): vida, mana e capacidade conforme a vocacao; mitigacao 0,03% de dano a menos por ponto;
	  conviccao (fatia cheia): +1 nas skills da vocacao, roubo de vida 0,75% e roubo de mana 0,25% do dano causado.
	Ainda sem efeito (aparecem na janela): gemas (vessel), melhorias de magia e as habilidades especiais.
	Dados: KV do personagem (scoped "roda": "pontos" e "cap").
]]

local OPCODE = 218
local SUBID = 47700

-- [indice 1..36] = {max, dedicacao, conviccao}
local FATIAS = {
	{200, "lifemana", "special_1"}, {150, "mitigation", "manaleech"}, {100, "health", "vessel"}, {100, "mana", "skill"},
	{150, "health", "vessel"}, {200, "lifemana", "spell_1"}, {150, "mitigation", "vessel"}, {100, "health", "spell_2"},
	{75, "mana", "lifeleech"}, {75, "capacity", "vessel"}, {100, "mana", "spell_3"}, {150, "health", "manaleech"},
	{100, "health", "spell_4"}, {75, "mana", "skill"}, {50, "capacity", "vessel"}, {50, "mitigation", "spell_5"},
	{75, "capacity", "lifeleech"}, {100, "mana", "vessel"}, {100, "mitigation", "vessel"}, {75, "health", "manaleech"},
	{50, "mana", "spell_1"}, {50, "health", "vessel"}, {75, "mitigation", "skill"}, {100, "capacity", "spell_2"},
	{150, "capacity", "lifeleech"}, {100, "mitigation", "spell_3"}, {75, "health", "vessel"}, {75, "mitigation", "manaleech"},
	{100, "capacity", "spell_4"}, {150, "mana", "vessel"}, {200, "lifemana", "spell_5"}, {150, "capacity", "vessel"},
	{100, "mitigation", "skill"}, {100, "capacity", "vessel"}, {150, "mana", "lifeleech"}, {200, "lifemana", "special_2"},
}

-- vocacao da roda (numeracao do cliente): 1 knight, 2 paladin, 3 sorcerer, 4 druid, 5 monk
local VIDA = {3, 2, 1, 1, 2}
local MANA = {1, 3, 6, 6, 2}
local CAP = {5, 4, 2, 2, 5}
local MITIGACAO, ROUBO_VIDA, ROUBO_MANA = 0.03, 0.75, 0.25
local SKILLS = {
	{CONDITION_PARAM_SKILL_SWORD, CONDITION_PARAM_SKILL_AXE, CONDITION_PARAM_SKILL_CLUB},
	{CONDITION_PARAM_SKILL_DISTANCE},
	{CONDITION_PARAM_STAT_MAGICPOINTS},
	{CONDITION_PARAM_STAT_MAGICPOINTS},
	{CONDITION_PARAM_SKILL_FIST},
}

RODA_OT = {ativos = {}} -- [guid] = {mitigacao, rouboVida, rouboMana}

local function vocacaoRoda(player)
	local voc = player:getVocation()
	local id = voc:getId()
	local base = voc:getDemotion() and voc:getDemotion():getId() or id
	local promovido = voc:getDemotion() ~= nil
	local mapa = {[4] = 1, [3] = 2, [1] = 3, [2] = 4, [9] = 5}
	return mapa[base] or 0, promovido
end

local function pontosDisponiveis(player)
	local _, promovido = vocacaoRoda(player)
	if not promovido or player:getLevel() < 51 then
		return 0
	end
	return player:getLevel() - 50
end

local function lerPontos(player)
	local t = {}
	local texto = player:kv():scoped("roda"):get("pontos") or ""
	for n in tostring(texto):gmatch("%-?%d+") do
		t[#t + 1] = tonumber(n)
	end
	for i = 1, 36 do
		t[i] = math.max(0, math.min(t[i] or 0, FATIAS[i][1]))
	end
	return t
end

local function gravarPontos(player, t)
	player:kv():scoped("roda"):set("pontos", table.concat(t, ","))
end

local function soma(t)
	local s = 0
	for i = 1, 36 do s = s + (t[i] or 0) end
	return s
end

-- aplica os bonus dos pontos gravados
local function aplicar(player)
	local voc = vocacaoRoda(player)
	local pts = lerPontos(player)
	if soma(pts) > pontosDisponiveis(player) then
		-- perdeu level (ou a promocao): a roda volta a zero
		pts = {}
		for i = 1, 36 do pts[i] = 0 end
		gravarPontos(player, pts)
		if pontosDisponiveis(player) > 0 or soma(lerPontos(player)) > 0 then
			player:sendTextMessage(MESSAGE_INFO_DESCR, "[Roda do Destino] Seus pontos passaram do que o seu level permite: a roda foi zerada. Distribua de novo.")
		end
	end
	local vida, mana, cap, mitig, skill, rv, rm = 0, 0, 0, 0, 0, 0, 0
	for i, f in ipairs(FATIAS) do
		local p = pts[i]
		if voc > 0 and p > 0 then
			local d = f[2]
			if d == "lifemana" then vida = vida + p * VIDA[voc]; mana = mana + p * MANA[voc]
			elseif d == "health" then vida = vida + p * VIDA[voc]
			elseif d == "mana" then mana = mana + p * MANA[voc]
			elseif d == "capacity" then cap = cap + p * CAP[voc]
			elseif d == "mitigation" then mitig = mitig + p * MITIGACAO
			end
			if p >= f[1] then
				local c = f[3]
				if c == "skill" then skill = skill + 1
				elseif c == "lifeleech" then rv = rv + ROUBO_VIDA
				elseif c == "manaleech" then rm = rm + ROUBO_MANA
				end
			end
		end
	end

	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, SUBID)
	if vida > 0 or mana > 0 or skill > 0 then
		local c = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
		c:setParameter(CONDITION_PARAM_SUBID, SUBID)
		c:setParameter(CONDITION_PARAM_TICKS, -1)
		if vida > 0 then c:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTS, vida) end
		if mana > 0 then c:setParameter(CONDITION_PARAM_STAT_MAXMANAPOINTS, mana) end
		if skill > 0 and SKILLS[voc] then
			for _, param in ipairs(SKILLS[voc]) do
				c:setParameter(param, skill)
			end
		end
		player:addCondition(c)
	end

	-- capacidade: soma na base do personagem (a diferenca do que ja tinha sido dado)
	local kv = player:kv():scoped("roda")
	local antes = tonumber(kv:get("cap")) or 0
	local agora = cap * 100
	if agora ~= antes then
		player:setCapacity(player:getCapacity() - antes + agora)
		kv:set("cap", agora)
	end

	RODA_OT.ativos[player:getGuid()] = {mitigacao = mitig, rouboVida = rv, rouboMana = rm}
	return {vida = vida, mana = mana, cap = cap, mitigacao = mitig, skill = skill, rouboVida = rv, rouboMana = rm}
end
RODA_OT.aplicar = aplicar

local function naZonaSegura(player)
	local tile = Tile(player:getPosition())
	return tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)
end

local function enviarEstado(player)
	local voc, promovido = vocacaoRoda(player)
	enviarJanela(player, OPCODE, "estado", {
		vocacao = (promovido and player:getLevel() >= 51) and voc or 0,
		pontos = pontosDisponiveis(player),
		investidos = lerPontos(player),
		mudar = naZonaSegura(player) and 1 or 0,
	})
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	if acao == "abrir" then
		enviarEstado(player)
	elseif acao == "aplicar" then
		if not naZonaSegura(player) then
			player:sendCancelMessage("A Roda do Destino so muda em zona de protecao (templo, depot, casa...).")
			enviarEstado(player)
			return
		end
		local novos = {}
		local lista = type(d.investidos) == "table" and d.investidos or {}
		for i = 1, 36 do
			local v = math.floor(tonumber(lista[i] or lista[tostring(i)]) or 0)
			if v < 0 or v > FATIAS[i][1] then
				player:sendCancelMessage("Pontos invalidos na roda.")
				enviarEstado(player)
				return
			end
			novos[i] = v
		end
		if soma(novos) > pontosDisponiveis(player) then
			player:sendCancelMessage(string.format("Voce so tem %d pontos para distribuir.", pontosDisponiveis(player)))
			enviarEstado(player)
			return
		end
		gravarPontos(player, novos)
		local b = aplicar(player)
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
			"[Roda do Destino] Pontos aplicados (%d de %d): +%d vida, +%d mana, +%d de capacidade, %.2f%% de mitigacao, +%d skill, %.2f%% de roubo de vida, %.2f%% de roubo de mana.",
			soma(novos), pontosDisponiveis(player), b.vida, b.mana, b.cap, b.mitigacao, b.skill, b.rouboVida, b.rouboMana))
		enviarEstado(player)
	end
end

-- mitigacao (dano recebido de monstros) e roubo de vida e mana (dano causado em monstros)
SISTEMA_DANO.defesa[#SISTEMA_DANO.defesa + 1] = function(player, monstro, d)
	local a = RODA_OT.ativos[player:getGuid()]
	if a and a.mitigacao > 0 then
		local f = 1 - math.min(a.mitigacao, 50) / 100
		d.p = d.p * f
		d.s = d.s * f
	end
end

SISTEMA_DANO.ataque[#SISTEMA_DANO.ataque + 1] = function(player, monstro, d)
	local a = RODA_OT.ativos[player:getGuid()]
	if not a or (a.rouboVida <= 0 and a.rouboMana <= 0) then
		return
	end
	local total = (d.p or 0) + (d.s or 0)
	local vida = math.floor(total * a.rouboVida / 100)
	local mana = math.floor(total * a.rouboMana / 100)
	if vida > 0 then player:addHealth(vida) end
	if mana > 0 then player:addMana(mana) end
end

local entrar = CreatureEvent("FolgaOtRodaLogin")
function entrar.onLogin(player)
	aplicar(player)
	return true
end
entrar:register()

local sair = CreatureEvent("FolgaOtRodaLogout")
function sair.onLogout(player)
	RODA_OT.ativos[player:getGuid()] = nil
	return true
end
sair:register()

-- subir de level da mais pontos; perder level pode zerar a roda
local nivel = CreatureEvent("FolgaOtRodaNivel")
function nivel.onAdvance(player, skill, oldLevel, newLevel)
	if skill == SKILL_LEVEL then
		aplicar(player)
		if newLevel > oldLevel and newLevel >= 51 and oldLevel < 51 and pontosDisponiveis(player) > 0 then
			player:sendTextMessage(MESSAGE_INFO_DESCR, "[Roda do Destino] Voce ganhou pontos na Roda do Destino! Abra a roda no botao Wheel of Destiny.")
		end
	end
	return true
end
nivel:register()

local registrar = CreatureEvent("FolgaOtRodaRegistrar")
function registrar.onLogin(player)
	player:registerEvent("FolgaOtRodaLogout")
	player:registerEvent("FolgaOtRodaNivel")
	return true
end
registrar:register()

-- !roda: resumo dos pontos (e "!roda zerar" em zona de protecao)
local cmd = TalkAction("!roda")
function cmd.onSay(player, words, param)
	if param:lower():find("zerar") then
		if not naZonaSegura(player) then
			player:sendCancelMessage("A Roda do Destino so muda em zona de protecao.")
			return false
		end
		local z = {}
		for i = 1, 36 do z[i] = 0 end
		gravarPontos(player, z)
		aplicar(player)
		player:sendTextMessage(MESSAGE_INFO_DESCR, "[Roda do Destino] Roda zerada.")
		return false
	end
	local b = aplicar(player)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
		"[Roda do Destino] %d de %d pontos usados: +%d vida, +%d mana, +%d de capacidade, %.2f%% de mitigacao, +%d skill, %.2f%% de roubo de vida, %.2f%% de roubo de mana. Abra no botao Wheel of Destiny (zona de protecao para mudar).",
		soma(lerPontos(player)), pontosDisponiveis(player), b.vida, b.mana, b.cap, b.mitigacao, b.skill, b.rouboVida, b.rouboMana))
	return false
end
cmd:separator(" ")
cmd:register()
