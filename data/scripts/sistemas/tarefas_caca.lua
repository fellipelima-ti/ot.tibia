--[[
	FolgaOt - Tarefas de caca (Hunting Tasks do Tibia atual), na janela do Prey (aba "Tarefas") e em !tarefa

	3 espacos (o 3o so com VIP). Cada espaco sorteia 9 monstros do seu level (os mesmos que podem ser prey).
	Escolha um monstro e o tamanho: pequena (N abates) ou grande (2N abates, 2,5x pontos). Todo jogador que causou
	dano no monstro conta o abate. Ao terminar, colete os pontos de tarefa; o espaco ganha uma lista nova.
	Lista nova antes do tempo: gratis a cada 20 horas; antes disso custa gold (level x 100). Cancelar uma tarefa tambem
	troca a lista (sem pontos).
	Loja de tarefas: troque os pontos por coringas de prey, pocoes e crystal coins.
	Comandos: !tarefa, !tarefa escolher <espaco> <numero> [grande], !tarefa coletar <espaco>, !tarefa lista <espaco>,
	!tarefa cancelar <espaco>, !tarefa loja, !tarefa comprar <numero>.
	Dados: tabela folgaot_tarefas (criada ao ligar); pontos no KV do personagem (scoped "tarefas").
	Janela: opcode 211 (cliente: mods/folgaot_prey, abas Tarefas e Loja de tarefas). Abates: sistemas/abates.lua.
]]

TAREFAS = {opcode = 211, listaGratis = 20 * 60 * 60, goldPorLevel = 100}
local T = TAREFAS

-- tamanho da tarefa e pontos pela forca do monstro (experiencia)
local FAIXAS = {
	{exp = 300, abates = 100, pontos = 10},
	{exp = 1500, abates = 150, pontos = 20},
	{exp = 5000, abates = 200, pontos = 35},
	{exp = 15000, abates = 250, pontos = 55},
	{exp = math.huge, abates = 300, pontos = 80},
}

local LOJA = {
	{nome = "1 coringa de prey", preco = 40, dar = function(p) if folgaotDarCoringas then folgaotDarCoringas(p, 1) return true end end},
	{nome = "5 coringas de prey", preco = 180, dar = function(p) if folgaotDarCoringas then folgaotDarCoringas(p, 5) return true end end},
	{nome = "100 great health potions", preco = 50, item = 239, qtd = 100},
	{nome = "100 great mana potions", preco = 50, item = 238, qtd = 100},
	{nome = "100 great spirit potions", preco = 60, item = 7642, qtd = 100},
	{nome = "100 ultimate health potions", preco = 90, item = 7643, qtd = 100},
	{nome = "100 ultimate mana potions", preco = 90, item = 23373, qtd = 100},
	{nome = "10 crystal coins", preco = 100, item = 3043, qtd = 10},
}

local function faixa(nome)
	local mt = MonsterType(nome)
	local exp = mt and mt:experience() or 0
	for _, f in ipairs(FAIXAS) do
		if exp < f.exp then
			return f
		end
	end
	return FAIXAS[#FAIXAS]
end

-- ------------------------------------------------------------------ monstros (os que nascem no mapa, como no prey)
local candidatos = {}

local function sortearLista(level, sem)
	local lo, hi = math.max(5, level / 2), math.max(60, level * 25)
	local faixaLista = {}
	for _, c in ipairs(candidatos) do
		if c.exp >= lo and c.exp <= hi and not sem[c.nome:lower()] then
			faixaLista[#faixaLista + 1] = c.nome
		end
	end
	if #faixaLista < 9 then
		faixaLista = {}
		for _, c in ipairs(candidatos) do
			if not sem[c.nome:lower()] then
				faixaLista[#faixaLista + 1] = c.nome
			end
		end
	end
	local escolhidos, lista = {}, {}
	while #lista < 9 and #lista < #faixaLista do
		local n = faixaLista[math.random(#faixaLista)]
		if not escolhidos[n] then
			escolhidos[n] = true
			lista[#lista + 1] = n
		end
	end
	return lista
end

-- ------------------------------------------------------------------ dados
local dados = {} -- [guid] = {[slot] = {monstro, alvo, feito, pontos, opcoes, gratis}}

local function instalar()
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_tarefas` (
		`player_id` int NOT NULL, `slot` tinyint NOT NULL,
		`monstro` varchar(64) NOT NULL DEFAULT '', `alvo` int NOT NULL DEFAULT 0, `feito` int NOT NULL DEFAULT 0,
		`pontos` int NOT NULL DEFAULT 0, `opcoes` varchar(1024) NOT NULL DEFAULT '', `gratis` bigint NOT NULL DEFAULT 0,
		PRIMARY KEY (`player_id`, `slot`)) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8]])
end

local function gravar(guid, slot)
	local s = dados[guid][slot]
	db.asyncQuery(string.format("INSERT INTO `folgaot_tarefas` (`player_id`, `slot`, `monstro`, `alvo`, `feito`, `pontos`, `opcoes`, `gratis`) VALUES (%d, %d, %s, %d, %d, %d, %s, %d) ON DUPLICATE KEY UPDATE `monstro` = VALUES(`monstro`), `alvo` = VALUES(`alvo`), `feito` = VALUES(`feito`), `pontos` = VALUES(`pontos`), `opcoes` = VALUES(`opcoes`), `gratis` = VALUES(`gratis`)",
		guid, slot, db.escapeString(s.monstro), s.alvo, s.feito, s.pontos, db.escapeString(table.concat(s.opcoes, ";")), s.gratis))
end

local function slotLiberado(player, slot)
	return slot <= 2 or player:getGroup():getAccess() or player:isVip()
end

local function emUso(guid)
	local sem = {}
	for _, s in pairs(dados[guid] or {}) do
		if s.monstro ~= "" then
			sem[s.monstro:lower()] = true
		end
	end
	return sem
end

local function carregar(player)
	local guid = player:getGuid()
	dados[guid] = {}
	for slot = 1, 3 do
		dados[guid][slot] = {monstro = "", alvo = 0, feito = 0, pontos = 0, opcoes = {}, gratis = 0}
	end
	local r = db.storeQuery("SELECT * FROM `folgaot_tarefas` WHERE `player_id` = " .. guid)
	if r then
		repeat
			local s = dados[guid][result.getNumber(r, "slot")]
			if s then
				s.monstro, s.alvo, s.feito = result.getString(r, "monstro"), result.getNumber(r, "alvo"), result.getNumber(r, "feito")
				s.pontos, s.gratis = result.getNumber(r, "pontos"), result.getNumber(r, "gratis")
				s.opcoes = {}
				for n in result.getString(r, "opcoes"):gmatch("[^;]+") do
					s.opcoes[#s.opcoes + 1] = n
				end
			end
		until not result.next(r)
		result.free(r)
	end
	for slot = 1, 3 do
		local s = dados[guid][slot]
		if s.monstro == "" and #s.opcoes == 0 then
			s.opcoes = sortearLista(player:getLevel(), emUso(guid))
			gravar(guid, slot)
		end
	end
end

local function pontos(player)
	return math.max(0, tonumber(player:kv():scoped("tarefas"):get("pontos")) or 0)
end

local function darPontos(player, n)
	player:kv():scoped("tarefas"):set("pontos", pontos(player) + n)
end

local function look(nome)
	local mt = MonsterType(nome)
	local o = mt and mt:outfit() or {}
	return {o.lookType or 0, o.lookHead or 0, o.lookBody or 0, o.lookLegs or 0, o.lookFeet or 0, o.lookAddons or 0}
end

-- ------------------------------------------------------------------ acoes
local function espaco(player, slot)
	local guid = player:getGuid()
	slot = tonumber(slot)
	local s = slot and dados[guid] and dados[guid][slot]
	if not s then
		return nil, "Espaco invalido (1, 2 ou 3)."
	end
	if not slotLiberado(player, slot) then
		return nil, "O 3o espaco de tarefas e so para VIP (!vip)."
	end
	return s, slot
end

local function escolher(player, slot, n, grande)
	local s, msg = espaco(player, slot)
	if not s then
		return false, msg
	end
	slot = msg
	if s.monstro ~= "" then
		return false, "Esse espaco ja tem uma tarefa (" .. s.monstro .. "). Colete ou cancele antes."
	end
	local nome = s.opcoes[tonumber(n) or 0]
	if not nome then
		return false, "Escolha um numero da lista (1 a " .. #s.opcoes .. ")."
	end
	local f = faixa(nome)
	s.monstro, s.feito, s.opcoes = nome, 0, {}
	s.alvo = grande and f.abates * 2 or f.abates
	s.pontos = grande and math.floor(f.pontos * 2.5) or f.pontos
	gravar(player:getGuid(), slot)
	return true, string.format("Tarefa %d: mate %d %s para ganhar %d pontos de tarefa.", slot, s.alvo, nome, s.pontos)
end

local function novaLista(player, slot, cancelar)
	local s, msg = espaco(player, slot)
	if not s then
		return false, msg
	end
	slot = msg
	if s.monstro ~= "" and s.feito >= s.alvo then
		return false, "Essa tarefa ja terminou: colete os pontos primeiro."
	end
	local custo = 0
	if s.gratis > os.time() then
		custo = player:getLevel() * T.goldPorLevel
		if not player:removeTotalMoney(custo) then
			return false, string.format("Lista nova custa %d gold agora (gratis em %d min).", custo, math.ceil((s.gratis - os.time()) / 60))
		end
	else
		s.gratis = os.time() + T.listaGratis
	end
	local tinha = s.monstro
	s.monstro, s.alvo, s.feito, s.pontos = "", 0, 0, 0
	s.opcoes = sortearLista(player:getLevel(), emUso(player:getGuid()))
	gravar(player:getGuid(), slot)
	return true, (tinha ~= "" and ("Tarefa de " .. tinha .. " cancelada. ") or "") .. "Lista nova no espaco " .. slot ..
		(custo > 0 and (" (" .. custo .. " gold).") or " (gratis).")
end

local function coletar(player, slot)
	local s, msg = espaco(player, slot)
	if not s then
		return false, msg
	end
	slot = msg
	if s.monstro == "" or s.feito < s.alvo then
		return false, "Essa tarefa ainda nao terminou."
	end
	local ganho, nome = s.pontos, s.monstro
	darPontos(player, ganho)
	s.monstro, s.alvo, s.feito, s.pontos = "", 0, 0, 0
	s.opcoes = sortearLista(player:getLevel(), emUso(player:getGuid()))
	gravar(player:getGuid(), slot)
	player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
	return true, string.format("Tarefa de %s completa: +%d pontos (agora %d). Gaste na loja de tarefas.", nome, ganho, pontos(player))
end

local function comprar(player, n)
	local o = LOJA[tonumber(n) or 0]
	if not o then
		return false, "Escolha um numero da loja."
	end
	if pontos(player) < o.preco then
		return false, string.format("%s custa %d pontos e voce tem %d.", o.nome, o.preco, pontos(player))
	end
	if o.item then
		local item = Game.createItem(o.item, o.qtd)
		if not item or player:addItemEx(item) ~= RETURNVALUE_NOERROR then
			if item then item:remove() end
			return false, "Voce nao tem espaco (ou capacidade) na mochila."
		end
	elseif not o.dar(player) then
		return false, "Indisponivel agora. Avise um GM."
	end
	darPontos(player, -o.preco)
	return true, string.format("Voce comprou %s por %d pontos (restam %d).", o.nome, o.preco, pontos(player))
end

-- usados pelo Task Board oficial (quadro_tarefas.lua): os mesmos pontos de tarefa e a mesma loja
T.pontos, T.darPontos, T.loja, T.comprar = pontos, darPontos, LOJA, comprar

-- ------------------------------------------------------------------ abates (todo jogador que causou dano conta)
folgaotAoAbater(function(player, nome)
	local d = dados[player:getGuid()]
	if not d then
		return
	end
	for slot = 1, 3 do
		local s = d[slot]
		if s.monstro ~= "" and s.monstro:lower() == nome and s.feito < s.alvo then
			s.feito = s.feito + 1
			if s.feito >= s.alvo then
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Tarefa] Voce terminou a tarefa de %s! Colete %d pontos: !tarefa coletar %d (ou na janela do Prey).", s.monstro, s.pontos, slot))
			elseif s.feito % 25 == 0 then
				player:sendTextMessage(MESSAGE_STATUS_SMALL, string.format("Tarefa de %s: %d/%d", s.monstro, s.feito, s.alvo))
			end
			gravar(player:getGuid(), slot)
		end
	end
end)

-- ------------------------------------------------------------------ janela e comandos
local function estado(player)
	local guid = player:getGuid()
	local slots = {}
	for slot = 1, 3 do
		local s = dados[guid][slot]
		local e = {liberado = slotLiberado(player, slot), monstro = s.monstro, alvo = s.alvo, feito = s.feito, pontos = s.pontos,
			gratisEm = math.max(0, s.gratis - os.time()), custoLista = player:getLevel() * T.goldPorLevel, opcoes = {}, looks = {}}
		if s.monstro ~= "" then
			e.look = look(s.monstro)
		else
			for i, nome in ipairs(s.opcoes) do
				local f = faixa(nome)
				e.opcoes[i] = {nome = nome, abates = f.abates, pontos = f.pontos}
				e.looks[i] = look(nome)
			end
		end
		slots[slot] = e
	end
	local loja = {}
	for i, o in ipairs(LOJA) do
		loja[i] = {nome = o.nome, preco = o.preco, item = o.item and ItemType(o.item):getClientId() or 0}
	end
	return {slots = slots, pontos = pontos(player), loja = loja}
end

local comJanela = {}
local function enviar(player, acao, d)
	enviarJanela(player, T.opcode, acao, d)
end

local function responder(player, ok, msg)
	if comJanela[player:getId()] then
		enviar(player, "msg", {texto = msg, erro = not ok})
		enviar(player, "estado", estado(player))
	end
	if ok then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "[Tarefa] " .. msg)
	else
		player:sendCancelMessage(msg)
	end
end

JANELAS_OT[T.opcode] = function(player, acao, d)
	if not dados[player:getGuid()] then
		return
	end
	if acao == "ola" or acao == "estado" then
		comJanela[player:getId()] = true
		enviar(player, "estado", estado(player))
	elseif acao == "escolher" then
		responder(player, escolher(player, d.slot, d.n, d.grande))
	elseif acao == "lista" then
		responder(player, novaLista(player, d.slot))
	elseif acao == "coletar" then
		responder(player, coletar(player, d.slot))
	elseif acao == "comprar" then
		responder(player, comprar(player, d.n))
	end
end

local login = CreatureEvent("FolgaOtTarefaLogin")
function login.onLogin(player)
	carregar(player)
	player:registerEvent("FolgaOtTarefaLogout")
	return true
end
login:register()

local logout = CreatureEvent("FolgaOtTarefaLogout")
function logout.onLogout(player)
	dados[player:getGuid()] = nil
	comJanela[player:getId()] = nil
	return true
end
logout:register()

local iniciar = GlobalEvent("FolgaOtTarefasIniciar")
function iniciar.onStartup()
	instalar()
	candidatos = folgaotMonstrosDoMapa(1)
	return true
end
iniciar:register()

local cmd = TalkAction("!tarefa")
function cmd.onSay(player, words, param)
	local a, b, c = param:match("^%s*(%S*)%s*(%S*)%s*(.-)%s*$")
	a = (a or ""):lower()
	if a == "escolher" then
		local n, tam = c:match("^(%d+)%s*(%a*)")
		responder(player, escolher(player, b, n, (tam or ""):lower() == "grande"))
	elseif a == "lista" then
		responder(player, novaLista(player, b))
	elseif a == "cancelar" then
		responder(player, novaLista(player, b))
	elseif a == "coletar" then
		responder(player, coletar(player, b))
	elseif a == "comprar" then
		responder(player, comprar(player, b))
	elseif a == "loja" then
		local l = {}
		for i, o in ipairs(LOJA) do
			l[#l + 1] = string.format("%d) %s - %d pontos", i, o.nome, o.preco)
		end
		player:showTextDialog(2821, string.format("Loja de tarefas (voce tem %d pontos)\n\n%s\n\nComprar: !tarefa comprar <numero>", pontos(player), table.concat(l, "\n")))
	else
		local e = estado(player)
		local linhas = {}
		for slot, s in ipairs(e.slots) do
			if not s.liberado then
				linhas[#linhas + 1] = slot .. ") so para VIP"
			elseif s.monstro ~= "" then
				linhas[#linhas + 1] = string.format("%d) %s: %d/%d (%d pontos)%s", slot, s.monstro, s.feito, s.alvo, s.pontos, s.feito >= s.alvo and " - PRONTA: !tarefa coletar " .. slot or "")
			else
				local o = {}
				for i, op in ipairs(s.opcoes) do
					o[#o + 1] = string.format("%d.%s (%d)", i, op.nome, op.abates)
				end
				linhas[#linhas + 1] = string.format("%d) escolha: %s", slot, table.concat(o, ", "))
			end
		end
		player:showTextDialog(2821, string.format("Tarefas de caca (%d pontos)\n\n%s\n\n!tarefa escolher <espaco> <numero> [grande]\n!tarefa coletar <espaco>\n!tarefa lista <espaco> / !tarefa cancelar <espaco>\n!tarefa loja / !tarefa comprar <numero>",
			e.pontos, table.concat(linhas, "\n\n")))
	end
	return false
end
cmd:separator(" ")
cmd:register()
