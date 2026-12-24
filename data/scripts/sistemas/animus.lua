--[[
	FolgaOt - Animus Mastery (dominio de alma), parte do Soul Pit do Tibia atual
	Vencer o Soul Pit de uma criatura (data/scripts/canary/global/quests/soulpit/soulpit_fight.lua) desbloqueia o
	dominio dela para sempre:
	  - +10% de experiencia contra essa criatura;
	  - +0,1% de experiencia geral por dominio desbloqueado, ate +4%.
	Dados: KV do personagem (scoped "animus", chave = nome da criatura em minusculas). !animus lista os dominios.
]]

ANIMUS_OT = ANIMUS_OT or {}

local BONUS_CRIATURA = 10   -- % contra a criatura dominada
local BONUS_POR_DOMINIO = 0.1
local BONUS_MAXIMO = 4

local function kv(player)
	return player:kv():scoped("animus")
end

function ANIMUS_OT.tem(player, nome)
	return kv(player):get(nome:lower()) ~= nil
end

function ANIMUS_OT.lista(player)
	local nomes = {}
	for _, chave in ipairs(kv(player):keys() or {}) do
		nomes[#nomes + 1] = kv(player):get(chave) or chave
	end
	table.sort(nomes)
	return nomes
end

function ANIMUS_OT.bonusGeral(player)
	return math.min(BONUS_MAXIMO, #ANIMUS_OT.lista(player) * BONUS_POR_DOMINIO)
end

-- chamado pelo Soul Pit do Canary ao vencer a luta
function Player.addAnimusMastery(self, nome)
	if type(nome) ~= "string" or nome == "" then
		return false
	end
	local mt = MonsterType(nome)
	nome = mt and mt:name() or nome
	if ANIMUS_OT.tem(self, nome) then
		return false
	end
	kv(self):set(nome:lower(), nome)
	self:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
		"[Animus Mastery] Voce dominou a alma de %s: +%d%% de experiencia contra essa criatura. Experiencia geral: +%.1f%% (%d dominios).",
		nome, BONUS_CRIATURA, ANIMUS_OT.bonusGeral(self), #ANIMUS_OT.lista(self)))
	self:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
	return true
end

function Player.hasAnimusMastery(self, nome)
	return ANIMUS_OT.tem(self, nome)
end

function Player.getAnimusMasteryCount(self)
	return #ANIMUS_OT.lista(self)
end

local xp = EventCallback
xp.onGainExperience = function(player, source, exp, rawExp)
	if not source or not source:isMonster() or source:getMaster() then
		return exp
	end
	local bonus = ANIMUS_OT.bonusGeral(player)
	if ANIMUS_OT.tem(player, source:getName()) then
		bonus = bonus + BONUS_CRIATURA
	end
	if bonus > 0 then
		return exp * (1 + bonus / 100)
	end
	return exp
end
xp:register()

local comando = TalkAction("!animus")
function comando.onSay(player, words, param)
	local lista = ANIMUS_OT.lista(player)
	if #lista == 0 then
		player:sendTextMessage(MESSAGE_INFO_DESCR,
			"[Animus Mastery] Voce ainda nao dominou nenhuma alma. Use uma soul core no Soul Pit e venca a luta para ganhar +10% de experiencia contra a criatura.")
		return false
	end
	player:showTextDialog(49164, string.format("Animus Mastery: %d dominios\nExperiencia geral: +%.1f%% (ate +%d%%)\nContra cada criatura dominada: +%d%%\n\n%s",
		#lista, ANIMUS_OT.bonusGeral(player), BONUS_MAXIMO, BONUS_CRIATURA, table.concat(lista, "\n")))
	return false
end
comando:register()
