--[[
	FolgaOt - guerras de guild no jogo
	Lider da guild (no chat do jogo):
	  !guerra                          guerras ativas, placar e convites
	  !guerra declarar Guild, frags    convida outra guild para a guerra (frags: 10 a 500, padrao 50)
	  !guerra aceitar Guild            aceita o convite: a guerra comeca na hora (sem caveira entre as duas guilds)
	  !guerra recusar Guild            recusa o convite
	  !guerra cancelar Guild           cancela um convite que voce mandou
	  !guerra render Guild             entrega a guerra (a outra guild vence)
	Cada morte de um membro por um inimigo conta um frag; quem chegar ao limite vence e a guerra acaba.
	Placar no canal da guild e na pagina Guerras do site (tabelas guild_wars e guildwar_kills).
	status em guild_wars: 0 convite, 1 ativa, 2 recusada, 3 cancelada, 4 terminada.
]]

local FRAGS_PADRAO, FRAGS_MIN, FRAGS_MAX = 50, 10, 500

local function guildPorNome(nome)
	local r = db.storeQuery("SELECT `id`, `name` FROM `guilds` WHERE `name` = " .. db.escapeString(nome))
	if not r then
		return nil
	end
	local id, n = result.getNumber(r, "id"), result.getString(r, "name")
	result.free(r)
	return id, n
end

local function avisarGuild(guildId, texto)
	for _, p in ipairs(Game.getPlayers()) do
		local g = p:getGuild()
		if g and g:getId() == guildId then
			p:sendTextMessage(MESSAGE_EVENT_ADVANCE, texto)
		end
	end
end

local function recarregar(guildA, guildB)
	for _, p in ipairs(Game.getPlayers()) do
		local g = p:getGuild()
		if g and (g:getId() == guildA or g:getId() == guildB) then
			p:recarregarGuerras()
		end
	end
end

local function guerraEntre(a, b, status)
	local r = db.storeQuery(string.format("SELECT `id`, `guild1`, `guild2`, `name1`, `name2`, `frags_limit` FROM `guild_wars` WHERE `status` = %d AND " ..
		"((`guild1` = %d AND `guild2` = %d) OR (`guild1` = %d AND `guild2` = %d)) ORDER BY `id` DESC LIMIT 1", status, a, b, b, a))
	if not r then
		return nil
	end
	local w = {id = result.getNumber(r, "id"), g1 = result.getNumber(r, "guild1"), g2 = result.getNumber(r, "guild2"),
		n1 = result.getString(r, "name1"), n2 = result.getString(r, "name2"), limite = result.getNumber(r, "frags_limit")}
	result.free(r)
	return w
end

local function placar(w)
	local function frags(g)
		local r = db.storeQuery(string.format("SELECT COUNT(*) AS `n` FROM `guildwar_kills` WHERE `warid` = %d AND `killerguild` = %d", w.id, g))
		local n = r and result.getNumber(r, "n") or 0
		if r then result.free(r) end
		return n
	end
	return frags(w.g1), frags(w.g2)
end

local function terminar(w, vencedor, perdedor, motivo)
	db.query(string.format("UPDATE `guild_wars` SET `status` = 4, `ended` = %d WHERE `id` = %d", os.time(), w.id))
	recarregar(w.g1, w.g2)
	local f1, f2 = placar(w)
	Game.broadcastMessage(string.format("[Guerra] %s venceu a guerra contra %s (%s %d x %d %s)%s.",
		vencedor, perdedor, w.n1, f1, f2, w.n2, motivo or ""), MESSAGE_EVENT_ADVANCE)
end

-- ------------------------------------------------------------------ frags
local function aoMorrer(player, corpse, killer, mostDamageKiller, unjustified, mostDamageUnjustified)
	local assassino = killer
	if assassino and assassino:isMonster() and assassino:getMaster() then
		assassino = assassino:getMaster()
	end
	if not assassino or not assassino:isPlayer() then
		return true
	end
	local gv, ga = player:getGuild(), assassino:getGuild()
	if not gv or not ga or gv:getId() == ga:getId() then
		return true
	end
	local w = guerraEntre(gv:getId(), ga:getId(), 1)
	if not w then
		return true
	end
	db.query(string.format("INSERT INTO `guildwar_kills` (`killer`, `target`, `killerguild`, `targetguild`, `time`, `warid`) VALUES (%s, %s, %d, %d, %d, %d)",
		db.escapeString(assassino:getName()), db.escapeString(player:getName()), ga:getId(), gv:getId(), os.time(), w.id))
	local f1, f2 = placar(w)
	local texto = string.format("[Guerra] %s matou %s. Placar: %s %d x %d %s (vence quem chegar a %d).",
		assassino:getName(), player:getName(), w.n1, f1, f2, w.n2, w.limite)
	avisarGuild(w.g1, texto)
	avisarGuild(w.g2, texto)
	if f1 >= w.limite then
		terminar(w, w.n1, w.n2)
	elseif f2 >= w.limite then
		terminar(w, w.n2, w.n1)
	end
	return true
end
GUERRAS_OT = {aoMorrer = aoMorrer}

local morte = CreatureEvent("FolgaOtGuerraMorte")
morte.onDeath = aoMorrer
morte:register()

local login = CreatureEvent("FolgaOtGuerraLogin")
function login.onLogin(player)
	player:registerEvent("FolgaOtGuerraMorte")
	return true
end
login:register()

-- ------------------------------------------------------------------ comandos
local function status(player, minha)
	local linhas = {"Guerras de " .. minha:getName() .. ":", ""}
	local r = db.storeQuery(string.format("SELECT `id`, `guild1`, `guild2`, `name1`, `name2`, `status`, `frags_limit` FROM `guild_wars` " ..
		"WHERE (`guild1` = %d OR `guild2` = %d) AND `status` IN (0, 1) ORDER BY `status` DESC, `id` DESC", minha:getId(), minha:getId()))
	if r then
		repeat
			local w = {id = result.getNumber(r, "id"), g1 = result.getNumber(r, "guild1"), g2 = result.getNumber(r, "guild2"),
				n1 = result.getString(r, "name1"), n2 = result.getString(r, "name2"), limite = result.getNumber(r, "frags_limit")}
			if result.getNumber(r, "status") == 1 then
				local f1, f2 = placar(w)
				linhas[#linhas + 1] = string.format("ATIVA: %s %d x %d %s (vence quem chegar a %d)", w.n1, f1, f2, w.n2, w.limite)
			elseif w.g1 == minha:getId() then
				linhas[#linhas + 1] = string.format("Convite enviado para %s (%d frags) - !guerra cancelar %s", w.n2, w.limite, w.n2)
			else
				linhas[#linhas + 1] = string.format("Convite de %s (%d frags) - !guerra aceitar %s ou !guerra recusar %s", w.n1, w.limite, w.n1, w.n1)
			end
		until not result.next(r)
		result.free(r)
	end
	if #linhas == 2 then
		linhas[#linhas + 1] = "Nenhuma guerra nem convite."
	end
	linhas[#linhas + 1] = ""
	linhas[#linhas + 1] = "Lider: !guerra declarar Guild, frags | aceitar | recusar | cancelar | render"
	player:showTextDialog(3424, table.concat(linhas, "\n"))
end

local comando = TalkAction("!guerra")
function comando.onSay(player, words, param)
	local minha = player:getGuild()
	if not minha then
		player:sendCancelMessage("Voce nao esta numa guild.")
		return false
	end
	param = param:gsub("^%s+", ""):gsub("%s+$", "")
	if param == "" then
		status(player, minha)
		return false
	end
	local acao, resto = param:match("^(%S+)%s*(.*)$")
	acao = (acao or ""):lower()
	if player:getGuildLevel() < 3 then
		player:sendCancelMessage("So o lider da guild pode declarar, aceitar ou encerrar guerras.")
		return false
	end
	local nomeAlvo, frags = resto:match("^(.-)%s*,%s*(%d+)$")
	nomeAlvo = nomeAlvo or resto
	local alvoId, alvoNome = guildPorNome(nomeAlvo)
	if not alvoId then
		player:sendCancelMessage("Guild nao encontrada: " .. nomeAlvo .. ".")
		return false
	end
	if alvoId == minha:getId() then
		player:sendCancelMessage("Escolha outra guild.")
		return false
	end
	if acao == "declarar" then
		if guerraEntre(minha:getId(), alvoId, 1) or guerraEntre(minha:getId(), alvoId, 0) then
			player:sendCancelMessage("Ja existe guerra ou convite entre as duas guilds.")
			return false
		end
		local limite = math.max(FRAGS_MIN, math.min(FRAGS_MAX, tonumber(frags) or FRAGS_PADRAO))
		db.query(string.format("INSERT INTO `guild_wars` (`guild1`, `guild2`, `name1`, `name2`, `status`, `started`, `ended`, `frags_limit`) VALUES (%d, %d, %s, %s, 0, %d, 0, %d)",
			minha:getId(), alvoId, db.escapeString(minha:getName()), db.escapeString(alvoNome), os.time(), limite))
		avisarGuild(minha:getId(), string.format("[Guerra] %s convidou %s para uma guerra de %d frags.", minha:getName(), alvoNome, limite))
		avisarGuild(alvoId, string.format("[Guerra] %s convidou a sua guild para uma guerra de %d frags. Lider: !guerra aceitar %s ou !guerra recusar %s.",
			minha:getName(), limite, minha:getName(), minha:getName()))
	elseif acao == "aceitar" or acao == "recusar" then
		local w = guerraEntre(minha:getId(), alvoId, 0)
		if not w or w.g2 ~= minha:getId() then
			player:sendCancelMessage("Nao ha convite de guerra de " .. alvoNome .. " para a sua guild.")
			return false
		end
		if acao == "recusar" then
			db.query(string.format("UPDATE `guild_wars` SET `status` = 2, `ended` = %d WHERE `id` = %d", os.time(), w.id))
			avisarGuild(w.g1, string.format("[Guerra] %s recusou a guerra.", minha:getName()))
			avisarGuild(w.g2, string.format("[Guerra] A sua guild recusou a guerra contra %s.", alvoNome))
			return false
		end
		db.query(string.format("UPDATE `guild_wars` SET `status` = 1, `started` = %d WHERE `id` = %d", os.time(), w.id))
		recarregar(w.g1, w.g2)
		Game.broadcastMessage(string.format("[Guerra] Comecou a guerra entre %s e %s! Vence quem chegar a %d frags.", w.n1, w.n2, w.limite), MESSAGE_EVENT_ADVANCE)
	elseif acao == "cancelar" then
		local w = guerraEntre(minha:getId(), alvoId, 0)
		if not w or w.g1 ~= minha:getId() then
			player:sendCancelMessage("Voce nao mandou convite de guerra para " .. alvoNome .. ".")
			return false
		end
		db.query(string.format("UPDATE `guild_wars` SET `status` = 3, `ended` = %d WHERE `id` = %d", os.time(), w.id))
		avisarGuild(w.g1, "[Guerra] Convite de guerra para " .. alvoNome .. " cancelado.")
		avisarGuild(w.g2, "[Guerra] " .. minha:getName() .. " cancelou o convite de guerra.")
	elseif acao == "render" then
		local w = guerraEntre(minha:getId(), alvoId, 1)
		if not w then
			player:sendCancelMessage("Nao ha guerra ativa contra " .. alvoNome .. ".")
			return false
		end
		terminar(w, alvoNome, minha:getName(), ", que se rendeu")
	else
		player:sendCancelMessage("Use: !guerra declarar Guild, frags | aceitar Guild | recusar Guild | cancelar Guild | render Guild")
	end
	return false
end
comando:separator(" ")
comando:register()
