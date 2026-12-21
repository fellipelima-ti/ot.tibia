--[[
	Montarias do Tibia atual (data/XML/mounts.xml, do Canary: 236 montarias com os ids do cliente 15.x).
	O C++ guarda as montarias de cada jogador (storages reservadas) e a escolhida; so o cliente do OT Tibia
	(sistema 21) recebe e desenha montarias. Montar: Ctrl+R no cliente, o botao da janela de roupa ou !montar.
	Nao se monta em protection zone, e quem entra montado desce (como no Tibia).
	As montarias vem das quests do Canary (player:addMount) e do comando da equipe.

	!montar                    monta / desmonta
	!montarias                 lista as suas montarias
	/montaria Nome, Montaria   (equipe) da uma montaria a um jogador
]]

local function acharMontaria(nome)
	nome = (nome or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	for _, m in ipairs(Game.getMounts()) do
		if m.name:lower() == nome or tostring(m.id) == nome then
			return m
		end
	end
end

-- antes da etapa 8 as montarias ganhas ficavam guardadas no KV (montarias.<id>): passam para o C++
local entrar = CreatureEvent("SistemaMontariasLogin")
function entrar.onLogin(player)
	local kv = player:kv():scoped("montarias")
	for _, chave in ipairs(kv:keys()) do
		local id = tonumber(chave)
		if id and kv:get(chave) == true then
			player:addMount(id)
		end
		kv:remove(chave)
	end
	return true
end
entrar:register()

local montar = TalkAction("!montar", "!mount")
function montar.onSay(player, words, param)
	player:toggleMount(not player:isMounted())
	return false
end
montar:register()

local lista = TalkAction("!montarias", "!mounts")
function lista.onSay(player, words, param)
	local minhas = {}
	for _, m in ipairs(Game.getMounts()) do
		if player:hasMount(m.id) then
			minhas[#minhas + 1] = m.name
		end
	end
	local texto
	if #minhas == 0 then
		texto = "Voce ainda nao tem montarias. Elas vem de quests e eventos."
	else
		texto = string.format("Suas montarias (%d):\n%s\n\nEscolha na janela de roupa (Set Outfit) e monte com Ctrl+R ou !montar.",
			#minhas, table.concat(minhas, ", "))
	end
	player:showTextDialog(3502, texto)
	return false
end
lista:register()

local dar = TalkAction("/montaria")
function dar.onSay(player, words, param)
	if player:getGroup():getAccess() == false then
		return true
	end
	local nome, montaria = param:match("^(.-)%s*,%s*(.+)$")
	local alvo = nome and Player(nome)
	local m = montaria and acharMontaria(montaria)
	if not alvo or not m then
		player:sendCancelMessage("Use: /montaria Nome do jogador, Nome da montaria")
		return false
	end
	alvo:addMount(m.id)
	alvo:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Voce ganhou a montaria " .. m.name .. "!")
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("%s ganhou a montaria %s.", alvo:getName(), m.name))
	return false
end
dar:separator(" ")
dar:register()
