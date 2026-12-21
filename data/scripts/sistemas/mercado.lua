--[[
	Market do Tibia atual (por comandos; a janela vem na etapa do cliente). Ofertas de venda no banco (tabela mercado_ot).
	Usa-se em zona de protecao (templo, depot).

	  !mercado <item>                       ofertas desse item, da mais barata
	  !mercado vender <item>, <qtd>, <preco> poe a venda (preco de cada um; taxa de 2%, no minimo 20 de ouro)
	  !mercado comprar <oferta> [qtd]       compra (paga com o ouro da mochila e do banco)
	  !mercado minhas                       suas ofertas
	  !mercado cancelar <oferta>            tira a oferta e devolve os itens
	O vendedor recebe no banco, mesmo desligado.
	Atencao: ainda nao da para escolher qual unidade do item sai da mochila; um item com imbuement ou tier pode ir junto.
]]

local TAXA = 0.02
local TAXA_MIN = 20
local LIMITE_OFERTAS = 20

local tabelaOk = false
local function tabela()
	if tabelaOk then return end
	db.query([[CREATE TABLE IF NOT EXISTS `mercado_ot` (
		`id` int NOT NULL AUTO_INCREMENT, `vendedor` int NOT NULL, `nome_vendedor` varchar(255) NOT NULL,
		`item` int NOT NULL, `quantidade` int NOT NULL, `preco` bigint NOT NULL, `criado` int NOT NULL,
		PRIMARY KEY (`id`), KEY (`item`), KEY (`vendedor`)) ENGINE=InnoDB DEFAULT CHARSET=utf8]])
	tabelaOk = true
end

local function zonaOk(player)
	local tile = Tile(player:getPosition())
	if not (tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)) then
		player:sendCancelMessage("Use o mercado numa zona de protecao (templo, depot).")
		return false
	end
	return true
end

local function itemPorNome(nome)
	nome = (nome or ""):gsub("^%s+", ""):gsub("%s+$", "")
	-- "#<id>": a janela do cliente manda o id (nomes repetidos nao confundem)
	local id = tonumber(nome:match("^#(%d+)$"))
	local t = id and ItemType(id) or ItemType(nome)
	if t and t:getId() ~= 0 and t:isPickupable() then
		return t
	end
end

local function pagarVendedor(guid, valor)
	local p = Player(guid)
	if p then
		p:setBankBalance(p:getBankBalance() + valor)
		p:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Mercado: voce vendeu itens e recebeu %d de ouro no banco.", valor))
	else
		db.query(string.format("UPDATE `players` SET `balance` = `balance` + %d WHERE `id` = %d", valor, guid))
	end
end

local function cobrar(player, valor)
	if player:getMoney() + player:getBankBalance() < valor then
		return false
	end
	local mochila = math.min(player:getMoney(), valor)
	player:removeMoney(mochila)
	if valor > mochila then
		player:setBankBalance(player:getBankBalance() - (valor - mochila))
	end
	return true
end

local function listar(player, t)
	tabela()
	local r = db.storeQuery(string.format("SELECT `id`, `nome_vendedor`, `quantidade`, `preco` FROM `mercado_ot` WHERE `item` = %d ORDER BY `preco` ASC, `id` ASC LIMIT 20", t:getId()))
	local linhas = {"Mercado - " .. t:getName() .. " (!mercado comprar <oferta> [qtd]):", ""}
	if r then
		repeat
			linhas[#linhas + 1] = string.format("Oferta %d: %d x %d de ouro cada - %s", result.getNumber(r, "id"), result.getNumber(r, "quantidade"),
				result.getNumber(r, "preco"), result.getString(r, "nome_vendedor"))
		until not result.next(r)
		result.free(r)
	else
		linhas[#linhas + 1] = "Nenhuma oferta."
	end
	player:showTextDialog(3502, table.concat(linhas, "\n")) -- icone fixo: item empilhavel aqui desencontra o protocolo 8.60
end

local function vender(player, resto)
	local nome, qtd, preco = resto:match("^(.-)%s*,%s*(%d+)%s*,%s*(%d+)%s*$")
	local t = itemPorNome(nome)
	qtd, preco = tonumber(qtd), tonumber(preco)
	if not t or not qtd or qtd < 1 or not preco or preco < 1 then
		player:sendCancelMessage("Use: !mercado vender <item>, <quantidade>, <preco de cada>")
		return
	end
	tabela()
	local r = db.storeQuery("SELECT COUNT(*) AS `n` FROM `mercado_ot` WHERE `vendedor` = " .. player:getGuid())
	local n = r and result.getNumber(r, "n") or 0
	if r then result.free(r) end
	if n >= LIMITE_OFERTAS then
		player:sendCancelMessage("Voce ja tem " .. LIMITE_OFERTAS .. " ofertas.")
		return
	end
	if player:getItemCount(t:getId()) < qtd then
		player:sendCancelMessage("Voce nao tem " .. qtd .. "x " .. t:getName() .. ".")
		return
	end
	local taxa = math.max(TAXA_MIN, math.floor(qtd * preco * TAXA))
	if not cobrar(player, taxa) then
		player:sendCancelMessage(string.format("A taxa do mercado e %d de ouro.", taxa))
		return
	end
	player:removeItem(t:getId(), qtd)
	db.query(string.format("INSERT INTO `mercado_ot` (`vendedor`, `nome_vendedor`, `item`, `quantidade`, `preco`, `criado`) VALUES (%d, %s, %d, %d, %d, %d)",
		player:getGuid(), db.escapeString(player:getName()), t:getId(), qtd, preco, os.time()))
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Mercado: %dx %s a venda por %d cada (taxa de %d).", qtd, t:getName(), preco, taxa))
end

local function comprar(player, id, qtd)
	tabela()
	local r = db.storeQuery("SELECT `vendedor`, `item`, `quantidade`, `preco` FROM `mercado_ot` WHERE `id` = " .. id)
	if not r then
		player:sendCancelMessage("Essa oferta nao existe mais.")
		return
	end
	local vendedor, item, tem, preco = result.getNumber(r, "vendedor"), result.getNumber(r, "item"), result.getNumber(r, "quantidade"), result.getNumber(r, "preco")
	result.free(r)
	if vendedor == player:getGuid() then
		player:sendCancelMessage("Essa oferta e sua: use !mercado cancelar " .. id)
		return
	end
	qtd = math.min(qtd or tem, tem)
	local total = qtd * preco
	local t = ItemType(item)
	if player:getFreeCapacity() < t:getWeight(qtd) then
		player:sendCancelMessage("Voce nao tem capacidade para " .. qtd .. "x " .. t:getName() .. ".")
		return
	end
	if not cobrar(player, total) then
		player:sendCancelMessage(string.format("Voce precisa de %d de ouro (na mochila ou no banco).", total))
		return
	end
	if qtd == tem then
		db.query("DELETE FROM `mercado_ot` WHERE `id` = " .. id)
	else
		db.query(string.format("UPDATE `mercado_ot` SET `quantidade` = `quantidade` - %d WHERE `id` = %d", qtd, id))
	end
	player:addItem(item, qtd)
	pagarVendedor(vendedor, total)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Mercado: voce comprou %dx %s por %d de ouro.", qtd, t:getName(), total))
end

local function minhas(player)
	tabela()
	local r = db.storeQuery("SELECT `id`, `item`, `quantidade`, `preco` FROM `mercado_ot` WHERE `vendedor` = " .. player:getGuid() .. " ORDER BY `id`")
	local linhas = {"Suas ofertas (!mercado cancelar <oferta>):", ""}
	if r then
		repeat
			linhas[#linhas + 1] = string.format("Oferta %d: %dx %s por %d cada", result.getNumber(r, "id"), result.getNumber(r, "quantidade"),
				ItemType(result.getNumber(r, "item")):getName(), result.getNumber(r, "preco"))
		until not result.next(r)
		result.free(r)
	else
		linhas[#linhas + 1] = "Nenhuma."
	end
	player:showTextDialog(3502, table.concat(linhas, "\n"))
end

local function cancelar(player, id)
	tabela()
	local r = db.storeQuery("SELECT `item`, `quantidade` FROM `mercado_ot` WHERE `id` = " .. id .. " AND `vendedor` = " .. player:getGuid())
	if not r then
		player:sendCancelMessage("Voce nao tem essa oferta.")
		return
	end
	local item, qtd = result.getNumber(r, "item"), result.getNumber(r, "quantidade")
	result.free(r)
	db.query("DELETE FROM `mercado_ot` WHERE `id` = " .. id)
	player:addItem(item, qtd)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Mercado: oferta %d cancelada, %dx %s devolvidos.", id, qtd, ItemType(item):getName()))
end

-- usado pela janela do cliente (janela_mercado.lua)
MERCADO_OT = {TAXA = TAXA, TAXA_MIN = TAXA_MIN, LIMITE_OFERTAS = LIMITE_OFERTAS, tabela = tabela}

local cmd = TalkAction("!mercado", "!market")
COMANDOS_OT.mercado = function(player, words, param)
	if not zonaOk(player) then
		return false
	end
	local acao, resto = param:match("^%s*(%S*)%s*(.-)%s*$")
	acao = (acao or ""):lower()
	if acao == "vender" then
		vender(player, resto)
	elseif acao == "comprar" then
		local id, qtd = resto:match("^(%d+)%s*(%d*)")
		if not id then
			player:sendCancelMessage("Use: !mercado comprar <oferta> [quantidade]")
		else
			comprar(player, tonumber(id), tonumber(qtd))
		end
	elseif acao == "minhas" then
		minhas(player)
	elseif acao == "cancelar" then
		local id = tonumber(resto:match("^(%d+)"))
		if id then cancelar(player, id) end
	elseif acao == "" then
		player:showTextDialog(3502, "Mercado:\n!mercado <item>\n!mercado vender <item>, <quantidade>, <preco de cada>\n!mercado comprar <oferta> [quantidade]\n!mercado minhas\n!mercado cancelar <oferta>")
	else
		local t = itemPorNome(param)
		if t then
			listar(player, t)
		else
			player:sendCancelMessage("Nao conheco o item '" .. param .. "'.")
		end
	end
	return false
end
cmd.onSay = COMANDOS_OT.mercado
cmd:separator(" ")
cmd:register()
