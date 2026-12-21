-- Recebe as mensagens das janelas do cliente e passa para JANELAS_OT (data/scripts/lib/janelas.lua)

local evento = CreatureEvent("OTTibiaJanelas")
function evento.onExtendedOpcode(player, opcode, buffer)
	local f = JANELAS_OT[opcode]
	if not f then
		return true
	end
	local ok, p = pcall(json.decode, buffer)
	if not ok or type(p) ~= "table" or type(p.action) ~= "string" then
		return true
	end
	local certo, erro = pcall(f, player, p.action, type(p.data) == "table" and p.data or {})
	if not certo then
		print(string.format("[janelas] opcode %d (%s): %s", opcode, p.action, tostring(erro)))
	end
	return true
end
evento:register()

local entrar = CreatureEvent("OTTibiaJanelasLogin")
function entrar.onLogin(player)
	player:registerEvent("OTTibiaJanelas")
	return true
end
entrar:register()
