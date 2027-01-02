--[[
	Janela da Recompensa diaria (cliente/mods/folgaot_diario, opcode 217). Estado a partir do KV diario.* de
	sistemas/recompensa_diaria.lua; o botao "Pegar" usa o comando !diario. Ao entrar no jogo com a recompensa do dia
	esperando, a janela abre sozinha (como no Tibia).
]]

local OPCODE = 217
local PREMIOS = {"10.000 de ouro", "Pocoes (25)", "25.000 de ouro", "Pocoes (50)", "1 hora de +50% de experiencia",
	"50.000 de ouro", "100.000 de ouro, 1 exalted core"}

local function diaDoServidor()
	local t = os.date("*t")
	return math.floor(os.time({year = t.year, month = t.month, day = t.day, hour = 12}) / 86400)
end

local function estado(player)
	local kv = player:kv():scoped("diario")
	local hoje = diaDoServidor()
	local ultimo = kv:get("dia") or -10
	local seq = kv:get("seq") or 0
	local disponivel = ultimo ~= hoje
	local proximo = (ultimo == hoje - 1) and (seq % 7 + 1) or 1
	local t = os.date("*t")
	local amanha = os.time({year = t.year, month = t.month, day = t.day + 1, hour = 0})
	return {
		sequencia = disponivel and (ultimo == hoje - 1 and seq or 0) or seq,
		premios = PREMIOS, itens = RECOMPENSA_DIARIA_ITENS and RECOMPENSA_DIARIA_ITENS(player) or {}, dia = proximo, hoje = seq, disponivel = disponivel,
		falta = disponivel and 0 or (amanha - os.time()), descanso = {},
	}
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	if acao == "pegar" then
		comandoJanela(player, "diario", "")
	elseif acao ~= "ver" then
		return
	end
	enviarJanela(player, OPCODE, "estado", estado(player))
end

local entrar = CreatureEvent("JanelaDiarioLogin")
function entrar.onLogin(player)
	if (player:kv():scoped("diario"):get("dia") or -10) ~= diaDoServidor() then
		addEvent(function(pid)
			local p = Player(pid)
			if p then
				enviarJanela(p, OPCODE, "abrir", {})
				enviarJanela(p, OPCODE, "estado", estado(p))
			end
		end, 2000, player:getId())
	end
	return true
end
entrar:register()
