--[[
	Janela da Forja (cliente/mods/folgaot_forja, opcode 208): os itens equipados que podem ir para a forja, o tier de
	cada um, o preco e o que falta para fundir ou transferir. As acoes usam o comando !forja.
]]

local OPCODE = 208
local NOME_PARTE = {cabeca = "Capacete", amuleto = "Amuleto", armadura = "Armadura", arma = "Arma", escudo = "Escudo",
	pernas = "Pernas", botas = "Botas", anel = "Anel"}
local EFEITO = {arma = "Onslaught: chance de +60% de dano", armadura = "Ruse: chance de desviar de um golpe"}

local function estado(player)
	local F = FORJA_OT
	local tile = Tile(player:getPosition())
	local pz = tile and tile:hasFlag(TILESTATE_PROTECTIONZONE) or false
	local dust = F.dust(player)
	local cores = player:getItemCount(F.CORE)
	local ouro = player:getMoney() + player:getBankBalance()
	local itens = {}
	for _, parte in ipairs(F.ORDEM) do
		local item = player:getSlotItem(F.PARTES[parte])
		local classe = item and FORJA_CLASSIFICACAO[item:getId()]
		if classe then
			local tier, max = item:getTierOT(), F.MAX_TIER[classe]
			local e = {parte = parte, nomeParte = NOME_PARTE[parte], id = item:getId(), nome = item:getName(), tier = tier,
				max = max, classe = classe}
			if EFEITO[parte] and tier > 0 then
				e.efeito = string.format("%s (%s%%)", EFEITO[parte], tostring(F.CHANCE_EFEITO[tier]))
			end
			-- fundir: precisa de outro igual (mesmo tier) na mochila
			if tier < max then
				local preco = F.PRECO[classe][tier + 1]
				local falta = nil
				if not F.acharNaMochila(player, item:getId(), tier) then
					falta = string.format("outro %s de tier %d na mochila", item:getName(), tier)
				end
				e.fundir = {ouro = preco[1], cores = preco[2], falta = falta}
			end
			-- transferir: tier 2 ou mais, para um item de tier 0 da mesma classe na mochila
			if tier >= 2 then
				local preco = F.PRECO[classe][tier]
				local destino = F.acharNaMochila(player, nil, 0, classe)
				e.transferir = {ouro = preco[1], cores = preco[2], destino = destino and destino:getName() or nil,
					falta = not destino and "um item de tier 0 da mesma classe na mochila" or nil}
			end
			itens[#itens + 1] = e
		end
	end
	return {dust = dust, dustMax = F.DUST_MAX, dustCusto = F.DUST_CUSTO, cores = cores, ouro = ouro, pz = pz, chance = F.CHANCE,
		coreId = F.CORE, itens = itens}
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	local parte = FORJA_OT.PARTES[d.parte or ""] and d.parte
	if (acao == "fundir" or acao == "transferir") and parte then
		comandoJanela(player, "forja", acao .. " " .. parte)
	elseif acao ~= "estado" then
		return
	end
	enviarJanela(player, OPCODE, "estado", estado(player))
end
