--[[
	FolgaOt - lancamento: corrida ao level e indicacao de amigo

	Corrida ao level (a equipe liga):
	  /corrida iniciar 100     (God) comeca a corrida ate o level 100 (ou outro)
	  /corrida parar           (God) encerra
	  !corrida                 mostra o objetivo e quem ja chegou
	  Premios em FolgaCoins: 1o lugar 500, 2o 300, 3o 150; e o primeiro de cada vocacao (fora o top 3) ganha 100.
	  Avisa no jogo e no Discord a cada vencedor.

	Indicacao de amigo:
	  !indicar Nome            o personagem novo (ate level 30) diz quem o convidou (outra conta, outro IP)
	  !indicar                 mostra quem te indicou e quantos amigos voce trouxe
	  Quando o indicado chega ao level 100: quem indicou ganha 100 FOC e o indicado ganha 50 FOC.
]]

local PREMIOS = {500, 300, 150}
local PREMIO_VOCACAO = 100
local NIVEL_INDICADO = 100
local PREMIO_INDICADOR, PREMIO_INDICADO = 100, 50
local MAX_LEVEL_PARA_INDICAR = 30
local VOCS = {[1] = "Sorcerer", [2] = "Druid", [3] = "Paladin", [4] = "Knight", [9] = "Monk"}

local function vocBase(id)
	if id >= 9 then return 9 end
	if id > 4 then return id - 4 end
	return id
end

local function criarTabelas()
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_config` (
		`chave` varchar(64) NOT NULL, `valor` varchar(255) NOT NULL, PRIMARY KEY (`chave`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_corrida` (
		`id` int unsigned NOT NULL AUTO_INCREMENT,
		`rodada` int unsigned NOT NULL,
		`posicao` smallint unsigned NOT NULL,
		`player_id` int NOT NULL,
		`nome` varchar(64) NOT NULL,
		`vocacao` tinyint unsigned NOT NULL,
		`premio` int unsigned NOT NULL DEFAULT 0,
		`quando` int unsigned NOT NULL,
		PRIMARY KEY (`id`), KEY `rodada` (`rodada`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_indicacoes` (
		`indicado_id` int NOT NULL,
		`indicador_id` int NOT NULL,
		`criado` int unsigned NOT NULL,
		`pago` tinyint(1) NOT NULL DEFAULT 0,
		PRIMARY KEY (`indicado_id`), KEY `indicador` (`indicador_id`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
end

local function cfg(chave)
	local r = db.storeQuery("SELECT `valor` FROM `folgaot_config` WHERE `chave` = " .. db.escapeString(chave))
	if not r then return nil end
	local v = result.getString(r, "valor")
	result.free(r)
	return v
end

local function setCfg(chave, valor)
	if valor == nil then
		db.query("DELETE FROM `folgaot_config` WHERE `chave` = " .. db.escapeString(chave))
	else
		db.query("REPLACE INTO `folgaot_config` (`chave`, `valor`) VALUES (" .. db.escapeString(chave) .. ", " ..
			db.escapeString(tostring(valor)) .. ")")
	end
end

local function avisarTodos(texto, discord)
	Game.broadcastMessage(texto, MESSAGE_EVENT_ADVANCE)
	if FOLGAOT_DISCORD and discord then
		FOLGAOT_DISCORD.enviar(discord)
	end
end

-- ----------------------------------------------------------------------------------------------- corrida

local corrida = nil -- {rodada, nivel} quando ativa

local function carregarCorrida()
	local nivel = tonumber(cfg("corrida_nivel") or "")
	local rodada = tonumber(cfg("corrida_rodada") or "")
	corrida = (nivel and rodada) and {nivel = nivel, rodada = rodada} or nil
end

local function vencedores(rodada)
	local lista = {}
	local r = db.storeQuery("SELECT `posicao`, `player_id`, `nome`, `vocacao`, `premio` FROM `folgaot_corrida` WHERE `rodada` = " ..
		rodada .. " ORDER BY `posicao`")
	if r then
		repeat
			lista[#lista + 1] = {pos = result.getNumber(r, "posicao"), id = result.getNumber(r, "player_id"),
				nome = result.getString(r, "nome"), voc = result.getNumber(r, "vocacao"), premio = result.getNumber(r, "premio")}
		until not result.next(r)
		result.free(r)
	end
	return lista
end

local function chegouNaCorrida(player)
	if not corrida then return end
	local lista = vencedores(corrida.rodada)
	local voc = vocBase(player:getVocation():getId())
	local vocJaGanhou = false
	for _, v in ipairs(lista) do
		if v.id == player:getGuid() then return end
		if v.voc == voc then vocJaGanhou = true end
	end
	local pos = #lista + 1
	local premio = PREMIOS[pos] or ((not vocJaGanhou and VOCS[voc]) and PREMIO_VOCACAO or 0)
	db.query(string.format("INSERT INTO `folgaot_corrida` (`rodada`, `posicao`, `player_id`, `nome`, `vocacao`, `premio`, `quando`) VALUES (%d, %d, %d, %s, %d, %d, %d)",
		corrida.rodada, pos, player:getGuid(), db.escapeString(player:getName()), voc, premio, os.time()))
	if premio > 0 then
		player:addFolgaCoins(premio)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Voce ganhou %d FolgaCoins na corrida ao level %d!", premio, corrida.nivel))
	end
	local motivo = PREMIOS[pos] and (pos .. "o lugar") or ("1o " .. (VOCS[voc] or "da vocacao"))
	if premio > 0 then
		avisarTodos(string.format("[Corrida] %s chegou ao level %d: %s! (+%d FOC)", player:getName(), corrida.nivel, motivo, premio),
			string.format(":checkered_flag: **Corrida ao level %d:** **%s** chegou em %s e ganhou **%d FOC**!", corrida.nivel,
				player:getName(), motivo, premio))
	end
end

local cmdCorrida = TalkAction("!corrida")
function cmdCorrida.onSay(player, words, param)
	if not corrida then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Nenhuma corrida ao level acontecendo agora.")
		return false
	end
	local linhas = {string.format("Corrida ao level %d! Premios: 1o %d FOC, 2o %d, 3o %d; o 1o de cada vocacao ganha %d.",
		corrida.nivel, PREMIOS[1], PREMIOS[2], PREMIOS[3], PREMIO_VOCACAO)}
	local lista = vencedores(corrida.rodada)
	if #lista == 0 then
		linhas[#linhas + 1] = "Ninguem chegou ainda. Corra!"
	end
	for i, v in ipairs(lista) do
		if i > 10 then break end
		linhas[#linhas + 1] = string.format("%d. %s (%s)%s", v.pos, v.nome, VOCS[v.voc] or "?", v.premio > 0 and (" +" .. v.premio .. " FOC") or "")
	end
	player:showTextDialog(3043, table.concat(linhas, "\n"))
	return false
end
cmdCorrida:register()

local gmCorrida = TalkAction("/corrida")
function gmCorrida.onSay(player, words, param)
	if player:getGroup():getId() < 6 then return true end
	local acao, nivel = param:match("^%s*(%a+)%s*(%d*)")
	if acao == "iniciar" then
		nivel = tonumber(nivel) or 100
		local rodada = (tonumber(cfg("corrida_rodada") or "0") or 0) + 1
		setCfg("corrida_rodada", rodada)
		setCfg("corrida_nivel", nivel)
		carregarCorrida()
		avisarTodos(string.format("[Corrida] Comecou a corrida ao level %d! Os 3 primeiros ganham %d, %d e %d FOC; o 1o de cada vocacao ganha %d. Veja: !corrida",
			nivel, PREMIOS[1], PREMIOS[2], PREMIOS[3], PREMIO_VOCACAO),
			string.format(":checkered_flag: **Comecou a corrida ao level %d no FolgaOt!** Os 3 primeiros ganham %d, %d e %d FOC, e o primeiro de cada vocacao ganha %d.",
				nivel, PREMIOS[1], PREMIOS[2], PREMIOS[3], PREMIO_VOCACAO))
	elseif acao == "parar" then
		setCfg("corrida_nivel", nil)
		carregarCorrida()
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Corrida encerrada.")
	else
		player:sendCancelMessage("Use: /corrida iniciar 100  ou  /corrida parar")
	end
	return false
end
gmCorrida:register()

-- ----------------------------------------------------------------------------------------------- indicacao

local function indicacaoDe(guid)
	local r = db.storeQuery("SELECT `indicador_id`, `pago` FROM `folgaot_indicacoes` WHERE `indicado_id` = " .. guid)
	if not r then return nil end
	local t = {indicador = result.getNumber(r, "indicador_id"), pago = result.getNumber(r, "pago") == 1}
	result.free(r)
	return t
end

local function dadosJogador(where)
	local r = db.storeQuery("SELECT `id`, `name`, `account_id`, `lastip` FROM `players` WHERE " .. where)
	if not r then return nil end
	local t = {id = result.getNumber(r, "id"), nome = result.getString(r, "name"), conta = result.getNumber(r, "account_id"),
		ip = result.getNumber(r, "lastip")}
	result.free(r)
	return t
end

local cmdIndicar = TalkAction("!indicar")
function cmdIndicar.onSay(player, words, param)
	param = (param or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local minha = indicacaoDe(player:getGuid())
	if param == "" then
		local linhas = {}
		if minha then
			local quem = dadosJogador("`id` = " .. minha.indicador)
			linhas[#linhas + 1] = "Quem te indicou: " .. (quem and quem.nome or "?") ..
				(minha.pago and " (premio ja pago)" or string.format(" (no level %d voces dois ganham FOC)", NIVEL_INDICADO))
		else
			linhas[#linhas + 1] = string.format("Ninguem te indicou. Ate o level %d, use: !indicar Nome do amigo", MAX_LEVEL_PARA_INDICAR)
		end
		local r = db.storeQuery("SELECT COUNT(*) AS n, COALESCE(SUM(`pago`), 0) AS p FROM `folgaot_indicacoes` WHERE `indicador_id` = " .. player:getGuid())
		if r then
			linhas[#linhas + 1] = string.format("Amigos que voce trouxe: %d (%d ja chegaram ao level %d). Cada um que chegar te da %d FOC.",
				result.getNumber(r, "n"), result.getNumber(r, "p"), NIVEL_INDICADO, PREMIO_INDICADOR)
			result.free(r)
		end
		player:showTextDialog(3043, table.concat(linhas, "\n"))
		return false
	end
	if minha then
		player:sendCancelMessage("Voce ja disse quem te indicou.")
		return false
	end
	if player:getLevel() > MAX_LEVEL_PARA_INDICAR then
		player:sendCancelMessage(string.format("So da para indicar ate o level %d.", MAX_LEVEL_PARA_INDICAR))
		return false
	end
	local amigo = dadosJogador("`name` = " .. db.escapeString(param))
	if not amigo then
		player:sendCancelMessage("Nao existe personagem com esse nome.")
		return false
	end
	if amigo.conta == player:getAccountId() then
		player:sendCancelMessage("Nao vale indicar um personagem da sua propria conta.")
		return false
	end
	local online = Player(amigo.nome)
	local ipAmigo = online and online:getIp() or amigo.ip
	if ipAmigo ~= 0 and ipAmigo == player:getIp() then
		player:sendCancelMessage("Nao vale indicar alguem da mesma conexao de internet.")
		return false
	end
	db.query(string.format("INSERT IGNORE INTO `folgaot_indicacoes` (`indicado_id`, `indicador_id`, `criado`) VALUES (%d, %d, %d)",
		player:getGuid(), amigo.id, os.time()))
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Pronto! %s te indicou. Quando voce chegar ao level %d, voce ganha %d FOC e ele ganha %d FOC.",
		amigo.nome, NIVEL_INDICADO, PREMIO_INDICADO, PREMIO_INDICADOR))
	if online then
		online:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("%s disse que veio por sua indicacao! Quando ele chegar ao level %d, voce ganha %d FOC.",
			player:getName(), NIVEL_INDICADO, PREMIO_INDICADOR))
	end
	return false
end
cmdIndicar:register()

local function pagarIndicacao(player)
	local minha = indicacaoDe(player:getGuid())
	if not minha or minha.pago then return end
	db.query("UPDATE `folgaot_indicacoes` SET `pago` = 1 WHERE `indicado_id` = " .. player:getGuid())
	local quem = dadosJogador("`id` = " .. minha.indicador)
	player:addFolgaCoins(PREMIO_INDICADO)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Level %d! Voce ganhou %d FOC por ter vindo indicado por %s.",
		NIVEL_INDICADO, PREMIO_INDICADO, quem and quem.nome or "um amigo"))
	if quem then
		FOLGACOINS.adicionar(quem.conta, PREMIO_INDICADOR)
		local online = Player(quem.nome)
		if online then
			online:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("%s chegou ao level %d: voce ganhou %d FOC pela indicacao!",
				player:getName(), NIVEL_INDICADO, PREMIO_INDICADOR))
		end
	end
end

-- ----------------------------------------------------------------------------------------------- eventos

local avanco = CreatureEvent("FolgaOtLancamentoLevel")
function avanco.onAdvance(player, skill, oldLevel, newLevel)
	if skill ~= SKILL_LEVEL or newLevel <= oldLevel or player:getGroup():getId() >= 4 then return true end
	if corrida and oldLevel < corrida.nivel and newLevel >= corrida.nivel then
		chegouNaCorrida(player)
	end
	if oldLevel < NIVEL_INDICADO and newLevel >= NIVEL_INDICADO then
		pagarIndicacao(player)
	end
	return true
end
avanco:register()

local entrar = CreatureEvent("FolgaOtLancamentoLogin")
function entrar.onLogin(player)
	player:registerEvent("FolgaOtLancamentoLevel")
	if corrida and player:getLevel() < corrida.nivel then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Corrida] Corrida ao level %d acontecendo! Premios em FOC: veja !corrida", corrida.nivel))
	end
	return true
end
entrar:register()

local inicio = GlobalEvent("FolgaOtLancamentoInicio")
function inicio.onStartup()
	criarTabelas()
	carregarCorrida()
	return true
end
inicio:register()
