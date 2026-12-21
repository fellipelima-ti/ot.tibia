--[[
	FolgaOt - Tasks
	  !task                  mostra as tasks do seu level, a task atual e a task diaria
	  !task dragons          comeca a task de Dragons (uma por vez; pode repetir quantas vezes quiser)
	  !task cancelar         desiste da task atual (perde o progresso)
	  !task diaria           aceita a task diaria (sorteada para voce entre as 4 mais altas do seu level; muda a meia-noite)
	Todo jogador que causou dano no monstro conta o abate (data/scripts/sistemas/abates.lua).
	Recompensa: experiencia, gold no banco e FolgaCoins. A diaria paga 1,5x e mais 5 FOC.
	Dados no KV do personagem (scoped "task").
]]

FOLGAOT_TASKS = {
	{nome = "Trolls",     monstros = {"troll", "swamp troll", "troll champion"},       kills = 100, level = 8,   exp = 15000,    gold = 2000,   coins = 0},
	{nome = "Rotworms",   monstros = {"rotworm", "carrion worm"},                      kills = 100, level = 8,   exp = 20000,    gold = 2000,   coins = 0},
	{nome = "Orcs",       monstros = {"orc", "orc spearman", "orc warrior", "orc shaman", "orc berserker", "orc leader", "orc rider", "orc warlord"},
	                                                                                   kills = 150, level = 15,  exp = 60000,    gold = 5000,   coins = 1},
	{nome = "Amazons",    monstros = {"amazon", "valkyrie"},                           kills = 150, level = 25,  exp = 120000,   gold = 8000,   coins = 2},
	{nome = "Ghouls",     monstros = {"ghoul", "skeleton", "ghost", "mummy"},          kills = 150, level = 30,  exp = 180000,   gold = 10000,  coins = 2},
	{nome = "Cyclops",    monstros = {"cyclops", "cyclops drone", "cyclops smith"},    kills = 200, level = 40,  exp = 400000,   gold = 15000,  coins = 3},
	{nome = "Spiders",    monstros = {"giant spider", "tarantula", "poison spider"},   kills = 150, level = 60,  exp = 900000,   gold = 25000,  coins = 5},
	{nome = "Dragons",    monstros = {"dragon", "dragon lord"},                        kills = 200, level = 70,  exp = 2000000,  gold = 40000,  coins = 8},
	{nome = "Vampires",   monstros = {"vampire", "necromancer", "demon skeleton"},     kills = 200, level = 80,  exp = 2500000,  gold = 40000,  coins = 8},
	{nome = "Demons",     monstros = {"demon"},                                        kills = 100, level = 130, exp = 8000000,  gold = 100000, coins = 20},
	{nome = "Grim Reapers", monstros = {"grim reaper"},                                kills = 200, level = 150, exp = 12000000, gold = 150000, coins = 25},
}
FOLGAOT_TASK_DIARIA = {multiplicador = 1.5, coinsExtra = 5}

local function kv(player)
	return player:kv():scoped("task")
end

local function num(player, chave)
	return tonumber(kv(player):get(chave)) or 0
end

local function taskDoMonstro(task, nome)
	for _, n in ipairs(task.monstros) do
		if n == nome then
			return true
		end
	end
	return false
end

local function taskAtual(player)
	local i = num(player, "atual")
	return FOLGAOT_TASKS[i] and i or nil
end

local function diariaDeHoje(player)
	local possiveis = {}
	for i, task in ipairs(FOLGAOT_TASKS) do
		if player:getLevel() >= task.level then
			possiveis[#possiveis + 1] = i
		end
	end
	if #possiveis == 0 then
		return nil
	end
	-- so as 4 tasks mais altas que o jogador pode fazer, para nao cair em trolls no level 200
	local inicio = math.max(1, #possiveis - 3)
	return possiveis[inicio + folgaotSorteio(folgaotDia() * 31 + player:getGuid(), #possiveis - inicio + 1) - 1]
end

local function diariaAtiva(player)
	return num(player, "diariaDia") == folgaotDia() and num(player, "diariaFeita") ~= folgaotDia()
end

local function premio(task, diaria)
	local mult = diaria and FOLGAOT_TASK_DIARIA.multiplicador or 1
	return math.floor(task.exp * mult), math.floor(task.gold * mult),
		math.floor(task.coins * mult) + (diaria and FOLGAOT_TASK_DIARIA.coinsExtra or 0)
end

local function premioTexto(task, diaria)
	local exp, gold, coins = premio(task, diaria)
	return string.format("%d exp, %d gold%s", exp, gold, coins > 0 and (", " .. coins .. " FOC") or "")
end

local function pagar(player, task, diaria)
	local exp, gold, coins = premio(task, diaria)
	player:addExperience(exp, true)
	player:setBankBalance(player:getBankBalance() + gold)
	if coins > 0 then
		player:addFolgaCoins(coins)
	end
	return premioTexto(task, diaria) .. " (gold no banco)"
end

local function mostrar(player)
	local linhas = {"Tasks (digite !task <nome> para comecar):", ""}
	for _, task in ipairs(FOLGAOT_TASKS) do
		if player:getLevel() >= task.level then
			linhas[#linhas + 1] = string.format("%s - %d kills, level %d: %s", task.nome, task.kills, task.level, premioTexto(task))
		end
	end
	linhas[#linhas + 1] = ""
	local atual = taskAtual(player)
	if atual then
		local t = FOLGAOT_TASKS[atual]
		linhas[#linhas + 1] = string.format("Task atual: %s (%d/%d). Para desistir: !task cancelar", t.nome, num(player, "kills"), t.kills)
	else
		linhas[#linhas + 1] = "Voce nao tem task em andamento."
	end
	local d = diariaAtiva(player) and num(player, "diariaTask") or diariaDeHoje(player)
	local t = FOLGAOT_TASKS[d]
	if t then
		if num(player, "diariaFeita") == folgaotDia() then
			linhas[#linhas + 1] = "Task diaria: ja entregue hoje. Volte amanha!"
		elseif diariaAtiva(player) then
			linhas[#linhas + 1] = string.format("Task diaria: %s (%d/%d).", t.nome, num(player, "diariaKills"), t.kills)
		else
			linhas[#linhas + 1] = string.format("Task diaria de hoje: %s - %d kills: %s. Digite !task diaria para aceitar.",
				t.nome, t.kills, premioTexto(t, true))
		end
	end
	player:showTextDialog(2821, table.concat(linhas, "\n")) -- livro
end

local comando = TalkAction("!task")
function comando.onSay(player, words, param)
	param = param:lower():gsub("^%s+", ""):gsub("%s+$", "")
	if param == "" then
		mostrar(player)
	elseif param == "cancelar" then
		if not taskAtual(player) then
			player:sendCancelMessage("Voce nao tem task em andamento.")
		else
			kv(player):set("atual", 0)
			kv(player):set("kills", 0)
			player:sendTextMessage(MESSAGE_INFO_DESCR, "Task cancelada.")
		end
	elseif param == "diaria" then
		local d = diariaDeHoje(player)
		if not d then
			player:sendCancelMessage("Nao ha task diaria para o seu level.")
		elseif num(player, "diariaFeita") == folgaotDia() then
			player:sendCancelMessage("Voce ja entregou a task diaria de hoje. Volte amanha!")
		elseif diariaAtiva(player) then
			player:sendCancelMessage("Voce ja aceitou a task diaria. Veja o progresso com !task.")
		else
			kv(player):set("diariaDia", folgaotDia())
			kv(player):set("diariaTask", d)
			kv(player):set("diariaKills", 0)
			local t = FOLGAOT_TASKS[d]
			player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("Task diaria aceita: mate %d %s ate a meia-noite. Recompensa: %s.",
				t.kills, t.nome, premioTexto(t, true)))
		end
	else
		local escolhida
		for i, task in ipairs(FOLGAOT_TASKS) do
			if task.nome:lower() == param then
				escolhida = i
			end
		end
		if not escolhida then
			player:sendCancelMessage("Task nao encontrada. Digite !task para ver a lista.")
		elseif taskAtual(player) then
			player:sendCancelMessage("Voce ja tem uma task. Termine ou use !task cancelar.")
		elseif player:getLevel() < FOLGAOT_TASKS[escolhida].level then
			player:sendCancelMessage(string.format("Essa task precisa de level %d.", FOLGAOT_TASKS[escolhida].level))
		else
			local t = FOLGAOT_TASKS[escolhida]
			kv(player):set("atual", escolhida)
			kv(player):set("kills", 0)
			player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("Task iniciada: mate %d %s. Recompensa: %s.", t.kills, t.nome, premioTexto(t)))
		end
	end
	return false
end
comando:separator(" ")
comando:register()

local function avisar(player, rotulo, kills, total)
	if kills % 10 == 0 or total - kills <= 5 then
		player:sendTextMessage(MESSAGE_STATUS_SMALL, string.format("[%s] %d/%d", rotulo, kills, total))
	end
end

folgaotAoAbater(function(player, nome)
	local atual = taskAtual(player)
	if atual and taskDoMonstro(FOLGAOT_TASKS[atual], nome) then
		local t = FOLGAOT_TASKS[atual]
		local kills = num(player, "kills") + 1
		if kills >= t.kills then
			kv(player):set("atual", 0)
			kv(player):set("kills", 0)
			local texto = pagar(player, t, false)
			player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Task %s completa! Voce ganhou: %s.", t.nome, texto))
		else
			kv(player):set("kills", kills)
			avisar(player, "Task " .. t.nome, kills, t.kills)
		end
	end

	if diariaAtiva(player) then
		local t = FOLGAOT_TASKS[num(player, "diariaTask")]
		if t and taskDoMonstro(t, nome) then
			local kills = num(player, "diariaKills") + 1
			kv(player):set("diariaKills", kills)
			if kills >= t.kills then
				kv(player):set("diariaFeita", folgaotDia())
				local texto = pagar(player, t, true)
				player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_RED)
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Task diaria completa! Voce ganhou: %s.", texto))
			else
				avisar(player, "Diaria " .. t.nome, kills, t.kills)
			end
		end
	end
end)
