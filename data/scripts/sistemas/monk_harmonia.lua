-- Limpa a harmonia/virtude do Monk (data/scripts/lib/canary_magias.lua) quando o jogador sai.
local saida = CreatureEvent("MonkHarmoniaSaida")
function saida.onLogout(player)
	local id = player:getId()
	MONK.harmonia[id], MONK.virtude[id] = nil, nil
	if MONK.avatar then MONK.avatar[id] = nil end
	return true
end
saida:register()

local entrada = CreatureEvent("MonkHarmoniaEntrada")
function entrada.onLogin(player)
	player:registerEvent("MonkHarmoniaSaida")
	return true
end
entrada:register()
