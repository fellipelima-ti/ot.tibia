--[[
	Janela do santuario de imbuement (cliente/mods/ottibia_imbuement, opcode 204). Abre ao usar um imbuing shrine.
	Catalogo e estado a partir de IMBUEMENTS_OT (dados do Canary) e dos itens equipados; as acoes usam o comando
	!imbuir (por e tirar), que confere o shrine, a conta premium, os materiais e o ouro.
]]

local OPCODE = 204
local D = IMBUEMENTS_OT
local NOME_PARTE = {cabeca = "Capacete", amuleto = "Amuleto", armadura = "Armadura", arma = "Arma", escudo = "Escudo",
	pernas = "Pernas", botas = "Botas", anel = "Anel"}

-- catalogo: um tipo por nome (Scorch, Vampirism...), com os 3 niveis (Basic, Intricate, Powerful)
local catalogo, ordemTipos = nil, {}
local function montarCatalogo()
	if catalogo then
		return catalogo
	end
	local porNome = {}
	for i, t in ipairs(D.tipos) do
		local c = porNome[t.nome]
		if not c then
			c = {t.nome, t.nome, {}}
			porNome[t.nome] = c
			ordemTipos[#ordemTipos + 1] = t.nome
		end
		local b = D.bases[t.base]
		local mats = {}
		for _, it in ipairs(t.itens) do
			mats[#mats + 1] = {ItemType(it[1]):getName(), it[2]}
		end
		c[3][t.base] = {string.format("%s %s: %s (%d%% de chance)", b.nome, t.nome, t.descricao or "", b.chance), b.preco, mats}
	end
	catalogo = {max = 3, tipos = {}}
	for _, nome in ipairs(ordemTipos) do
		local c = porNome[nome]
		if c[3][1] and c[3][2] and c[3][3] then
			catalogo.tipos[#catalogo.tipos + 1] = c
		end
	end
	return catalogo
end

local function horas(seg)
	return string.format("%dh%02d", math.floor(seg / 3600), math.floor(seg % 3600 / 60))
end

local function estado(player)
	local itens, precisa = {}, {}
	for _, parte in ipairs(IMBUIR_OT.ORDEM_PARTES) do
		local item = player:getSlotItem(IMBUIR_OT.PARTES[parte])
		local ac = item and IMBUIR_OT.itemAceita(item)
		if ac then
			local tem, pode, ja = {}, {}, {}
			for n = 1, ac.espacos do
				local i, t = IMBUIR_OT.lerEspaco(item, n)
				local tipo = i and D.tipos[i]
				if tipo then
					tem[#tem + 1] = {tipo.nome, D.bases[tipo.base].nome .. " " .. tipo.nome, horas(t)}
					ja[tipo.nome] = true
				end
			end
			for _, i in ipairs(IMBUIR_OT.opcoes(item)) do
				local t = D.tipos[i]
				if not ja[t.nome] and not pode[t.nome] then
					pode[t.nome] = true
					pode[#pode + 1] = t.nome
					for _, it in ipairs(t.itens) do
						precisa[it[1]] = true
					end
				end
			end
			local lista = {}
			for _, nome in ipairs(pode) do
				lista[#lista + 1] = nome
			end
			itens[#itens + 1] = {parte, NOME_PARTE[parte], item:getId(), item:getName(), tem, lista}
		end
	end
	local mats = {}
	for id in pairs(precisa) do
		mats[ItemType(id):getName()] = player:getItemCount(id)
	end
	return {gold = player:getMoney() + player:getBankBalance(), mats = mats, itens = itens}
end

local enviouCatalogo = {}
local function enviarCatalogo(player)
	if not enviouCatalogo[player:getGuid()] then
		enviarJanela(player, OPCODE, "catalogo", montarCatalogo())
		enviouCatalogo[player:getGuid()] = true
	end
end

function IMBUIR_OT.abrirJanela(player)
	enviarCatalogo(player)
	enviarJanela(player, OPCODE, "abrir", estado(player))
end

-- numero do imbuement na lista do comando !imbuir <parte> (a ordem de IMBUIR_OT.opcoes)
local function numeroNaLista(item, nome, nivel)
	for k, i in ipairs(IMBUIR_OT.opcoes(item)) do
		local t = D.tipos[i]
		if t.nome == nome and t.base == nivel then
			return k
		end
	end
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	if acao == "ola" then
		enviouCatalogo[player:getGuid()] = nil
		return
	end
	local parte = IMBUIR_OT.PARTES[d.parte or d.slot or ""] and (d.parte or d.slot)
	local item = parte and player:getSlotItem(IMBUIR_OT.PARTES[parte])
	if not item then
		return
	end
	if acao == "imbuir" then
		local k = numeroNaLista(item, tostring(d.tipo or ""), tonumber(d.nivel) or 0)
		if k then
			comandoJanela(player, "imbuir", parte .. " " .. k)
		end
	elseif acao == "remover" then
		local ac = IMBUIR_OT.itemAceita(item)
		for n = 1, ac and ac.espacos or 0 do
			local i = IMBUIR_OT.lerEspaco(item, n)
			if i and D.tipos[i] and D.tipos[i].nome == d.tipo then
				comandoJanela(player, "imbuir", parte .. " limpar " .. n)
				break
			end
		end
	else
		return
	end
	enviarJanela(player, OPCODE, "estado", estado(player))
end
