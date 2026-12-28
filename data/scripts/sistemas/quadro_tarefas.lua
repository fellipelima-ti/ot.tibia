--[[
	FolgaOt - Task Board oficial do Tibia atual (cliente: modules/game_taskboard, ponte no mod folgaot_janelas,
	opcode 224). Tres abas:

	Bounty (tarefa do dia): 3 monstros oferecidos pela dificuldade escolhida (Beginner, Adept, Expert, Master); o
	jogador escolhe 1, mata a quantidade pedida e coleta experiencia, pontos de bounty e 1 ficha de troca. A
	raridade (normal, prata, ouro) multiplica o premio. Trocar as 3 ofertas custa 1 ficha (ate 10); 2 fichas gratis
	por dia ("Claim Daily"). Os pontos de bounty melhoram o talisma, que vale contra o monstro da tarefa ativa:
	dano, roubo de vida, loot extra e chance de contar o abate em dobro no bestiario.

	Preferred List: ate 5 espacos (o 1o gratis) com um monstro preferido (sai 6x mais nas ofertas) e um indesejado
	(nunca sai); mudar custa 10 pontos de bounty.

	Weekly (tarefas da semana, renovam na segunda-feira): escolha a dificuldade; 6 tarefas de matar (uma de
	"qualquer criatura") e 6 de entregar itens de criaturas. Cada tarefa feita da experiencia, pontos de tarefa e
	1 soulseal.

	Soulseals (!soulseal): lutar contra a alma de uma criatura custa soulseals e da a soul core dela (Soul Pit).
	Multiplicador da semana: x1, x2, x3, x5, x8 nos pontos e soulseals conforme as tarefas ja feitas.

	Shop: a loja das tarefas de caca (tarefas_caca.lua), com os mesmos pontos de tarefa.

	Abates: folgaotAoAbater (abates.lua), todo jogador que causou dano conta. Dados no KV ("quadro" e "semana").
]]

local OPCODE = 224
local Q = {}
QUADRO_TAREFAS = Q

local FICHAS_MAX = 10
local FICHAS_DIA = 2
local NOMES_DIF = {"Beginner", "Adept", "Expert", "Master"}
local NIVEL_MIN = {8, 30, 150, 300}
-- faixa de experiencia do monstro por dificuldade e abates pedidos
local BOUNTY = {
	{expMin = 1, expMax = 600, abates = {80, 120}, pontos = 5},
	{expMin = 400, expMax = 3000, abates = {120, 200}, pontos = 10},
	{expMin = 2000, expMax = 12000, abates = {200, 300}, pontos = 20},
	{expMin = 8000, expMax = math.huge, abates = {300, 400}, pontos = 35},
}
local RARIDADE = {[0] = 1, [1] = 1.5, [2] = 2}
-- talisma: nivel maximo, valor inicial e passo (centesimos de %), custo por nivel
local TALISMA = {
	{max = 10, base = 250, passo = 50}, -- dano contra a criatura
	{max = 10, base = 250, passo = 50}, -- roubo de vida
	{max = 10, base = 250, passo = 50}, -- loot extra
	{max = 10, base = 500, passo = 100}, -- abate em dobro no bestiario
}
local function custoTalisma(nivel) return 25 * (nivel + 1) end

-- monstros preferidos e indesejados do bounty: 5 espacos (o 1o gratis), mudar custa pontos de bounty
local PREF_ESPACOS = 5
local PREF_PRECO = {[2] = 300, [3] = 600, [4] = 900, [5] = 1200}
local PREF_CUSTO = 10
local PREF_PESO = 6 -- um preferido entra 6 vezes no sorteio

local SEMANA = {
	qualquer = {300, 600, 1000, 1500},
	abates = {50, 100, 200, 300},
	entrega = {10, 25, 50, 100},
	pontosAbate = {25, 50, 100, 200},
	pontosEntrega = 75,
	tarefas = 6,
	expMult = {0.5, 1, 1.5, 2}, -- niveis de experiencia (em multiplos do que falta para o proximo level) por semana
}

-- ------------------------------------------------------------------ utilidades
local function kv(player, escopo) return player:kv():scoped(escopo) end

local function expParaLevel(l)
	return math.floor((50 * l * l * l) / 3 - 100 * l * l + (850 * l) / 3 - 200)
end

local function umLevel(player)
	local l = player:getLevel()
	return math.max(100, expParaLevel(l + 1) - expParaLevel(l))
end

local function raca(nome)
	local info = BESTIARIO_OT and BESTIARIO_OT.porNome and BESTIARIO_OT.porNome[nome:lower()]
	return info and info.raceId or 0
end

local function hoje() return folgaotDia() end
local function semanaAtual() return math.floor((folgaotDia() - 4) / 7) end -- semanas comecam na segunda
local function diasRestantes() return 7 - ((folgaotDia() - 4) % 7) end

local function pontosTarefa(player) return TAREFAS and TAREFAS.pontos and TAREFAS.pontos(player) or 0 end
local function darPontosTarefa(player, n) if TAREFAS and TAREFAS.darPontos then TAREFAS.darPontos(player, n) end end

local function candidatos(dif, player)
	local b = BOUNTY[dif]
	local lista = {}
	for _, c in ipairs(folgaotMonstrosDoMapa(3)) do
		if c.exp >= b.expMin and c.exp <= b.expMax and raca(c.nome) > 0 then
			lista[#lista + 1] = c
		end
	end
	if #lista < 3 then -- faixa vazia: usa os monstros do level do jogador
		local lo, hi = player:getLevel() / 2, player:getLevel() * 25
		for _, c in ipairs(folgaotMonstrosDoMapa(3)) do
			if c.exp >= lo and c.exp <= hi and raca(c.nome) > 0 then
				lista[#lista + 1] = c
			end
		end
	end
	return lista
end

local function sortear(lista, n, sem)
	local r, usados = {}, {}
	for _ = 1, 200 do
		if #r >= n or #lista == 0 then break end
		local c = lista[math.random(#lista)]
		if not usados[c.nome] and not (sem and sem[c.nome]) then
			usados[c.nome] = true
			r[#r + 1] = c
		end
	end
	return r
end

-- ------------------------------------------------------------------ bounty
local function bounty(player)
	local k = kv(player, "quadro")
	local b = k:get("bounty")
	if type(b) ~= "table" then
		b = {dif = 1, ofertas = {}, ativa = 0, abates = 0, fichas = 3, diaFicha = 0, talisma = {0, 0, 0, 0}}
	end
	b.talisma = b.talisma or {0, 0, 0, 0}
	b.pref = b.pref or {}
	for i = 1, PREF_ESPACOS do
		b.pref[i] = b.pref[i] or {p = 0, u = 0, aberto = i == 1}
	end
	return b
end

local function gravarBounty(player, b) kv(player, "quadro"):set("bounty", b) end

local function pontosBounty(player) return tonumber(kv(player, "quadro"):get("pontos")) or 0 end
local function darPontosBounty(player, n) kv(player, "quadro"):set("pontos", math.max(0, pontosBounty(player) + n)) end

local function novasOfertas(player, b)
	b.ofertas = {}
	b.ativa, b.abates = 0, 0
	local cfg = BOUNTY[b.dif]
	-- metade da experiencia que os abates dao na hora (com o estagio de experiencia do level do jogador)
	local estagio = (Game.getExperienceStage and Game.getExperienceStage(player:getLevel())) or 1
	local lista, pref, indes = {}, {}, {}
	for _, e in ipairs(b.pref or {}) do
		if (e.p or 0) > 0 then pref[e.p] = true end
		if (e.u or 0) > 0 then indes[e.u] = true end
	end
	for _, c in ipairs(candidatos(b.dif, player)) do
		local r = raca(c.nome)
		if not indes[r] then
			for _ = 1, pref[r] and PREF_PESO or 1 do
				lista[#lista + 1] = c
			end
		end
	end
	for _, c in ipairs(sortear(lista, 3)) do
		local sorte = math.random(100)
		local rar = sorte <= 5 and 2 or (sorte <= 30 and 1 or 0)
		local abates = math.random(cfg.abates[1], cfg.abates[2])
		abates = math.floor(abates / 10) * 10
		local xp = math.min(4000000000, math.floor(abates * c.exp * 0.5 * estagio * RARIDADE[rar]))
		b.ofertas[#b.ofertas + 1] = {nome = c.nome, total = abates, xp = xp, pontos = math.floor(cfg.pontos * RARIDADE[rar]), rar = rar}
	end
end

local function valorTalisma(i, nivel)
	local t = TALISMA[i]
	return t.base + t.passo * nivel
end

-- % do talisma contra o monstro (nil se o monstro nao e o da tarefa ativa)
function Q.talisma(player, nomeMonstro, i)
	local b = player:kv():scoped("quadro"):get("bounty")
	if type(b) ~= "table" or (b.ativa or 0) == 0 then
		return nil
	end
	local o = b.ofertas and b.ofertas[b.ativa]
	if not o or o.nome:lower() ~= nomeMonstro:lower() or (b.abates or 0) >= o.total then
		return nil
	end
	return valorTalisma(i, (b.talisma or {})[i] or 0) / 100
end

local function estadoBounty(player)
	local b = bounty(player)
	if #b.ofertas == 0 then
		novasOfertas(player, b)
		gravarBounty(player, b)
	end
	local monstros = {}
	for i, o in ipairs(b.ofertas) do
		local ativa = b.ativa == i
		monstros[#monstros + 1] = {taskIndex = i, raceId = raca(o.nome), currentKills = ativa and b.abates or 0, totalKills = o.total,
			rewardXp = o.xp, rewardPoints = o.pontos, rewardReroll = 1, rarity = o.rar, isActive = ativa and 1 or 0, isCompleted = 0}
	end
	local tal = {}
	for i = 1, 4 do
		local nivel = b.talisma[i] or 0
		local max = nivel >= TALISMA[i].max
		tal[i] = {currentValue = valorTalisma(i, nivel), nextValue = max and 0 or valorTalisma(i, nivel + 1),
			upgradeCost = max and 0 or custoTalisma(nivel), isActiveUpgrade = (not max and pontosBounty(player) >= custoTalisma(nivel)) and 1 or 0}
	end
	return {cab = {rerollPoints = b.fichas, claimDaily = (b.diaFicha ~= hoje()) and 1 or 0, difficulty = b.dif}, monstros = monstros, talisma = tal}
end

-- ------------------------------------------------------------------ semana
local function semana(player)
	local s = kv(player, "semana"):get("dados")
	if type(s) ~= "table" or s.semana ~= semanaAtual() then
		s = {semana = semanaAtual(), dif = 0, qualquer = {total = 0, cur = 0}, abates = {}, entregas = {}, pontos = 0, selos = 0, xpAbate = 0, xpEntrega = 0}
	end
	return s
end

local function gravarSemana(player, s) kv(player, "semana"):set("dados", s) end

local function itensDeEntrega(lista, n)
	local vistos, r = {}, {}
	for _ = 1, 300 do
		if #r >= n then break end
		local c = lista[math.random(#lista)]
		local mt = c and MonsterType(c.nome)
		if mt then
			local loot = mt:getLoot()
			if #loot > 0 then
				local l = loot[math.random(#loot)]
				local it = ItemType(l.itemId)
				if l.chance >= 3000 and it:isStackable() and not vistos[l.itemId] and l.itemId ~= ITEM_GOLD_COIN
					and l.itemId ~= ITEM_PLATINUM_COIN and l.itemId ~= ITEM_CRYSTAL_COIN and it:isPickupable() then
					vistos[l.itemId] = true
					r[#r + 1] = l.itemId
				end
			end
		end
	end
	return r
end

local function comecarSemana(player, dif)
	local s = semana(player)
	if s.dif ~= 0 or not NOMES_DIF[dif] or player:getLevel() < NIVEL_MIN[dif] then
		return false
	end
	s.dif = dif
	s.qualquer = {total = SEMANA.qualquer[dif], cur = 0}
	local lista = candidatos(dif, player)
	s.abates = {}
	for _, c in ipairs(sortear(lista, SEMANA.tarefas - 1)) do
		s.abates[#s.abates + 1] = {nome = c.nome, total = SEMANA.abates[dif], cur = 0}
	end
	s.entregas = {}
	for _, id in ipairs(itensDeEntrega(lista, SEMANA.tarefas)) do
		s.entregas[#s.entregas + 1] = {item = id, total = SEMANA.entrega[dif], entregue = false}
	end
	local total = math.floor(umLevel(player) * SEMANA.expMult[dif])
	s.xpAbate = math.floor(total / SEMANA.tarefas)
	s.xpEntrega = math.floor(total / SEMANA.tarefas)
	gravarSemana(player, s)
	return true
end

local concluidas

-- multiplicador da barra "Weekly Progress": pelas tarefas feitas antes desta (0-3 x1, 4-7 x2, 8-11 x3, 12-15 x5, 16+ x8)
local function multiplicador(feitas)
	if feitas >= 16 then return 8 elseif feitas >= 12 then return 5 elseif feitas >= 8 then return 3 elseif feitas >= 4 then return 2 end
	return 1
end

local function premiarSemana(player, s, abate)
	local a, e = concluidas(s)
	local mult = multiplicador(math.max(0, a + e - 1)) -- a tarefa que acabou de ser feita ja esta na conta
	local xp = abate and s.xpAbate or s.xpEntrega
	local pts = (abate and SEMANA.pontosAbate[s.dif] or SEMANA.pontosEntrega) * mult
	player:addExperience(xp, true)
	darPontosTarefa(player, pts)
	s.pontos = s.pontos + pts
	s.selos = s.selos + mult
	kv(player, "quadro"):set("selos", (tonumber(kv(player, "quadro"):get("selos")) or 0) + mult)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Task Board] Tarefa da semana feita (x%d): +%d de experiencia, +%d pontos de tarefa e %d soulseal%s.",
		mult, xp, pts, mult, mult > 1 and "s" or ""))
end

function concluidas(s)
	local a, e = 0, 0
	if s.qualquer.total > 0 and s.qualquer.cur >= s.qualquer.total then a = a + 1 end
	for _, t in ipairs(s.abates) do if t.cur >= t.total then a = a + 1 end end
	for _, t in ipairs(s.entregas) do if t.entregue then e = e + 1 end end
	return a, e
end

local function estadoSemana(player)
	local s = semana(player)
	gravarSemana(player, s)
	local monstros = {}
	if s.dif > 0 then
		monstros[#monstros + 1] = {raceId = 0, current = s.qualquer.cur, total = s.qualquer.total, state = s.qualquer.cur >= s.qualquer.total and 1 or 0}
	end
	for _, t in ipairs(s.abates) do
		monstros[#monstros + 1] = {raceId = raca(t.nome), current = t.cur, total = t.total, state = t.cur >= t.total and 1 or 0}
	end
	local itens = {}
	for i, t in ipairs(s.entregas) do
		local tem = math.min(t.total, player:getItemCount(t.item))
		itens[#itens + 1] = {slotIndex = i - 1, itemId = ItemType(t.item):getClientId(), current = t.entregue and t.total or tem, total = t.total,
			claimed = t.entregue and 1 or 0, state = (t.entregue or tem >= t.total) and 1 or 0}
	end
	local a, e = concluidas(s)
	return {cab = {difficulty = s.dif, currentPlayerLevel = player:getLevel(), remainingDays = diasRestantes(),
		totalTaskSlots = SEMANA.tarefas, maxExperience = s.xpAbate * SEMANA.tarefas, maxDeliveryExperience = s.xpEntrega * SEMANA.tarefas,
		completedKillTasks = a, completedDeliveryTasks = e, pointsEarned = s.pontos, soulsealsEarned = s.selos, extraSlot = 0,
		unlockedDifficulty = 4, weeklyProgressFinished = 0}, monstros = monstros, itens = itens}
end

-- ------------------------------------------------------------------ loja (a das tarefas de caca)
local function estadoLoja()
	local r = {}
	for i, o in ipairs(TAREFAS and TAREFAS.loja or {}) do
		local desc = o.item and "Vai direto para a sua mochila." or "Coringa do prey: troca a lista de monstros do prey de graca."
		r[#r + 1] = {id = i - 1, offerType = 0, title = o.nome, description = desc,
			price = o.preco, bought = 0, itemId = o.item and ItemType(o.item):getClientId() or 0}
	end
	return r
end

-- ------------------------------------------------------------------ envio
local function enviarSaldos(player)
	enviarJanela(player, OPCODE, "saldos", {tarefa = pontosTarefa(player), bounty = pontosBounty(player),
		selos = tonumber(kv(player, "quadro"):get("selos")) or 0})
end

local function enviarBounty(player)
	local e = estadoBounty(player)
	enviarJanela(player, OPCODE, "bounty", e)
	enviarSaldos(player)
end

local function enviarSemana(player)
	enviarJanela(player, OPCODE, "semana", estadoSemana(player))
	enviarSaldos(player)
end

local function aviso(player, texto)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Task Board] " .. texto)
end

-- ------------------------------------------------------------------ abates
folgaotAoAbater(function(player, nome)
	local b = player:kv():scoped("quadro"):get("bounty")
	if type(b) == "table" and (b.ativa or 0) > 0 then
		local o = b.ofertas[b.ativa]
		if o and o.nome:lower() == nome and b.abates < o.total then
			b.abates = b.abates + 1
			gravarBounty(player, b)
			enviarJanela(player, OPCODE, "abate", {tipo = "bounty", raceId = raca(o.nome), cur = b.abates, total = o.total, feito = b.abates >= o.total and 1 or 0})
			if b.abates >= o.total then
				aviso(player, string.format("Tarefa do dia terminada: %d %s. Colete o premio no Task Board.", o.total, o.nome))
			end
		end
	end
	local s = player:kv():scoped("semana"):get("dados")
	if type(s) == "table" and s.semana == semanaAtual() and (s.dif or 0) > 0 then
		local mudou = false
		if s.qualquer.cur < s.qualquer.total then
			s.qualquer.cur = s.qualquer.cur + 1
			mudou = true
			enviarJanela(player, OPCODE, "abate", {tipo = "semana", raceId = 0, cur = s.qualquer.cur, total = s.qualquer.total, feito = s.qualquer.cur >= s.qualquer.total and 1 or 0})
			if s.qualquer.cur >= s.qualquer.total then premiarSemana(player, s, true) end
		end
		for _, t in ipairs(s.abates) do
			if t.nome:lower() == nome and t.cur < t.total then
				t.cur = t.cur + 1
				mudou = true
				enviarJanela(player, OPCODE, "abate", {tipo = "semana", raceId = raca(t.nome), cur = t.cur, total = t.total, feito = t.cur >= t.total and 1 or 0})
				if t.cur >= t.total then premiarSemana(player, s, true) end
			end
		end
		if mudou then gravarSemana(player, s) end
	end
end)

-- ------------------------------------------------------------------ talisma (vale contra o monstro da tarefa ativa)
SISTEMA_DANO.ataque[#SISTEMA_DANO.ataque + 1] = function(player, monstro, d)
	local dano = Q.talisma(player, monstro:getName(), 1)
	if dano then
		d.p = d.p * (1 + dano / 100)
		d.s = d.s * (1 + dano / 100)
	end
	local roubo = Q.talisma(player, monstro:getName(), 2)
	if roubo and d.p > 0 then
		local cura = math.floor((d.p + d.s) * roubo / 100)
		if cura > 0 then player:addHealth(cura) end
	end
end

local lootExtra = EventCallback
lootExtra.onDropLoot = function(monster, corpse)
	if monster:getMaster() or not corpse or not corpse:isContainer() then return end
	local player = Player(corpse:getCorpseOwner())
	local chance = player and Q.talisma(player, monster:getName(), 3)
	if chance and math.random(10000) <= chance * 100 then
		for _, item in ipairs(monster:getType():getLoot()) do
			corpse:createLootItem(item)
		end
	end
end
lootExtra:register(-1)

function BESTIARIO_DOBRO(player, monstro)
	local chance = Q.talisma(player, monstro:getName(), 4)
	return chance ~= nil and math.random(10000) <= chance * 100
end

-- ------------------------------------------------------------------ preferidos (janela "Preferred List")
local todasRacas
local function racasDisponiveis()
	if not todasRacas then
		todasRacas = {}
		local vistas = {}
		for _, c in ipairs(folgaotMonstrosDoMapa(3)) do
			local r = raca(c.nome)
			if r > 0 and not vistas[r] then
				vistas[r] = true
				todasRacas[#todasRacas + 1] = r
			end
		end
	end
	return todasRacas
end

local function enviarPreferidos(player)
	local b = bounty(player)
	local slots = {}
	for i = 1, PREF_ESPACOS do
		local e = b.pref[i]
		slots[i] = {slot = i, locked = e.aberto and 0 or 1, preferred = e.p or 0, unwanted = e.u or 0, price = PREF_PRECO[i] or 0}
	end
	enviarJanela(player, OPCODE, "preferidos", {slots = slots, custo = PREF_CUSTO, racas = racasDisponiveis()})
end

-- acoes: 0 pedir, 1 comprar espaco, 2 por preferido, 3 por indesejado, 4 tirar preferido, 5 tirar indesejado
local function acaoPreferido(player, acao, n, r)
	if acao == 0 then return end
	local b = bounty(player)
	local e = b.pref[n]
	if not e then return end
	if acao == 1 then
		if e.aberto then return end
		local preco = PREF_PRECO[n] or 0
		if pontosBounty(player) < preco then return aviso(player, string.format("Faltam pontos de bounty: custa %d.", preco)) end
		darPontosBounty(player, -preco)
		e.aberto = true
	else
		if not e.aberto then return aviso(player, "Compre esse espaco antes.") end
		if pontosBounty(player) < PREF_CUSTO then return aviso(player, string.format("Faltam pontos de bounty: custa %d.", PREF_CUSTO)) end
		if acao == 2 or acao == 3 then
			local valida = false
			for _, x in ipairs(racasDisponiveis()) do if x == r then valida = true break end end
			if not valida then return end
			for _, outro in ipairs(b.pref) do
				if outro.p == r or outro.u == r then return aviso(player, "Esse monstro ja esta na lista.") end
			end
			if acao == 2 then e.p = r else e.u = r end
		elseif acao == 4 then
			if (e.p or 0) == 0 then return end
			e.p = 0
		elseif acao == 5 then
			if (e.u or 0) == 0 then return end
			e.u = 0
		else
			return
		end
		darPontosBounty(player, -PREF_CUSTO)
	end
	gravarBounty(player, b)
end

-- ------------------------------------------------------------------ soulseals (!soulseal / janela oficial)
-- Lutar contra a alma de uma criatura: custa soulseals (10 por estrela de dificuldade) e da a soul core dela,
-- que comeca a luta no obelisco do Soul Pit (scripts do Canary). Criatura ja dominada (animus.lua) fica marcada.
local soulCores
local function listaSoulCores()
	if not soulCores then
		soulCores = {}
		for _, it in ipairs(Game.getSoulCoreItems and Game.getSoulCoreItems() or {}) do
			local nome = it:getName():sub(1, -11)
			local info = BESTIARIO_OT and BESTIARIO_OT.porNome and BESTIARIO_OT.porNome[nome:lower()]
			if info and info.raceId and info.raceId > 0 then
				soulCores[#soulCores + 1] = {raca = info.raceId, nome = nome, item = it:getId(), custo = math.max(1, tonumber(info.estrelas) or 1) * 10}
			end
		end
	end
	return soulCores
end

local function selos(player) return tonumber(kv(player, "quadro"):get("selos")) or 0 end

function Q.enviarSoulseals(player)
	local itens = {}
	for _, c in ipairs(listaSoulCores()) do
		local feito = ANIMUS_OT and ANIMUS_OT.tem and ANIMUS_OT.tem(player, c.nome)
		itens[#itens + 1] = {raceId = c.raca, soulsealPoints = c.custo, done = feito and 1 or 0}
	end
	enviarSaldos(player)
	enviarJanela(player, OPCODE, "soulseals", {itens = itens})
end

local function lutarSoulseal(player, r)
	for _, c in ipairs(listaSoulCores()) do
		if c.raca == r then
			if ANIMUS_OT and ANIMUS_OT.tem and ANIMUS_OT.tem(player, c.nome) then
				return aviso(player, "Voce ja dominou a alma de " .. c.nome .. ".")
			end
			if selos(player) < c.custo then
				return aviso(player, string.format("Faltam soulseals: custa %d e voce tem %d.", c.custo, selos(player)))
			end
			local item = Game.createItem(c.item, 1)
			if not item or player:addItemEx(item) ~= RETURNVALUE_NOERROR then
				if item then item:remove() end
				return aviso(player, "Sem espaco ou capacidade na mochila para a soul core.")
			end
			kv(player, "quadro"):set("selos", selos(player) - c.custo)
			aviso(player, string.format("Voce recebeu a %s (%d soulseals). Use no obelisco do Soul Pit para lutar.", ItemType(c.item):getName(), c.custo))
			return
		end
	end
end

local soulsealCmd = TalkAction("!soulseal")
function soulsealCmd.onSay(player, words, param)
	Q.enviarSoulseals(player)
	return false
end
soulsealCmd:register()

-- ------------------------------------------------------------------ acoes da janela
local acoesBounty = {
	[4] = function(player) end, -- pedir dados
	[0] = function(player, b) -- trocar as ofertas
		if b.ativa > 0 then return aviso(player, "Termine ou colete a tarefa ativa antes de trocar.") end
		if b.fichas <= 0 then return aviso(player, "Voce nao tem fichas de troca. Pegue as do dia em Claim Daily.") end
		b.fichas = b.fichas - 1
		novasOfertas(player, b)
	end,
	[1] = function(player, b, n) -- escolher
		if b.ativa > 0 then return aviso(player, "Voce ja tem uma tarefa ativa.") end
		if not b.ofertas[n] then return end
		b.ativa, b.abates = n, 0
		aviso(player, string.format("Tarefa do dia: mate %d %s.", b.ofertas[n].total, b.ofertas[n].nome))
	end,
	[2] = function(player, b) -- coletar
		local o = b.ofertas[b.ativa]
		if not o or b.abates < o.total then return aviso(player, "A tarefa ainda nao terminou.") end
		player:addExperience(o.xp, true)
		darPontosBounty(player, o.pontos)
		b.fichas = math.min(FICHAS_MAX, b.fichas + 1)
		aviso(player, string.format("Premio da tarefa do dia: +%d de experiencia, +%d pontos de bounty e 1 ficha de troca.", o.xp, o.pontos))
		player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
		novasOfertas(player, b)
	end,
	[3] = function(player, b, n) -- dificuldade
		if b.ativa > 0 then return aviso(player, "Termine ou colete a tarefa ativa antes de mudar a dificuldade.") end
		if not NOMES_DIF[n] then return end
		if player:getLevel() < NIVEL_MIN[n] then return aviso(player, string.format("%s pede level %d.", NOMES_DIF[n], NIVEL_MIN[n])) end
		b.dif = n
		novasOfertas(player, b)
	end,
	[5] = function(player, b) -- fichas do dia
		if b.diaFicha == hoje() then return aviso(player, "Voce ja pegou as fichas de hoje.") end
		b.diaFicha = hoje()
		b.fichas = math.min(FICHAS_MAX, b.fichas + FICHAS_DIA)
		aviso(player, string.format("+%d fichas de troca (voce tem %d).", FICHAS_DIA, b.fichas))
	end,
}

local ultimo = {}

JANELAS_OT[OPCODE] = function(player, acao, d)
	d = d or {}
	local agora = os.mtime()
	if acao ~= "saldos" and agora - (ultimo[player:getId()] or 0) < 250 then return end
	ultimo[player:getId()] = agora
	if acao == "bounty" then
		local f = acoesBounty[tonumber(d.acao) or 4]
		if f then
			local b = bounty(player)
			if #b.ofertas == 0 then novasOfertas(player, b) end
			f(player, b, tonumber(d.n) or 0)
			gravarBounty(player, b)
		end
		enviarBounty(player)
	elseif acao == "soulseal" then
		lutarSoulseal(player, tonumber(d.raca) or 0)
		enviarSaldos(player)
	elseif acao == "soulseals" then
		Q.enviarSoulseals(player)
	elseif acao == "preferido" then
		acaoPreferido(player, tonumber(d.acao) or 0, tonumber(d.slot) or 0, tonumber(d.raca) or 0)
		enviarPreferidos(player)
		enviarSaldos(player)
	elseif acao == "talisma" then
		local i = (tonumber(d.n) or -1) + 1
		local b = bounty(player)
		if TALISMA[i] then
			local nivel = b.talisma[i] or 0
			if nivel >= TALISMA[i].max then
				aviso(player, "Esse talisma ja esta no maximo.")
			elseif pontosBounty(player) < custoTalisma(nivel) then
				aviso(player, string.format("Faltam pontos de bounty: custa %d.", custoTalisma(nivel)))
			else
				darPontosBounty(player, -custoTalisma(nivel))
				b.talisma[i] = nivel + 1
				gravarBounty(player, b)
			end
		end
		enviarBounty(player)
	elseif acao == "semana" then
		local a = tonumber(d.acao) or 2
		if a == 0 then
			if not comecarSemana(player, tonumber(d.n) or 0) then
				aviso(player, "Nao foi possivel escolher essa dificuldade (level minimo ou semana ja comecada).")
			end
		elseif a == 1 then
			local s = semana(player)
			local t = s.entregas[(tonumber(d.n) or -1) + 1]
			if t and not t.entregue then
				if player:getItemCount(t.item) < t.total then
					aviso(player, string.format("Voce precisa de %d %s.", t.total, ItemType(t.item):getPluralName()))
				elseif player:removeItem(t.item, t.total) then
					t.entregue = true
					premiarSemana(player, s, false)
					gravarSemana(player, s)
				end
			end
		end
		enviarSemana(player)
	elseif acao == "loja" then
		enviarJanela(player, OPCODE, "loja", {itens = estadoLoja()})
		enviarSaldos(player)
	elseif acao == "comprar" then
		local ok, msg = false, "Loja indisponivel."
		if TAREFAS and TAREFAS.comprar then
			ok, msg = TAREFAS.comprar(player, (tonumber(d.n) or -1) + 1)
		end
		aviso(player, msg)
		enviarJanela(player, OPCODE, "compra", {id = tonumber(d.n) or 0, resultado = ok and 0 or 3})
		enviarJanela(player, OPCODE, "loja", {itens = estadoLoja()})
		enviarSaldos(player)
	elseif acao == "saldos" then
		enviarSaldos(player)
		-- o rastreador da tarefa (kill tracker) precisa dos dados ao entrar
		enviarJanela(player, OPCODE, "bounty", estadoBounty(player))
		enviarJanela(player, OPCODE, "semana", estadoSemana(player))
	end
end
