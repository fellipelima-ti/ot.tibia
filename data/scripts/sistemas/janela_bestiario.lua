--[[
	Janela do Bestiario, Charms e Bosstiary (cliente/mods/folgaot_bestiario, opcode 205) e ponte para a Cyclopedia
	oficial do OTClient (acoes cy_*). Os dados vem de BESTIARIO_OT (monstros do Canary) e o progresso do KV do jogador
	(sistemas/bestiario.lua e charms.lua). As acoes (desbloquear, usar, tirar charm) passam pelo comando !charm.
]]

local OPCODE = 205
local POR_PAGINA = 60

local NIVEIS_BOSS = {
	[RARITY_BANE] = {{25, 100, 300}, {5, 15, 30}, "Bane"},
	[RARITY_ARCHFOE] = {{5, 20, 60}, {10, 30, 60}, "Archfoe"},
	[RARITY_NEMESIS] = {{1, 3, 5}, {10, 30, 60}, "Nemesis"},
}
local CATEGORIA_BOSS = {[RARITY_BANE] = 0, [RARITY_ARCHFOE] = 1, [RARITY_NEMESIS] = 2}

local TEXTO_CHARM = {
	wound = "Dano fisico extra de 5% da vida do monstro (10% de chance por golpe)",
	enflame = "Dano de fogo extra de 5% da vida do monstro (10% de chance por golpe)",
	poison = "Dano de terra extra de 5% da vida do monstro (10% de chance por golpe)",
	freeze = "Dano de gelo extra de 5% da vida do monstro (10% de chance por golpe)",
	zap = "Dano de energia extra de 5% da vida do monstro (10% de chance por golpe)",
	curse = "Dano de morte extra de 5% da vida do monstro (10% de chance por golpe)",
	divine = "Dano sagrado extra de 5% da vida do monstro (10% de chance por golpe)",
	dodge = "10% de chance de desviar de um ataque do monstro",
	parry = "10% de chance de devolver ao monstro o dano que ele causou",
}
local ORDEM_CHARMS = {"wound", "enflame", "poison", "freeze", "zap", "curse", "divine", "dodge", "parry"}
-- ids dos charms na Cyclopedia do cliente (os mesmos do Tibia atual)
local CHARM_ID = {wound = 0, enflame = 1, poison = 2, freeze = 3, zap = 4, curse = 5, parry = 7, dodge = 8, divine = 16}
local CHARM_POR_ID = {}
for k, id in pairs(CHARM_ID) do
	CHARM_POR_ID[id] = k
end

local NOME_EL = {[COMBAT_PHYSICALDAMAGE] = "fisico", [COMBAT_FIREDAMAGE] = "fogo", [COMBAT_EARTHDAMAGE] = "terra",
	[COMBAT_ICEDAMAGE] = "gelo", [COMBAT_ENERGYDAMAGE] = "energia", [COMBAT_DEATHDAMAGE] = "morte", [COMBAT_HOLYDAMAGE] = "sagrado",
	[COMBAT_DROWNDAMAGE] = "afogamento", [COMBAT_LIFEDRAIN] = "roubo de vida", [COMBAT_MANADRAIN] = "roubo de mana"}

-- ------------------------------------------------------------------ dados
local classes, monstros, bosses = nil, nil, nil
local function montar()
	if classes then
		return
	end
	classes, monstros, bosses = {}, {}, {}
	for _, info in pairs(BESTIARIO_OT and BESTIARIO_OT.porNome or {}) do
		if info.raceId and info.total and info.total > 0 and info.classe and MonsterType(info.nome) then
			monstros[#monstros + 1] = info
			classes[info.classe] = classes[info.classe] or {}
			table.insert(classes[info.classe], info)
		end
		if info.bossRaceId and MonsterType(info.nome) then
			bosses[#bosses + 1] = info
		end
	end
	local porNome = function(a, b) return a.nome < b.nome end
	table.sort(monstros, porNome)
	table.sort(bosses, porNome)
	for _, l in pairs(classes) do
		table.sort(l, porNome)
	end
end

local function etapa(info, n)
	if n >= info.total then
		return 3
	elseif n >= (info.segundo or info.total) then
		return 2
	elseif n >= (info.primeiro or 1) then
		return 1
	end
	return 0
end

local function progresso(player)
	return player:kv():scoped("bestiario"):tudo()
end

local function charmsDo(player)
	local kv = player:kv():scoped("charms")
	local t = {}
	for _, k in ipairs(ORDEM_CHARMS) do
		t[k] = {tem = kv:get(k) and true or false, raca = kv:get("uso." .. k)}
	end
	return t
end

local function charmNaRaca(estado, raceId)
	for k, c in pairs(estado) do
		if c.raca == raceId then
			return k
		end
	end
end

local function lootDe(mt)
	local lt = {}
	for _, l in ipairs(mt:getLoot()) do
		local it = ItemType(l.itemId)
		if it and it:getId() ~= 0 and #lt < 40 then
			lt[#lt + 1] = {it:getName(), it:getClientId(), math.floor(l.chance / 10) / 100, l.maxCount or 1}
		end
	end
	return lt
end

-- ------------------------------------------------------------------ nossa janela
local function lista(player, busca, pagina)
	montar()
	local prog = progresso(player)
	busca = (busca or ""):lower()
	local itens, completos = {}, 0
	for _, info in ipairs(monstros) do
		local n = prog[tostring(info.raceId)] or 0
		if n > 0 then
			local e = etapa(info, n)
			if e == 3 then
				completos = completos + 1
			end
			if busca == "" or info.nome:lower():find(busca, 1, true) then
				itens[#itens + 1] = {info.nome, math.min(n, info.total), info.total, e}
			end
		end
	end
	pagina = math.max(1, tonumber(pagina) or 1)
	local fatia = {}
	for i = (pagina - 1) * POR_PAGINA + 1, math.min(#itens, pagina * POR_PAGINA) do
		fatia[#fatia + 1] = itens[i]
	end
	return {itens = fatia, total = #itens, pagina = pagina, porPagina = POR_PAGINA, completos = completos, pontos = prog.pontos or 0}
end

local function detalhe(player, nome)
	local info = BESTIARIO_OT.porNome[(nome or ""):lower()]
	local mt = info and info.raceId and info.total and MonsterType(info.nome)
	if not mt then
		return nil
	end
	local n = player:kv():scoped("bestiario"):get(tostring(info.raceId)) or 0
	local e = etapa(info, n)
	local estado = charmsDo(player)
	local k = charmNaRaca(estado, info.raceId)
	local d = {nome = info.nome, mortes = math.min(n, info.total), total = info.total, pontos = info.charms or 0, etapa = e,
		look = lookDe(mt), charm = k and CHARMS_OT[k].nome or nil}
	if e >= 1 then
		d.vida, d.exp, d.vel = mt:maxHealth(), mt:experience(), mt:baseSpeed()
	end
	if e >= 2 then
		local el = {}
		for tipo, pct in pairs(mt:getElementList()) do
			if pct ~= 0 and NOME_EL[tipo] then
				el[#el + 1] = {NOME_EL[tipo], pct}
			end
		end
		d.el = el
		d.loot = lootDe(mt)
	end
	return d
end

local function estadoCharms(player)
	local estado = charmsDo(player)
	local l = {}
	for _, k in ipairs(ORDEM_CHARMS) do
		local c = estado[k]
		local raca = c.raca and BESTIARIO_OT.porRaca[c.raca]
		l[#l + 1] = {k, CHARMS_OT[k].nome, CHARMS_OT[k].custo, TEXTO_CHARM[k], c.tem, raca and raca.nome or ""}
	end
	return {charms = l, pontos = player:kv():scoped("bestiario"):get("pontos") or 0}
end

local function linhaBoss(prog, info)
	local niv = NIVEIS_BOSS[info.bossRaridade or RARITY_ARCHFOE] or NIVEIS_BOSS[RARITY_ARCHFOE]
	local n = prog[tostring(info.bossRaceId)] or 0
	local l = 0
	for i, meta in ipairs(niv[1]) do
		if n >= meta then
			l = i
		end
	end
	local prox = niv[1][math.min(3, l + 1)]
	return {info.nome, n, prox, l, niv[3]}, niv
end

local function listaBosses(player, busca, pagina)
	montar()
	local prog = player:kv():scoped("bosstiary"):tudo()
	busca = (busca or ""):lower()
	local itens, mestres = {}, 0
	for _, info in ipairs(bosses) do
		local linha = linhaBoss(prog, info)
		if linha[4] == 3 then
			mestres = mestres + 1
		end
		if busca == "" or info.nome:lower():find(busca, 1, true) then
			itens[#itens + 1] = linha
		end
	end
	table.sort(itens, function(a, b)
		if (a[2] > 0) ~= (b[2] > 0) then
			return a[2] > 0
		end
		return a[1] < b[1]
	end)
	pagina = math.max(1, tonumber(pagina) or 1)
	local fatia = {}
	for i = (pagina - 1) * POR_PAGINA + 1, math.min(#itens, pagina * POR_PAGINA) do
		fatia[#fatia + 1] = itens[i]
	end
	return {itens = fatia, total = #itens, pagina = pagina, porPagina = POR_PAGINA, mestres = mestres, pontos = prog.pontos or 0, bonus = 0}
end

local function detalheBoss(player, nome)
	local info = BESTIARIO_OT.porNome[(nome or ""):lower()]
	local mt = info and info.bossRaceId and MonsterType(info.nome)
	if not mt then
		return nil
	end
	local prog = player:kv():scoped("bosstiary"):tudo()
	local linha, niv = linhaBoss(prog, info)
	local ganhos = 0
	for i = 1, linha[4] do
		ganhos = ganhos + niv[2][i]
	end
	local d = {nome = info.nome, mortes = linha[2], nivel = linha[4], classe = niv[3], metas = niv[1], pts = niv[2],
		pontos = ganhos, look = lookDe(mt)}
	if linha[2] > 0 then
		d.vida, d.exp = mt:maxHealth(), mt:experience()
		d.loot = lootDe(mt)
	end
	return d
end

-- ------------------------------------------------------------------ Cyclopedia oficial do cliente
local function nivelCy(info, n)
	if n <= 0 then
		return 0
	end
	return etapa(info, n) + 1
end

local function cyRacas(player)
	montar()
	local prog = progresso(player)
	local l = {}
	for classe, lista in pairs(classes) do
		local conhecidos = 0
		for _, info in ipairs(lista) do
			if (prog[tostring(info.raceId)] or 0) > 0 then
				conhecidos = conhecidos + 1
			end
		end
		l[#l + 1] = {bestClass = classe, count = #lista, unlockedCount = conhecidos}
	end
	table.sort(l, function(a, b) return a.bestClass < b.bestClass end)
	return l
end

local function cyOverview(player, classe, ids)
	montar()
	local prog = progresso(player)
	local escolhidos = {}
	if type(ids) == "table" and #ids > 0 then
		for _, id in ipairs(ids) do
			escolhidos[#escolhidos + 1] = BESTIARIO_OT.porRaca[tonumber(id) or 0]
		end
	else
		escolhidos = classes[classe or ""] or {}
	end
	local l = {}
	for _, info in ipairs(escolhidos) do
		if info.total then
			local animus = ANIMUS_OT and ANIMUS_OT.tem(player, info.nome) and 10 or 0
			l[#l + 1] = {id = info.raceId, currentLevel = nivelCy(info, prog[tostring(info.raceId)] or 0), creatureAnimusMasteryBonus = animus}
		end
	end
	return l
end

local ORDEM_EL = {COMBAT_PHYSICALDAMAGE, COMBAT_FIREDAMAGE, COMBAT_EARTHDAMAGE, COMBAT_ENERGYDAMAGE, COMBAT_ICEDAMAGE,
	COMBAT_HOLYDAMAGE, COMBAT_DEATHDAMAGE, COMBAT_HEALING}
local function cyMonstro(player, id)
	local info = BESTIARIO_OT.porRaca[tonumber(id) or 0]
	local mt = info and info.total and MonsterType(info.nome)
	if not mt then
		return nil
	end
	local n = player:kv():scoped("bestiario"):get(tostring(info.raceId)) or 0
	local nivel = nivelCy(info, n)
	local d = {id = info.raceId, ocorrence = info.ocorrencia or 0, difficulty = info.estrelas or 0, killCounter = n,
		thirdDifficulty = info.primeiro or 0, secondUnlock = info.segundo or 0, lastProgressKillCount = info.total,
		currentLevel = nivel, maxHealth = 0, experience = 0, speed = 0, armor = 0, mitigation = 0, charmValue = info.charms or 0,
		attackMode = 0, combat = {}, loot = {}, location = info.locais or "",
		AnimusMasteryPoints = ANIMUS_OT and ANIMUS_OT.tem(player, info.nome) and 1 or 0,
		AnimusMasteryBonus = ANIMUS_OT and ANIMUS_OT.tem(player, info.nome) and 10 or 0}
	if nivel >= 2 then
		d.maxHealth, d.experience, d.speed, d.armor = mt:maxHealth(), mt:experience(), mt:baseSpeed(), mt:armor()
		d.mitigation = math.floor(mt:defense() / 10)
		for _, a in ipairs(mt:getAttackList()) do
			if a.range and a.range > 1 then
				d.attackMode = 1
			end
		end
	end
	if nivel >= 3 then
		local el = mt:getElementList()
		for i, tipo in ipairs(ORDEM_EL) do
			d.combat[i] = 100 - (el[tipo] or 0)
		end
		for _, l in ipairs(mt:getLoot()) do
			local it = ItemType(l.itemId)
			if it and it:getId() ~= 0 and #d.loot < 40 then
				local c = l.chance / 1000
				local dif = c >= 25 and 0 or (c >= 5 and 1 or (c >= 1 and 2 or (c >= 0.2 and 3 or 4)))
				d.loot[#d.loot + 1] = {itemId = it:getClientId(), name = it:getName(), diffculty = dif, type = 0, stackable = it:isStackable() and 1 or 0}
			end
		end
	end
	return d
end

local function cyCharms(player)
	montar()
	local prog = progresso(player)
	local estado = charmsDo(player)
	local l = {}
	for _, k in ipairs(ORDEM_CHARMS) do
		local c = estado[k]
		l[#l + 1] = {id = CHARM_ID[k], name = "", description = TEXTO_CHARM[k] .. ".", unlockPrice = CHARMS_OT[k].custo,
			unlocked = c.tem, asignedStatus = c.raca ~= nil, raceId = c.raca or 0, removeRuneCost = 0, tier = 0}
	end
	local completos = {}
	for _, info in ipairs(monstros) do
		if (prog[tostring(info.raceId)] or 0) >= info.total then
			completos[#completos + 1] = info.raceId
		end
	end
	return {points = prog.pontos or 0, resetAllCharmsCost = 0, finishedMonsters = completos, charms = l,
		ouro = player:getMoney() + player:getBankBalance()}
end

local function cyBosstiary(player)
	montar()
	local prog = player:kv():scoped("bosstiary"):tudo()
	local l = {}
	for _, info in ipairs(bosses) do
		l[#l + 1] = {info.bossRaceId, prog[tostring(info.bossRaceId)] or 0, CATEGORIA_BOSS[info.bossRaridade or RARITY_ARCHFOE] or 1}
	end
	return {b = l, pontos = prog.pontos or 0}
end

-- ------------------------------------------------------------------ opcode
local function enviar(player, acao, dados)
	enviarJanela(player, OPCODE, acao, dados)
end

local function charmComando(player, param)
	comandoJanela(player, "charm", param)
	enviar(player, "charms", estadoCharms(player))
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	if acao == "lista" then
		enviar(player, "lista", lista(player, d.busca, d.pagina))
	elseif acao == "detalhe" then
		enviar(player, "detalhe", detalhe(player, d.nome) or {erro = "Monstro desconhecido."})
	elseif acao == "blista" then
		enviar(player, "blista", listaBosses(player, d.busca, d.pagina))
	elseif acao == "bdetalhe" then
		enviar(player, "bdetalhe", detalheBoss(player, d.nome) or {erro = "Boss desconhecido."})
	elseif acao == "charms" then
		enviar(player, "charms", estadoCharms(player))
	elseif acao == "desbloquear" and CHARMS_OT[d.charm or ""] then
		charmComando(player, "desbloquear " .. d.charm)
	elseif acao == "usar" and CHARMS_OT[d.charm or ""] then
		charmComando(player, "usar " .. d.charm .. ", " .. tostring(d.monstro or ""))
	elseif acao == "tirar" and CHARMS_OT[d.charm or ""] then
		charmComando(player, "tirar " .. d.charm)
	elseif acao == "cy_bestiario" then
		enviar(player, "cy_racas", cyRacas(player))
		enviar(player, "cy_charms", cyCharms(player))
	elseif acao == "cy_ouro" then
		enviar(player, "cy_ouro", {ouro = player:getMoney() + player:getBankBalance(), pontos = player:kv():scoped("bestiario"):get("pontos") or 0})
	elseif acao == "cy_overview" then
		enviar(player, "cy_overview", {nome = d.classe or "Result", lista = cyOverview(player, d.classe, d.ids)})
	elseif acao == "cy_monstro" then
		local m = cyMonstro(player, d.id)
		if m then
			enviar(player, "cy_monstro", m)
		end
	elseif acao == "cy_charm" then
		local k = CHARM_POR_ID[tonumber(d.id) or -1]
		if k and d.acao == 0 then
			comandoJanela(player, "charm", "desbloquear " .. k)
		elseif k and d.acao == 1 then
			local info = BESTIARIO_OT.porRaca[tonumber(d.raceId) or 0]
			comandoJanela(player, "charm", "usar " .. k .. ", " .. (info and info.nome or "?"))
		elseif k and d.acao == 2 then
			comandoJanela(player, "charm", "tirar " .. k)
		end
		enviar(player, "cy_charms", cyCharms(player))
	elseif acao == "cy_bosstiary" then
		enviar(player, "cy_bosstiary", cyBosstiary(player))
	end
end
