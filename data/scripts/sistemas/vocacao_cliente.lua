--[[
	Manda a vocacao para o cliente do FolgaOt (opcode 210). O protocolo 8.60 nao informa a vocacao: sem isso a barra de
	atalhos mostrava todas as magias apagadas e o Assistente nao sabia montar a rotacao de magias.
	Numeracao do cliente: knight 1, paladin 2, sorcerer 3, druid 4, monk 5 (+10 promovido).
]]
local OPCODE = 210
local CLIENTE = {[1] = 3, [2] = 4, [3] = 2, [4] = 1, [5] = 13, [6] = 14, [7] = 12, [8] = 11, [9] = 5, [10] = 15}

function enviarVocacaoCliente(player)
	if player and player:isPlayer() then
		player:sendExtendedOpcode(OPCODE, tostring(CLIENTE[player:getVocation():getId()] or 0))
	end
end

local login = CreatureEvent("FolgaOtVocacaoCliente")
function login.onLogin(player)
	local id = player:getId()
	addEvent(function()
		enviarVocacaoCliente(Player(id))
	end, 1000)
	return true
end
login:register()
