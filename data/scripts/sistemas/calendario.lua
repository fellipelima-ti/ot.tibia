--[[
	FolgaOt - calendario de eventos automatico (horario de Brasilia)
	  sabado e domingo: +50% de experiencia
	  terca: skills em dobro      quarta: loot em dobro
	  todo dia as 15h e as 21h: invasao (um tema de monstros ataca uma cidade em ondas, boss no fim)
	Avisos no jogo (10 minutos antes e no comeco), !eventos, e na pagina inicial do site (tabela folgaot_eventos).
	Equipe: /invasao [cidade] comeca uma invasao agora.
]]

CALENDARIO_OT = CALENDARIO_OT or {}

local FUSO = -3 * 3600 -- Brasilia (sem horario de verao)
local DIAS = {[1] = "domingo", [2] = "segunda", [3] = "terca", [4] = "quarta", [5] = "quinta", [6] = "sexta", [7] = "sabado"}

local ESPECIAIS = {
	{dias = {[1] = true, [7] = true}, tipo = "xp", valor = 50, nome = "Fim de semana de experiencia (+50%)"},
	{dias = {[3] = true}, tipo = "skill", valor = 100, nome = "Terca das skills (skills em dobro)"},
	{dias = {[4] = true}, tipo = "loot", valor = 100, nome = "Quarta do loot (loot em dobro)"},
}

local INVASAO_HORAS = {15, 21}
local CIDADES = { -- town id do mapa
	{8, "Thais"}, {6, "Carlin"}, {9, "Venore"}, {5, "Ab'Dendriel"}, {11, "Edron"},
	{13, "Darashia"}, {10, "Ankrahmun"}, {15, "Port Hope"}, {14, "Liberty Bay"}, {7, "Kazordoon"},
}
local TEMAS = {
	{nome = "Orcs", monstros = {"Orc", "Orc Warrior", "Orc Spearman", "Orc Berserker", "Orc Leader"}, boss = "Orc Warlord"},
	{nome = "Minotauros", monstros = {"Minotaur", "Minotaur Archer", "Minotaur Guard", "Minotaur Mage"}, boss = "The Horned Fox"},
	{nome = "Mortos-vivos", monstros = {"Skeleton", "Ghoul", "Mummy", "Vampire", "Bonebeast"}, boss = "Lich"},
	{nome = "Dragoes", monstros = {"Dragon", "Dragon Hatchling", "Dragon Lord Hatchling", "Dragon Lord"}, boss = "Demodras"},
	{nome = "Ciclopes", monstros = {"Cyclops", "Cyclops Drone", "Cyclops Smith"}, boss = "Behemoth"},
	{nome = "Demonios", monstros = {"Fire Devil", "Demon Skeleton", "Hellspawn", "Fury"}, boss = "Demon"},
}
local ONDAS = {{minuto = 0, qtd = 15}, {minuto = 3, qtd = 20}, {minuto = 6, qtd = 25}, {minuto = 9, qtd = 10, boss = true}}
local LIMPEZA_MIN = 40

local function agora()
	return os.date("!*t", os.time() + FUSO)
end

local function hojeEspecial(tipo)
	local d = agora().wday
	for _, e in ipairs(ESPECIAIS) do
		if e.tipo == tipo and e.dias[d] then
			return e
		end
	end
end
CALENDARIO_OT.hojeEspecial = hojeEspecial

local function temaDoDia(dia)
	return TEMAS[(dia % #TEMAS) + 1]
end

local function cidadeDa(dia, hora)
	return CIDADES[((dia * 2 + (hora >= 18 and 1 or 0)) % #CIDADES) + 1]
end

local function diaNumero()
	return math.floor((os.time() + FUSO) / 86400)
end

-- ------------------------------------------------------------------ invasao
local invasao = nil -- {cidade, tema, ids = {}}

local function lugares(centro, qtd)
	local lista, tentativas = {}, 0
	while #lista < qtd and tentativas < qtd * 40 do
		tentativas = tentativas + 1
		local ang, r = math.random() * 2 * math.pi, math.random(12, 30)
		local pos = Position(centro.x + math.floor(math.cos(ang) * r), centro.y + math.floor(math.sin(ang) * r), centro.z)
		local tile = Tile(pos)
		if tile and tile:isWalkable(true, true, true, true) then
			lista[#lista + 1] = pos
		end
	end
	return lista
end

local function nomesValidos(lista)
	local ok = {}
	for _, n in ipairs(lista) do
		if MonsterType(n) then
			ok[#ok + 1] = n
		end
	end
	return ok
end

local function onda(n)
	if not invasao then
		return
	end
	local o = ONDAS[n]
	local town = Town(invasao.cidade[1])
	if not town then
		return
	end
	local centro = town:getTemplePosition()
	local monstros = nomesValidos(invasao.tema.monstros)
	local criados = 0
	for _, pos in ipairs(lugares(centro, o.qtd)) do
		local nome = monstros[math.random(#monstros)]
		local m = nome and Game.createMonster(nome, pos, false, true)
		if m then
			invasao.ids[#invasao.ids + 1] = m:getId()
			criados = criados + 1
		end
	end
	if o.boss and MonsterType(invasao.tema.boss) then
		local pos = lugares(centro, 1)[1]
		local b = pos and Game.createMonster(invasao.tema.boss, pos, false, true)
		if b then
			invasao.ids[#invasao.ids + 1] = b:getId()
			Game.broadcastMessage(string.format("[Invasao] %s chegou a %s! Derrote o chefe da invasao.", invasao.tema.boss, invasao.cidade[2]), MESSAGE_EVENT_ADVANCE)
		end
	elseif n > 1 then
		Game.broadcastMessage(string.format("[Invasao] Mais %s chegando a %s (onda %d)!", invasao.tema.nome:lower(), invasao.cidade[2], n), MESSAGE_STATUS_WARNING)
	end
end

local function limpar()
	if not invasao then
		return
	end
	local sobrou = 0
	for _, id in ipairs(invasao.ids) do
		local m = Monster(id)
		if m then
			m:getPosition():sendMagicEffect(CONST_ME_POFF)
			m:remove()
			sobrou = sobrou + 1
		end
	end
	Game.broadcastMessage(string.format("[Invasao] A invasao de %s acabou.%s", invasao.cidade[2],
		sobrou > 0 and string.format(" %d invasores fugiram.", sobrou) or " A cidade foi salva!"), MESSAGE_EVENT_ADVANCE)
	invasao = nil
end

function CALENDARIO_OT.comecarInvasao(cidade, tema)
	if invasao then
		return false, "Ja tem uma invasao acontecendo em " .. invasao.cidade[2] .. "."
	end
	local d = diaNumero()
	cidade = cidade or cidadeDa(d, agora().hour)
	tema = tema or temaDoDia(d)
	if not Town(cidade[1]) then
		return false, "Cidade nao encontrada no mapa."
	end
	invasao = {cidade = cidade, tema = tema, ids = {}}
	Game.broadcastMessage(string.format("[Invasao] %s estao atacando %s! Defendam a cidade: 4 ondas e um chefe no fim.", tema.nome, cidade[2]), MESSAGE_EVENT_ADVANCE)
	if FOLGAOT_DISCORD then
		FOLGAOT_DISCORD.enviar(string.format(":rotating_light: **Invasao!** %s estao atacando **%s**. Entre e defenda a cidade!", tema.nome, cidade[2]))
	end
	for i, o in ipairs(ONDAS) do
		addEvent(onda, o.minuto * 60 * 1000 + 2000, i)
	end
	addEvent(limpar, LIMPEZA_MIN * 60 * 1000)
	return true
end

-- ------------------------------------------------------------------ bonus dos dias especiais
local xp = EventCallback
xp.onGainExperience = function(player, source, exp, rawExp)
	local e = hojeEspecial("xp")
	if e and source and source:isMonster() then
		return exp * (1 + e.valor / 100)
	end
	return exp
end
xp:register()

local skill = EventCallback
skill.onGainSkillTries = function(player, skillId, tries)
	local e = hojeEspecial("skill")
	if e then
		return tries * (1 + e.valor / 100)
	end
	return tries
end
skill:register()

local loot = EventCallback
loot.onDropLoot = function(monster, corpse)
	if not hojeEspecial("loot") or monster:getMaster() or not Player(corpse:getCorpseOwner()) then
		return
	end
	if FOLGAOT_BOSSES_RECOMPENSA and FOLGAOT_BOSSES_RECOMPENSA[monster:getName():lower()] then
		return
	end
	for _, item in ipairs(monster:getType():getLoot()) do
		corpse:createLootItem(item)
	end
end
loot:register(-1)

-- ------------------------------------------------------------------ agenda (site e !eventos)
local function proximos(n)
	local lista = {}
	local base = os.time() + FUSO
	local t0 = agora()
	for dd = 0, 7 do
		local t = os.date("!*t", base + dd * 86400)
		local dia = math.floor((base + dd * 86400) / 86400)
		for _, e in ipairs(ESPECIAIS) do
			if e.dias[t.wday] then
				lista[#lista + 1] = {texto = e.nome, dia = dd, hora = -1, wday = t.wday}
			end
		end
		for _, h in ipairs(INVASAO_HORAS) do
			if dd > 0 or h > t0.hour then
				local c, tema = cidadeDa(dia, h), temaDoDia(dia)
				lista[#lista + 1] = {texto = string.format("Invasao: %s em %s", tema.nome, c[2]), dia = dd, hora = h, wday = t.wday}
			end
		end
	end
	local saida = {}
	for _, e in ipairs(lista) do
		if #saida >= n then break end
		saida[#saida + 1] = e
	end
	return saida
end

local function quandoTexto(e)
	local d = e.dia == 0 and "hoje" or (e.dia == 1 and "amanha" or DIAS[e.wday])
	return e.hora >= 0 and string.format("%s as %dh", d, e.hora) or string.format("%s (o dia todo)", d)
end

local function gravarAgenda()
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_eventos` (
		`ordem` tinyint unsigned NOT NULL, `quando` varchar(40) NOT NULL, `texto` varchar(120) NOT NULL,
		`hoje` tinyint(1) NOT NULL DEFAULT 0, PRIMARY KEY (`ordem`)) ENGINE=InnoDB DEFAULT CHARSET=utf8]])
	db.query("DELETE FROM `folgaot_eventos`")
	for i, e in ipairs(proximos(8)) do
		db.query(string.format("INSERT INTO `folgaot_eventos` (`ordem`, `quando`, `texto`, `hoje`) VALUES (%d, %s, %s, %d)",
			i, db.escapeString(quandoTexto(e)), db.escapeString(e.texto), e.dia == 0 and 1 or 0))
	end
end

local ultimoMinuto, ultimaHoraAgenda = -1, -1
local relogio = GlobalEvent("FolgaOtCalendario")
function relogio.onThink(interval)
	local t = agora()
	local minuto = t.hour * 60 + t.min
	if minuto == ultimoMinuto then
		return true
	end
	ultimoMinuto = minuto
	for _, h in ipairs(INVASAO_HORAS) do
		if t.hour == h - 1 and t.min == 50 then
			local d = diaNumero()
			local c, tema = cidadeDa(d, h), temaDoDia(d)
			Game.broadcastMessage(string.format("[Invasao] Em 10 minutos: %s vao atacar %s!", tema.nome, c[2]), MESSAGE_EVENT_ADVANCE)
			if FOLGAOT_DISCORD then
				FOLGAOT_DISCORD.enviar(string.format(":hourglass: Em 10 minutos: %s vao atacar **%s**!", tema.nome, c[2]))
			end
		elseif t.hour == h and t.min == 0 then
			CALENDARIO_OT.comecarInvasao()
		end
	end
	if t.hour == 0 and t.min == 1 then
		local e = hojeEspecial("xp") or hojeEspecial("skill") or hojeEspecial("loot")
		if e then
			Game.broadcastMessage("[Evento] Hoje: " .. e.nome .. "!", MESSAGE_EVENT_ADVANCE)
			if FOLGAOT_DISCORD then
				FOLGAOT_DISCORD.enviar(":tada: Evento de hoje no FolgaOt: **" .. e.nome .. "**!")
			end
		end
	end
	if t.hour ~= ultimaHoraAgenda then
		ultimaHoraAgenda = t.hour
		gravarAgenda()
	end
	return true
end
relogio:interval(20000)
relogio:register()

local login = CreatureEvent("FolgaOtCalendarioLogin")
function login.onLogin(player)
	local hoje = {}
	for _, tipo in ipairs({"xp", "skill", "loot"}) do
		local e = hojeEspecial(tipo)
		if e then hoje[#hoje + 1] = e.nome end
	end
	if #hoje > 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Evento] Hoje: " .. table.concat(hoje, ", ") .. ".")
	end
	return true
end
login:register()

local comando = TalkAction("!eventos")
function comando.onSay(player, words, param)
	local linhas = {"Calendario de eventos do FolgaOt (horario de Brasilia):", ""}
	for _, e in ipairs(proximos(10)) do
		linhas[#linhas + 1] = string.format("- %s: %s", quandoTexto(e), e.texto)
	end
	linhas[#linhas + 1] = ""
	linhas[#linhas + 1] = "Sabado e domingo +50% de experiencia; terca skills em dobro; quarta loot em dobro;"
	linhas[#linhas + 1] = "invasoes todo dia as 15h e as 21h."
	player:showTextDialog(2187, table.concat(linhas, "\n"))
	return false
end
comando:register()

local gm = TalkAction("/invasao")
function gm.onSay(player, words, param)
	if not player:getGroup():getAccess() then
		return true
	end
	local cidade
	if param ~= "" then
		for _, c in ipairs(CIDADES) do
			if c[2]:lower():find(param:lower(), 1, true) then cidade = c end
		end
		if not cidade then
			player:sendCancelMessage("Cidade nao encontrada. Opcoes: Thais, Carlin, Venore, Ab'Dendriel, Edron, Darashia, Ankrahmun, Port Hope, Liberty Bay, Kazordoon.")
			return false
		end
	end
	local ok, erro = CALENDARIO_OT.comecarInvasao(cidade)
	if not ok then
		player:sendCancelMessage(erro)
	end
	return false
end
gm:separator(" ")
gm:register()

local inicio = GlobalEvent("FolgaOtCalendarioInicio")
function inicio.onStartup()
	gravarAgenda()
	return true
end
inicio:register()
