--[[
	FolgaOt - tickets de suporte dentro do jogo (fale com a staff sem sair do cliente)

	Jogador: abre um chamado (assunto + mensagem), acompanha a conversa e responde; recebe aviso quando a staff responde.
	Staff (GM, tutor...: grupo com acesso): ve todos os chamados abertos, responde e fecha.
	No cliente FolgaOt: janela "Suporte" (cliente/mods/folgaot_ticket, opcode 207, pelas janelas de data/scripts/lib/janelas.lua).
	Tambem no site (pagina Suporte, as mesmas tabelas).

	!ticket <mensagem>   abre um chamado pelo chat (sem a janela)
	!tickets             lista os seus chamados (staff: os abertos)
]]

TICKETS = {
	opcode = 207,
	maxAbertos = 3,          -- chamados abertos por conta
	intervalo = 60,          -- segundos entre um chamado novo e outro
	maxTexto = 600,
	maxAssunto = 60,
}

local T = TICKETS
local comJanela = {}
local ultimoNovo = {}

local function instalar()
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_tickets` (
		`id` int NOT NULL AUTO_INCREMENT,
		`account_id` int NOT NULL, `player_id` int NOT NULL, `player_name` varchar(255) NOT NULL DEFAULT '',
		`assunto` varchar(80) NOT NULL DEFAULT '', `estado` varchar(12) NOT NULL DEFAULT 'aberto',
		`criado` bigint NOT NULL DEFAULT 0, `atualizado` bigint NOT NULL DEFAULT 0,
		`lido_jogador` tinyint NOT NULL DEFAULT 1, `lido_staff` tinyint NOT NULL DEFAULT 0,
		PRIMARY KEY (`id`), KEY `conta` (`account_id`), KEY `estado` (`estado`)
	) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8]])
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_ticket_msgs` (
		`id` int NOT NULL AUTO_INCREMENT, `ticket_id` int NOT NULL,
		`autor` varchar(255) NOT NULL DEFAULT '', `staff` tinyint NOT NULL DEFAULT 0,
		`texto` text NOT NULL, `criado` bigint NOT NULL DEFAULT 0,
		PRIMARY KEY (`id`), KEY `ticket` (`ticket_id`)
	) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8]])
end

local iniciar = GlobalEvent("FolgaOtTicketsInstalar")
function iniciar.onStartup()
	instalar()
	return true
end
iniciar:register()

local function ehStaff(player)
	return player:getGroup():getAccess()
end

local function enviar(player, acao, d)
	enviarJanela(player, T.opcode, acao, d)
end

local function limpar(texto, max)
	texto = tostring(texto or ""):gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return texto:sub(1, max)
end

local function lerTicket(id)
	local r = db.storeQuery("SELECT * FROM `folgaot_tickets` WHERE `id` = " .. math.floor(tonumber(id) or 0))
	if not r then
		return nil
	end
	local t = {
		id = result.getNumber(r, "id"), conta = result.getNumber(r, "account_id"), jogador = result.getString(r, "player_name"),
		assunto = result.getString(r, "assunto"), estado = result.getString(r, "estado"),
		criado = result.getNumber(r, "criado"), atualizado = result.getNumber(r, "atualizado"),
		lidoJogador = result.getNumber(r, "lido_jogador"), lidoStaff = result.getNumber(r, "lido_staff"),
	}
	result.free(r)
	return t
end

local function podeVer(player, t)
	return t and (ehStaff(player) or t.conta == player:getAccountId())
end

local function lista(player)
	local sql
	if ehStaff(player) then
		sql = "SELECT * FROM `folgaot_tickets` WHERE `estado` <> 'fechado' OR `account_id` = " .. player:getAccountId() .. " ORDER BY `lido_staff` ASC, `atualizado` DESC LIMIT 60"
	else
		sql = "SELECT * FROM `folgaot_tickets` WHERE `account_id` = " .. player:getAccountId() .. " ORDER BY `atualizado` DESC LIMIT 30"
	end
	local out = {}
	local r = db.storeQuery(sql)
	if r then
		repeat
			out[#out + 1] = {
				id = result.getNumber(r, "id"), assunto = result.getString(r, "assunto"), estado = result.getString(r, "estado"),
				jogador = result.getString(r, "player_name"), atualizado = result.getNumber(r, "atualizado"),
				novo = ehStaff(player) and result.getNumber(r, "lido_staff") == 0 or (not ehStaff(player) and result.getNumber(r, "lido_jogador") == 0),
			}
		until not result.next(r)
		result.free(r)
	end
	return {tickets = out, staff = ehStaff(player)}
end

local function ver(player, id)
	local t = lerTicket(id)
	if not podeVer(player, t) then
		return nil, "Chamado nao encontrado."
	end
	local msgs = {}
	local r = db.storeQuery("SELECT * FROM `folgaot_ticket_msgs` WHERE `ticket_id` = " .. t.id .. " ORDER BY `id` ASC")
	if r then
		repeat
			msgs[#msgs + 1] = {autor = result.getString(r, "autor"), staff = result.getNumber(r, "staff") == 1,
				texto = result.getString(r, "texto"), quando = os.date("%d/%m %H:%M", result.getNumber(r, "criado"))}
		until not result.next(r)
		result.free(r)
	end
	if ehStaff(player) and t.conta ~= player:getAccountId() then
		db.query("UPDATE `folgaot_tickets` SET `lido_staff` = 1 WHERE `id` = " .. t.id)
	else
		db.query("UPDATE `folgaot_tickets` SET `lido_jogador` = 1 WHERE `id` = " .. t.id)
	end
	return {id = t.id, assunto = t.assunto, estado = t.estado, jogador = t.jogador, msgs = msgs,
		staff = ehStaff(player), criado = os.date("%d/%m/%Y %H:%M", t.criado)}
end

local function avisarStaff(texto)
	for _, p in ipairs(Game.getPlayers()) do
		if ehStaff(p) then
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto)
			if comJanela[p:getId()] then
				enviar(p, "lista", lista(p))
			end
		end
	end
end

local function avisarConta(conta, texto, id)
	for _, p in ipairs(Game.getPlayers()) do
		if p:getAccountId() == conta then
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto)
			p:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			if comJanela[p:getId()] then
				enviar(p, "lista", lista(p))
				enviar(p, "ver", ver(p, id))
			end
		end
	end
end

local function abrir(player, assunto, texto)
	assunto = limpar(assunto, T.maxAssunto)
	texto = limpar(texto, T.maxTexto)
	if #texto < 5 then
		return nil, "Escreva a sua mensagem (pelo menos 5 letras)."
	end
	if assunto == "" then
		assunto = texto:sub(1, 40)
	end
	local conta = player:getAccountId()
	if (ultimoNovo[conta] or 0) + T.intervalo > os.time() and not ehStaff(player) then
		return nil, "Espere um pouco antes de abrir outro chamado."
	end
	local r = db.storeQuery("SELECT COUNT(*) AS `n` FROM `folgaot_tickets` WHERE `account_id` = " .. conta .. " AND `estado` <> 'fechado'")
	local abertos = r and result.getNumber(r, "n") or 0
	if r then result.free(r) end
	if abertos >= T.maxAbertos and not ehStaff(player) then
		return nil, string.format("Voce ja tem %d chamados abertos. Espere a resposta ou feche um deles.", abertos)
	end
	local agora = os.time()
	db.query(string.format("INSERT INTO `folgaot_tickets` (`account_id`, `player_id`, `player_name`, `assunto`, `estado`, `criado`, `atualizado`, `lido_jogador`, `lido_staff`) VALUES (%d, %d, %s, %s, 'aberto', %d, %d, 1, 0)",
		conta, player:getGuid(), db.escapeString(player:getName()), db.escapeString(assunto), agora, agora))
	local r2 = db.storeQuery("SELECT MAX(`id`) AS `id` FROM `folgaot_tickets` WHERE `account_id` = " .. conta)
	local id = r2 and result.getNumber(r2, "id") or 0
	if r2 then result.free(r2) end
	db.query(string.format("INSERT INTO `folgaot_ticket_msgs` (`ticket_id`, `autor`, `staff`, `texto`, `criado`) VALUES (%d, %s, 0, %s, %d)",
		id, db.escapeString(player:getName()), db.escapeString(texto), agora))
	ultimoNovo[conta] = agora
	avisarStaff(string.format("[Suporte] Chamado novo #%d de %s: %s", id, player:getName(), assunto))
	return id, string.format("Chamado #%d aberto. A staff vai responder aqui e voce recebe um aviso.", id)
end

local function responder(player, id, texto)
	local t = lerTicket(id)
	if not podeVer(player, t) then
		return nil, "Chamado nao encontrado."
	end
	texto = limpar(texto, T.maxTexto)
	if #texto < 2 then
		return nil, "Escreva a resposta."
	end
	local staff = ehStaff(player) and t.conta ~= player:getAccountId()
	local agora = os.time()
	db.query(string.format("INSERT INTO `folgaot_ticket_msgs` (`ticket_id`, `autor`, `staff`, `texto`, `criado`) VALUES (%d, %s, %d, %s, %d)",
		t.id, db.escapeString(player:getName()), staff and 1 or 0, db.escapeString(texto), agora))
	if staff then
		db.query(string.format("UPDATE `folgaot_tickets` SET `estado` = 'respondido', `atualizado` = %d, `lido_jogador` = 0, `lido_staff` = 1 WHERE `id` = %d", agora, t.id))
		avisarConta(t.conta, string.format("[Suporte] A staff respondeu o seu chamado #%d (%s). Abra a janela Suporte ou digite !tickets.", t.id, t.assunto), t.id)
	else
		db.query(string.format("UPDATE `folgaot_tickets` SET `estado` = 'aberto', `atualizado` = %d, `lido_staff` = 0 WHERE `id` = %d", agora, t.id))
		avisarStaff(string.format("[Suporte] %s respondeu o chamado #%d.", player:getName(), t.id))
	end
	return t.id, "Mensagem enviada."
end

local function fechar(player, id)
	local t = lerTicket(id)
	if not podeVer(player, t) then
		return nil, "Chamado nao encontrado."
	end
	db.query(string.format("UPDATE `folgaot_tickets` SET `estado` = 'fechado', `atualizado` = %d WHERE `id` = %d", os.time(), t.id))
	if ehStaff(player) and t.conta ~= player:getAccountId() then
		avisarConta(t.conta, string.format("[Suporte] O seu chamado #%d foi fechado pela staff.", t.id), t.id)
	end
	return t.id, string.format("Chamado #%d fechado.", t.id)
end

local function resposta(player, id, msg)
	enviar(player, "msg", {texto = msg, erro = id == nil})
	if id then
		enviar(player, "lista", lista(player))
		local v = ver(player, id)
		if v then enviar(player, "ver", v) end
	end
end

JANELAS_OT[T.opcode] = function(player, acao, d)
	if acao == "ola" then
		comJanela[player:getId()] = true
	elseif acao == "lista" then
		comJanela[player:getId()] = true
		enviar(player, "lista", lista(player))
	elseif acao == "ver" then
		local v, erro = ver(player, d.id)
		if v then enviar(player, "ver", v) else enviar(player, "msg", {texto = erro, erro = true}) end
	elseif acao == "abrir" then
		resposta(player, abrir(player, d.assunto, d.texto))
	elseif acao == "responder" then
		resposta(player, responder(player, d.id, d.texto))
	elseif acao == "fechar" then
		resposta(player, fechar(player, d.id))
	end
end

local login = CreatureEvent("FolgaOtTicketLogin")
function login.onLogin(player)
	player:registerEvent("FolgaOtTicketLogout")
	local r = db.storeQuery("SELECT COUNT(*) AS `n` FROM `folgaot_tickets` WHERE `account_id` = " .. player:getAccountId() .. " AND `lido_jogador` = 0")
	local n = r and result.getNumber(r, "n") or 0
	if r then result.free(r) end
	if n > 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Suporte] Voce tem %d resposta(s) da staff nos seus chamados. Abra a janela Suporte ou digite !tickets.", n))
	end
	if ehStaff(player) then
		local r2 = db.storeQuery("SELECT COUNT(*) AS `n` FROM `folgaot_tickets` WHERE `estado` = 'aberto' AND `lido_staff` = 0")
		local m = r2 and result.getNumber(r2, "n") or 0
		if r2 then result.free(r2) end
		if m > 0 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Suporte] %d chamado(s) esperando resposta da staff.", m))
		end
	end
	return true
end
login:register()

local logout = CreatureEvent("FolgaOtTicketLogout")
function logout.onLogout(player)
	comJanela[player:getId()] = nil
	return true
end
logout:register()

-- pelo chat, para quem nao usa o cliente FolgaOt
local cmdAbrir = TalkAction("!ticket")
cmdAbrir:separator(" ")
function cmdAbrir.onSay(player, words, param)
	if param == "" then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Use: !ticket <sua mensagem>. Ou abra a janela Suporte no cliente FolgaOt.")
		return false
	end
	local id, msg = abrir(player, "", param)
	if id then player:sendTextMessage(MESSAGE_INFO_DESCR, "[Suporte] " .. msg) else player:sendCancelMessage(msg) end
	return false
end
cmdAbrir:register()

local cmdLista = TalkAction("!tickets")
function cmdLista.onSay(player, words, param)
	local l = lista(player)
	local linhas = {l.staff and "Chamados (staff)" or "Seus chamados", ""}
	for _, t in ipairs(l.tickets) do
		linhas[#linhas + 1] = string.format("#%d [%s]%s %s%s", t.id, t.estado, t.novo and " (novo)" or "", l.staff and (t.jogador .. ": ") or "", t.assunto)
		local v = ver(player, t.id)
		if v and v.msgs[#v.msgs] then
			local m = v.msgs[#v.msgs]
			linhas[#linhas + 1] = string.format("   ultima: %s%s: %s", m.autor, m.staff and " (staff)" or "", m.texto:sub(1, 120))
		end
	end
	if #l.tickets == 0 then
		linhas[#linhas + 1] = "Nenhum chamado. Use !ticket <mensagem> ou a janela Suporte."
	end
	player:showTextDialog(3502, table.concat(linhas, "\n"))
	return false
end
cmdLista:register()
