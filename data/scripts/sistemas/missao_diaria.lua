--[[
	FolgaOt - missao do dia
	Todo dia cada personagem recebe uma missao: matar uma quantidade de um monstro do seu level (quem ajudar a matar
	tambem conta). Ao terminar: !missao coletar -> experiencia, gold no banco e 1 coringa de prey.
	7 dias seguidos coletando: +5 FolgaCoins. Uma troca gratis por dia (!missao trocar); as outras custam gold.
	!missao mostra a missao do dia. Dados no KV do personagem (scoped "missao").
]]

local MISSAO = {
	expPorMonstro = 20,   -- experiencia da recompensa = abates x experiencia do monstro x este numero
	goldPorLevel = 150,   -- gold da recompensa = level x este numero (vai para o banco)
	coringas = 1,
	sequencia = 7,        -- dias seguidos para ganhar FOC
	focSequencia = 5,
	trocaGoldPorLevel = 50,
}

local candidatos = {}

local function kv(player)
	return player:kv():scoped("missao")
end

local function num(player, chave)
	return tonumber(kv(player):get(chave)) or 0
end

local function alvoDe(exp)
	if exp < 300 then return 150 elseif exp < 1500 then return 120 elseif exp < 5000 then return 100 end
	return 80
end

-- sorteia o monstro pelo level (sempre o mesmo para o mesmo dia, personagem e trocas)
local function sortear(player, dia, trocas)
	local level = player:getLevel()
	local lo, hi = math.max(5, level / 2), math.max(60, level * 25)
	local faixa = {}
	for _, c in ipairs(candidatos) do
		if c.exp >= lo and c.exp <= hi then
			faixa[#faixa + 1] = c
		end
	end
	if #faixa == 0 then
		faixa = candidatos
	end
	if #faixa == 0 then
		return nil
	end
	return faixa[(dia * 7919 + player:getGuid() * 104729 + trocas * 31337) % #faixa + 1].nome
end

-- missao do dia: o monstro fica guardado ate o dia virar ou o jogador trocar (subir de level nao muda)
local function missaoDe(player)
	local dia = folgaotDia()
	if num(player, "dia") ~= dia then
		kv(player):set("dia", dia)
		kv(player):set("feito", 0)
		kv(player):set("coletou", 0)
		kv(player):set("trocas", 0)
		kv(player):set("nome", "")
	end
	local trocas = num(player, "trocas")
	local nome = kv(player):get("nome")
	local mt = nome and nome ~= "" and MonsterType(nome)
	if not mt then
		nome = sortear(player, dia, trocas)
		mt = nome and MonsterType(nome)
		if not mt then
			return nil
		end
		kv(player):set("nome", nome)
	end
	local exp = mt:experience()
	return {nome = mt:name(), exp = exp, alvo = alvoDe(exp), feito = num(player, "feito"), coletou = num(player, "coletou") == 1, trocas = trocas}
end

local function recompensa(player, m)
	return m.alvo * m.exp * MISSAO.expPorMonstro, player:getLevel() * MISSAO.goldPorLevel
end

local function texto(player)
	local m = missaoDe(player)
	if not m then
		return "Nenhuma missao disponivel agora."
	end
	local exp, gold = recompensa(player, m)
	if m.coletou then
		return string.format("[Missao] Voce ja fez a missao de hoje (%s). Volte amanha! Dias seguidos: %d.", m.nome, num(player, "seguidos"))
	end
	return string.format("[Missao do dia] Mate %d %s: %d/%d. Recompensa: %d de experiencia, %d gold e %d coringa de prey.%s",
		m.alvo, m.nome, math.min(m.feito, m.alvo), m.alvo, exp, gold, MISSAO.coringas,
		m.feito >= m.alvo and " Pronta: !missao coletar" or " Trocar: !missao trocar")
end

local function coletar(player)
	local m = missaoDe(player)
	if not m then
		return
	end
	if m.coletou then
		player:sendCancelMessage("Voce ja coletou a missao de hoje. Volte amanha!")
		return
	end
	if m.feito < m.alvo then
		player:sendCancelMessage(string.format("A missao ainda nao acabou: %d/%d %s.", m.feito, m.alvo, m.nome))
		return
	end
	kv(player):set("coletou", 1)
	local exp, gold = recompensa(player, m)
	player:addExperience(exp, true)
	player:setBankBalance(player:getBankBalance() + gold)
	if folgaotDarCoringas then
		folgaotDarCoringas(player, MISSAO.coringas)
	end
	local dia = folgaotDia()
	local seguidos = num(player, "ultimaColeta") == dia - 1 and num(player, "seguidos") + 1 or 1
	kv(player):set("ultimaColeta", dia)
	kv(player):set("seguidos", seguidos)
	local extra
	if seguidos % MISSAO.sequencia == 0 then
		player:addFolgaCoins(MISSAO.focSequencia)
		extra = string.format(" %d dias seguidos: +%d FolgaCoins!", seguidos, MISSAO.focSequencia)
	else
		extra = string.format(" Dias seguidos: %d (a cada %d, +%d FolgaCoins).", seguidos, MISSAO.sequencia, MISSAO.focSequencia)
	end
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Missao] Missao do dia completa! +%d de experiencia, %d gold no banco e %d coringa de prey.%s",
		exp, gold, MISSAO.coringas, extra))
end

local function trocar(player)
	local m = missaoDe(player)
	if not m or m.coletou then
		player:sendCancelMessage("Voce ja fez a missao de hoje.")
		return
	end
	if m.trocas >= 1 then
		local preco = player:getLevel() * MISSAO.trocaGoldPorLevel
		if not player:removeTotalMoney(preco) then
			player:sendCancelMessage(string.format("A troca gratis de hoje ja foi usada. Outra troca custa %d gold.", preco))
			return
		end
	end
	kv(player):set("trocas", m.trocas + 1)
	kv(player):set("feito", 0)
	kv(player):set("nome", "")
	player:sendTextMessage(MESSAGE_INFO_DESCR, texto(player))
end

folgaotAoAbater(function(player, nome)
	local m = missaoDe(player)
	if m and not m.coletou and m.nome:lower() == nome and m.feito < m.alvo then
		local feito = m.feito + 1
		kv(player):set("feito", feito)
		if feito >= m.alvo then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[Missao] Missao do dia terminada! Pegue a recompensa: !missao coletar")
		elseif feito % 20 == 0 then
			player:sendTextMessage(MESSAGE_STATUS_SMALL, string.format("Missao do dia: %d/%d %s", feito, m.alvo, m.nome))
		end
	end
end)

local login = CreatureEvent("FolgaOtMissaoLogin")
function login.onLogin(player)
	addEvent(function(cid)
		local p = Player(cid)
		if p then
			p:sendTextMessage(MESSAGE_INFO_DESCR, texto(p))
		end
	end, 5000, player:getId())
	return true
end
login:register()

local iniciar = GlobalEvent("FolgaOtMissaoIniciar")
function iniciar.onStartup()
	candidatos = folgaotMonstrosDoMapa(15)
	return true
end
iniciar:register()

local cmd = TalkAction("!missao")
function cmd.onSay(player, words, param)
	local acao = param:lower():gsub("^%s+", ""):gsub("%s+$", "")
	if acao == "coletar" then
		coletar(player)
	elseif acao == "trocar" then
		trocar(player)
	else
		player:sendTextMessage(MESSAGE_INFO_DESCR, texto(player))
	end
	return false
end
cmd:separator(" ")
cmd:register()
