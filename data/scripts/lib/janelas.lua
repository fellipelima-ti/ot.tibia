--[[
	Janelas do cliente do OT Tibia (cliente/mods/ottibia_*): conversam com o servidor por opcodes estendidos do
	OTClient, com mensagens JSON {action = "...", data = {...}}.

	JANELAS_OT[opcode] = function(player, acao, dados) responde a uma janela.
	COMANDOS_OT.<sistema>(player, words, param) e o comando de texto do sistema (!charm, !prey...): as janelas
	usam o mesmo caminho dos comandos para agir, assim as regras ficam num lugar so.
]]

COMANDOS_OT = COMANDOS_OT or {}
JANELAS_OT = JANELAS_OT or {}

-- O servidor 8.60 nao manda textos de mais de 8192 bytes num opcode: mensagens maiores vao em partes, no formato
-- que o OTClient junta sozinho (ProtocolGame.registerExtendedJSONOpcode): "S" inicio, "P" meio, "E" fim.
local PARTE = 8000

function enviarJanela(player, opcode, acao, dados)
	local ok, texto = pcall(json.encode, {action = acao, data = dados or {}})
	if not ok then
		print("[janelas] json: " .. tostring(texto))
		return
	end
	if #texto <= PARTE then
		player:sendExtendedOpcode(opcode, texto)
		return
	end
	local n = math.ceil(#texto / PARTE)
	for i = 1, n do
		local pedaco = texto:sub((i - 1) * PARTE + 1, i * PARTE)
		player:sendExtendedOpcode(opcode, (i == 1 and "S" or (i == n and "E" or "P")) .. pedaco)
	end
end

-- roda um comando de texto do sistema como se o jogador tivesse falado (as respostas vao como mensagens no jogo)
function comandoJanela(player, sistema, param)
	local f = COMANDOS_OT[sistema]
	if f then
		local ok, erro = pcall(f, player, "!" .. sistema, param or "")
		if not ok then
			print("[janelas] " .. sistema .. ": " .. tostring(erro))
		end
	end
end

function lookDe(mt)
	local o = mt and mt:outfit() or {}
	return {o.lookType or 0, o.lookHead or 0, o.lookBody or 0, o.lookLegs or 0, o.lookFeet or 0, o.lookAddons or 0, o.lookTypeEx or 0}
end
