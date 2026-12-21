-- FolgaCoins (FOC): a moeda do FolgaOt, guardada na conta (accounts.coins), como no FolgaOt antigo.
--   !coins                 saldo da conta
--   /coins Nome, 100       (grupo God) da FOC para a conta do jogador; numero negativo tira
-- As funcoes ficam em data/lib/canary/compat_canary.lua (FOLGACOINS, player:getFolgaCoins/addFolgaCoins/removeFolgaCoins).

local coins = TalkAction("!coins")

function coins.onSay(player, words, param)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("Sua conta tem %d FolgaCoins (FOC).", player:getFolgaCoins()))
	return false
end

coins:register()

local darCoins = TalkAction("/coins")

function darCoins.onSay(player, words, param)
	-- grupo God (id 6), o mesmo que o criar-conta.sh --admin da
	if player:getGroup():getId() < 6 then
		return true
	end

	local nome, quantidade = param:match("^%s*(.-)%s*,%s*(-?%d+)%s*$")
	quantidade = tonumber(quantidade)
	if not nome or nome == "" or not quantidade then
		player:sendCancelMessage("Use: /coins Nome, quantidade")
		return false
	end

	local r = db.storeQuery("SELECT `account_id`, `name` FROM `players` WHERE `name` = " .. db.escapeString(nome))
	if not r then
		player:sendCancelMessage("Jogador nao encontrado.")
		return false
	end
	local conta, nomeReal = result.getNumber(r, "account_id"), result.getString(r, "name")
	result.free(r)

	if quantidade < 0 then
		quantidade = -math.min(-quantidade, FOLGACOINS.saldo(conta))
	end
	FOLGACOINS.adicionar(conta, quantidade)
	local saldo = FOLGACOINS.saldo(conta)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("%s agora tem %d FOC.", nomeReal, saldo))

	local alvo = Player(nomeReal)
	if alvo and quantidade > 0 then
		alvo:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Voce recebeu %d FolgaCoins. Saldo: %d FOC.", quantidade, saldo))
	end
	return false
end

darCoins:separator(" ")
darCoins:register()
