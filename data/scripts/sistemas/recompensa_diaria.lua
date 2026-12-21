--[[
	Recompensa diaria (Daily Reward) do Tibia atual: uma por dia, numa sequencia de 7 dias.
	Pegar em dias seguidos faz a sequencia andar; pular um dia volta para o dia 1. Depois do dia 7 recomeca.
	O dia vira a meia-noite do servidor.

	Dias: 1) 10.000 de ouro  2) pocoes  3) 25.000 de ouro  4) mais pocoes  5) 1 hora de +50% de experiencia
	      6) 50.000 de ouro  7) 100.000 de ouro e 1 exalted core
	As pocoes dependem da vocacao (vida para knights, mana para magos, as duas para paladins e monks).

	Comando: !diario (ou !daily). Progresso no KV do jogador: diario.dia (dia do ano em que pegou), diario.seq.
]]

local CORE = 37110
local POCOES = {
	vida = {[1] = 266, [2] = 236, [3] = 239},  -- health, strong health, great health
	mana = {[1] = 268, [2] = 237, [3] = 238},  -- mana, strong mana, great mana
}

local function nivelPocao(player)
	local lv = player:getLevel()
	return lv >= 80 and 3 or (lv >= 50 and 2 or 1)
end

local function pocoes(player, quantidade)
	local base = player:getVocation():getBaseId()
	local n = nivelPocao(player)
	local feitos = {}
	local function dar(tipo, q)
		local id = POCOES[tipo][n]
		player:addItem(id, q)
		feitos[#feitos + 1] = q .. "x " .. ItemType(id):getPluralName()
	end
	if base == 4 then
		dar("vida", quantidade)
	elseif base == 1 or base == 2 then
		dar("mana", quantidade)
	else
		dar("vida", math.ceil(quantidade / 2))
		dar("mana", math.floor(quantidade / 2))
	end
	return table.concat(feitos, " e ")
end

local RECOMPENSAS = {
	function(p) p:addMoney(10000) return "10.000 de ouro" end,
	function(p) return pocoes(p, 25) end,
	function(p) p:addMoney(25000) return "25.000 de ouro" end,
	function(p) return pocoes(p, 50) end,
	function(p)
		p:kv():scoped("diario"):set("bonusXp", os.time() + 3600)
		return "1 hora de +50% de experiencia"
	end,
	function(p) p:addMoney(50000) return "50.000 de ouro" end,
	function(p)
		p:addMoney(100000)
		p:addItem(CORE, 1)
		return "100.000 de ouro e 1 exalted core"
	end,
}

-- numero do dia (muda a meia-noite do servidor)
local function diaDoServidor()
	local t = os.date("*t")
	return math.floor(os.time({year = t.year, month = t.month, day = t.day, hour = 12}) / 86400)
end

local function pegar(player)
	local kv = player:kv():scoped("diario")
	local dia = diaDoServidor()
	local ultimo = kv:get("dia") or -10
	if ultimo == dia then
		local t = os.date("*t")
		local amanha = os.time({year = t.year, month = t.month, day = t.day + 1, hour = 0})
		local falta = amanha - os.time()
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Voce ja pegou a recompensa de hoje. A proxima sai em %dh%02d.", math.floor(falta / 3600), math.floor(falta % 3600 / 60)))
		return
	end
	local seq = (ultimo == dia - 1) and ((kv:get("seq") or 0) % 7 + 1) or 1
	local texto = RECOMPENSAS[seq](player)
	kv:set("dia", dia)
	kv:set("seq", seq)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Recompensa diaria (dia %d de 7): %s. Volte amanha para o dia %d.", seq, texto, seq % 7 + 1))
	player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
end

local xp = EventCallback
xp.onGainExperience = function(player, source, exp, rawExp)
	if source and source:isMonster() and (player:kv():scoped("diario"):get("bonusXp") or 0) > os.time() then
		return exp * 1.5
	end
	return exp
end
xp:register()

local entrar = CreatureEvent("SistemaDiarioLogin")
function entrar.onLogin(player)
	if (player:kv():scoped("diario"):get("dia") or -10) ~= diaDoServidor() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Sua recompensa diaria esta esperando: digite !diario.")
	end
	return true
end
entrar:register()

local cmd = TalkAction("!diario", "!daily")
COMANDOS_OT.diario = function(player, words, param)
	pegar(player)
	return false
end
cmd.onSay = COMANDOS_OT.diario
cmd:register()
