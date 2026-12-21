--[[
	Janela do Mercado (cliente/mods/folgaot_mercado, opcode 203): ofertas a venda (busca por nome, paginada), itens da
	mochila que podem ir a venda e as ofertas do jogador. Comprar, vender e retirar usam o comando !mercado.
]]

local OPCODE = 203
local POR_PAGINA = 40

local function noPz(player)
	local tile = Tile(player:getPosition())
	return tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)
end

local function saldo(player)
	return {gold = player:getMoney() + player:getBankBalance(), coins = player:getFolgaCoins()}
end

local function ofertas(player, texto, pagina)
	MERCADO_OT.tabela()
	texto = (texto or ""):lower()
	local todas = {}
	local r = db.storeQuery("SELECT `id`, `nome_vendedor`, `item`, `quantidade`, `preco` FROM `mercado_ot` ORDER BY `preco` ASC, `id` ASC LIMIT 2000")
	if r then
		repeat
			local item = result.getNumber(r, "item")
			local nome = ItemType(item):getName()
			if texto == "" or nome:lower():find(texto, 1, true) then
				todas[#todas + 1] = {id = result.getNumber(r, "id"), item = item, nome = nome, qtd = result.getNumber(r, "quantidade"),
					preco = result.getNumber(r, "preco"), moeda = "gold", vendedor = result.getString(r, "nome_vendedor")}
			end
		until not result.next(r)
		result.free(r)
	end
	pagina = math.max(1, tonumber(pagina) or 1)
	local fatia = {}
	for i = (pagina - 1) * POR_PAGINA + 1, math.min(#todas, pagina * POR_PAGINA) do
		fatia[#fatia + 1] = todas[i]
	end
	return {ofertas = fatia, total = #todas, pagina = pagina, porPagina = POR_PAGINA, saldo = saldo(player)}
end

-- itens da mochila (e das bolsas dentro dela) que podem ir a venda, somados por id
local function paraVenda(player)
	local contagem, ordem = {}, {}
	local bp = player:getSlotItem(CONST_SLOT_BACKPACK)
	local fila = {bp and bp:isContainer() and bp or nil}
	while #fila > 0 do
		local c = table.remove(fila, 1)
		for i = 0, c:getSize() - 1 do
			local it = c:getItem(i)
			if it then
				if it:isContainer() then
					fila[#fila + 1] = it
				end
				local t = it:getType()
				if t:isPickupable() and t:getId() ~= ITEM_GOLD_COIN and t:getId() ~= ITEM_PLATINUM_COIN and t:getId() ~= ITEM_CRYSTAL_COIN
					and not (it:isContainer() and it:getSize() > 0) then
					local id = it:getId()
					if not contagem[id] then
						contagem[id] = 0
						ordem[#ordem + 1] = id
					end
					contagem[id] = contagem[id] + it:getCount()
				end
			end
		end
	end
	local itens = {}
	for _, id in ipairs(ordem) do
		itens[#itens + 1] = {chave = id, item = id, nome = ItemType(id):getName(), qtd = contagem[id]}
		if #itens >= 120 then
			break
		end
	end
	return {itens = itens, taxa = math.floor(MERCADO_OT.TAXA * 100), max = MERCADO_OT.LIMITE_OFERTAS}
end

local function minhas(player)
	MERCADO_OT.tabela()
	local l = {}
	local r = db.storeQuery("SELECT `id`, `item`, `quantidade`, `preco` FROM `mercado_ot` WHERE `vendedor` = " .. player:getGuid() .. " ORDER BY `id`")
	if r then
		repeat
			local item = result.getNumber(r, "item")
			l[#l + 1] = {id = result.getNumber(r, "id"), item = item, nome = ItemType(item):getName(), qtd = result.getNumber(r, "quantidade"),
				preco = result.getNumber(r, "preco"), moeda = "gold"}
		until not result.next(r)
		result.free(r)
	end
	return {ofertas = l, max = MERCADO_OT.LIMITE_OFERTAS}
end

local function erro(player, texto)
	player:sendCancelMessage(texto)
	enviarJanela(player, OPCODE, "msg", {texto = texto, erro = true})
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	if acao == "ola" then
		return
	end
	if not noPz(player) then
		erro(player, "Use o mercado numa zona de protecao (templo, depot).")
		return
	end
	if acao == "abrir" then
		enviarJanela(player, OPCODE, "abrir", ofertas(player, "", 1))
	elseif acao == "buscar" then
		enviarJanela(player, OPCODE, "lista", ofertas(player, d.texto, d.pagina))
	elseif acao == "venda" then
		enviarJanela(player, OPCODE, "venda", paraVenda(player))
	elseif acao == "minhas" then
		enviarJanela(player, OPCODE, "minhas", minhas(player))
	elseif acao == "comprar" and tonumber(d.id) then
		comandoJanela(player, "mercado", string.format("comprar %d %d", tonumber(d.id), math.max(1, tonumber(d.qtd) or 1)))
		enviarJanela(player, OPCODE, "saldo", saldo(player))
	elseif acao == "vender" and tonumber(d.chave) then
		local qtd, preco = math.floor(tonumber(d.qtd) or 0), math.floor(tonumber(d.preco) or 0)
		if qtd < 1 or preco < 1 then
			erro(player, "Diga a quantidade e o preco de cada unidade.")
			return
		end
		comandoJanela(player, "mercado", string.format("vender #%d, %d, %d", tonumber(d.chave), qtd, preco))
		enviarJanela(player, OPCODE, "venda", paraVenda(player))
		enviarJanela(player, OPCODE, "saldo", saldo(player))
	elseif acao == "retirar" and tonumber(d.id) then
		comandoJanela(player, "mercado", "cancelar " .. tonumber(d.id))
		enviarJanela(player, OPCODE, "minhas", minhas(player))
	end
end
