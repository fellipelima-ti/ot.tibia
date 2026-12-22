--[[
	FolgaOt - Supply Stash do Tibia atual
	Deposito de suprimentos sem limite: guarda itens empilhaveis (pocoes, runas, produtos de criatura...), sem
	atributos especiais e sem moedas. Guardar ("Stow" no clique direito, ou "Guardar todos deste tipo") funciona de
	qualquer lugar; abrir e retirar, so em zona de protecao (no depot: o objeto do stash, item 28750, abre a janela).
	Janela oficial do cliente (modules/game_stash) pela ponte do mod cliente/mods/folgaot_stash, opcode 219.
	Comandos: !stash (o que tem guardado). Dados no KV do personagem (scoped "stash": "itens").
]]

local OPCODE = 219
local MOEDAS = {[3031] = true, [3035] = true, [3043] = true}
local POR_PILHA = 100

local function kv(player)
	return player:kv():scoped("stash")
end

local function ler(player)
	local t = kv(player):get("itens")
	if type(t) ~= "string" or t == "" then
		return {}
	end
	local ok, v = pcall(json.decode, t)
	return (ok and type(v) == "table") and v or {}
end

local function gravar(player, t)
	kv(player):set("itens", json.encode(t))
end

local function podeGuardar(item)
	if not item or not item:isItem() then
		return false
	end
	local it = item:getType()
	if not it:isStackable() or MOEDAS[item:getId()] or item:isContainer() then
		return false
	end
	if item:getActionId() > 0 or item:hasAttribute(ITEM_ATTRIBUTE_NAME) or item:hasAttribute(ITEM_ATTRIBUTE_DESCRIPTION)
			or item:hasAttribute(ITEM_ATTRIBUTE_TEXT) then
		return false
	end
	return true
end

local function naZonaSegura(player)
	local tile = Tile(player:getPosition())
	return tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)
end

function Player.getStashItemCount(self, itemId)
	return tonumber(ler(self)[tostring(itemId)]) or 0
end

-- quantos tipos de item ha no stash (a mensagem do piso do depot usa)
function Player.getStashCount(self)
	local n = 0
	for _, qtd in pairs(ler(self)) do
		if (tonumber(qtd) or 0) > 0 then n = n + 1 end
	end
	return n
end

local function listaJanela(player)
	local lista = {}
	for id, qtd in pairs(ler(player)) do
		qtd = tonumber(qtd) or 0
		if qtd > 0 then
			lista[#lista + 1] = {tonumber(id), qtd}
		end
	end
	table.sort(lista, function(a, b) return a[1] < b[1] end)
	return lista
end

local function enviarLista(player)
	enviarJanela(player, OPCODE, "lista", {itens = listaJanela(player)})
end

function Player.openStash(self)
	if not naZonaSegura(self) then
		self:sendCancelMessage("O Supply Stash so abre em zona de protecao (depot, templo, casa).")
		return false
	end
	enviarLista(self)
	return true
end

-- guarda um item (ou parte da pilha); devolve quantos guardou
local function guardarItem(player, item, qtd)
	if not podeGuardar(item) then
		return 0
	end
	qtd = math.min(math.max(1, tonumber(qtd) or item:getCount()), item:getCount())
	local id = item:getId()
	if not item:remove(qtd) then
		return 0
	end
	local t = ler(player)
	t[tostring(id)] = (tonumber(t[tostring(id)]) or 0) + qtd
	gravar(player, t)
	return qtd
end

-- acha o item pela posicao que o cliente manda (inventario, container aberto ou chao ao lado)
local function acharItem(player, pos, itemId, stack)
	if type(pos) ~= "table" then
		return nil
	end
	local x, y, z = tonumber(pos.x) or 0, tonumber(pos.y) or 0, tonumber(pos.z) or 0
	local item
	if x == 0xFFFF then
		if bit.band(y, 0x40) ~= 0 then
			local container = player:getContainerById(y - 0x40)
			item = container and container:getItem(z)
		else
			item = player:getSlotItem(y)
		end
	else
		local p = Position(x, y, z)
		if p:getDistance(player:getPosition()) > 1 or p.z ~= player:getPosition().z then
			return nil
		end
		local tile = Tile(p)
		item = tile and tile:getThing(tonumber(stack) or 0)
		item = item and item:isItem() and item or nil
	end
	if item and itemId and item:getId() ~= tonumber(itemId) then
		return nil
	end
	return item
end

-- todos os itens que o jogador carrega (inventario e mochilas, menos a LootFOC se pedido)
local function itensDoJogador(player, filtro)
	local achados = {}
	local function varrer(container, prof)
		if prof > 6 then return end
		for i = container:getSize() - 1, 0, -1 do
			local it = container:getItem(i)
			if it then
				if it:isContainer() then
					varrer(it, prof + 1)
				elseif filtro(it) then
					achados[#achados + 1] = it
				end
			end
		end
	end
	for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
		local it = player:getSlotItem(slot)
		if it then
			if it:isContainer() then varrer(it, 1) elseif filtro(it) then achados[#achados + 1] = it end
		end
	end
	return achados
end

local function guardar(player, d)
	local tipo = tonumber(d.tipo) or 0
	local item = acharItem(player, d.pos, d.id, d.stack)
	local total = 0
	if tipo == 2 then
		-- todos os itens deste tipo que o jogador carrega
		local id = tonumber(d.id) or (item and item:getId())
		for _, it in ipairs(itensDoJogador(player, function(i) return i:getId() == id end)) do
			total = total + guardarItem(player, it, it:getCount())
		end
	elseif tipo == 1 then
		-- o conteudo de um container
		if item and item:isContainer() then
			local lista = {}
			local function varrer(c, prof)
				if prof > 6 then return end
				for i = c:getSize() - 1, 0, -1 do
					local it = c:getItem(i)
					if it then
						if it:isContainer() then varrer(it, prof + 1) elseif podeGuardar(it) then lista[#lista + 1] = it end
					end
				end
			end
			varrer(item, 0)
			for _, it in ipairs(lista) do
				total = total + guardarItem(player, it, it:getCount())
			end
		end
	else
		total = guardarItem(player, item, d.qtd)
	end
	if total > 0 then
		player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Supply Stash] %d item(ns) guardado(s).", total))
	else
		player:sendCancelMessage("Esse item nao vai para o Supply Stash (so itens empilhaveis comuns, sem moedas).")
	end
	if naZonaSegura(player) then
		enviarLista(player)
	end
end

local function retirar(player, d)
	if not naZonaSegura(player) then
		player:sendCancelMessage("Retirar do Supply Stash so em zona de protecao (depot, templo, casa).")
		return
	end
	local id = tonumber(d.id) or 0
	local t = ler(player)
	local tem = tonumber(t[tostring(id)]) or 0
	local qtd = math.min(math.max(0, math.floor(tonumber(d.qtd) or 0)), tem)
	if qtd <= 0 then
		return
	end
	local entregue = 0
	while entregue < qtd do
		local n = math.min(POR_PILHA, qtd - entregue)
		local novo = Game.createItem(id, n)
		if not novo then break end
		if player:addItemEx(novo, false) ~= RETURNVALUE_NOERROR then
			novo:remove()
			player:sendCancelMessage("Sem espaco ou capacidade para retirar o resto.")
			break
		end
		entregue = entregue + n
	end
	if entregue > 0 then
		t[tostring(id)] = tem - entregue
		if t[tostring(id)] <= 0 then t[tostring(id)] = nil end
		gravar(player, t)
		player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Supply Stash] Retirado: %d %s.", entregue, ItemType(id):getName()))
	end
	enviarLista(player)
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	if acao == "abrir" then
		player:openStash()
	elseif acao == "guardar" then
		guardar(player, d)
	elseif acao == "retirar" then
		retirar(player, d)
	end
end

local cmd = TalkAction("!stash")
function cmd.onSay(player, words, param)
	local lista = listaJanela(player)
	if #lista == 0 then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "[Supply Stash] Vazio. Clique direito num item empilhavel e escolha 'Guardar no Supply Stash'.")
		return false
	end
	local partes = {}
	for _, e in ipairs(lista) do
		partes[#partes + 1] = e[2] .. " " .. ItemType(e[1]):getName()
	end
	player:showTextDialog(28750, "Supply Stash\n\n" .. table.concat(partes, "\n") .. "\n\nAbra a janela no depot (objeto do stash) ou no botao Supply Stash, em zona de protecao.")
	return false
end
cmd:register()
