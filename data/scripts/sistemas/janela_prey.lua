--[[
	Janela do Prey (cliente/mods/folgaot_prey, opcode 206). O estado vem do KV do Prey (sistemas/prey.lua) e as acoes
	passam pelo comando !prey (trocar lista, escolher, sortear bonus).
]]

local OPCODE = 206

local function estado(player)
	local slots = {}
	for n = 1, 3 do
		local liberado = PREY_OT.liberado(player, n)
		if liberado then
			PREY_OT.garantirLista(player, n)
		end
		local kv = PREY_OT.espaco(player, n)
		local monstro = kv:get("monstro")
		local ativo = monstro ~= nil and (kv:get("tempo") or 0) > 0
		local valor = ativo and (kv:get("valor") or 0) or 0
		local s = {
			liberado = liberado, ativo = ativo, monstro = monstro or "", bonus = kv:get("tipo") or "",
			nomeBonus = PREY_OT.NOMES[kv:get("tipo") or ""] or "", valor = valor, estrelas = math.min(10, math.floor(valor / 4)),
			resta = ativo and kv:get("tempo") or 0, opcoes = {}, looks = {},
			gratisEm = math.max(0, (kv:get("trocaGratis") or 0) - os.time()), custoLista = PREY_OT.custo(player), auto = kv:get("auto") or 0,
		}
		if ativo then
			s.look = lookDe(MonsterType(monstro))
		else
			for i, nome in ipairs(kv:get("lista") or {}) do
				s.opcoes[i] = nome
				s.looks[i] = lookDe(MonsterType(nome))
			end
		end
		slots[n] = s
	end
	return {slots = slots, coringas = PREY_OT.coringas(player), gold = player:getMoney() + player:getBankBalance(), mao = player:getMoney(),
		banco = player:getBankBalance(), duracao = PREY_OT.DURACAO, listaGratis = PREY_OT.TROCA_GRATIS}
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	local n = tonumber(d.slot) or 0
	if acao == "lista" and n >= 1 and n <= 3 then
		comandoJanela(player, "prey", "trocar " .. n)
	elseif acao == "escolher" and n >= 1 and n <= 3 and tonumber(d.n) then
		comandoJanela(player, "prey", string.format("escolher %d %d", n, tonumber(d.n)))
	elseif acao == "bonus" and n >= 1 and n <= 3 then
		comandoJanela(player, "prey", "bonus " .. n)
	elseif acao == "monstro" and n >= 1 and n <= 3 and type(d.nome) == "string" then
		comandoJanela(player, "prey", string.format("monstro %d %s", n, d.nome))
	elseif acao == "auto" and n >= 1 and n <= 3 then
		local modo = ({bonus = "bonus", travar = "travar", ["1"] = "bonus", ["2"] = "travar"})[tostring(d.modo)] or "nada"
		comandoJanela(player, "prey", string.format("auto %d %s", n, modo))
	elseif acao ~= "estado" then
		return
	end
	enviarJanela(player, OPCODE, "estado", estado(player))
end
