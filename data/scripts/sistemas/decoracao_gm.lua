--[[
	FolgaOt - decoracao da equipe fica fixa
	Todo item que alguem da equipe (GM, CM, god) poe no chao do mapa (arrastando, ou com /i quando nao cabe na mochila)
	vira decoracao fixa:
	  - recebe a marca DECORACAO_FIXA (action id); jogador comum nao consegue mover, pegar nem empurrar;
	  - fica salvo no banco (tabela folgaot_decoracoes) e volta ao mesmo lugar quando o servidor liga
	    (no TFS, item largado fora de casa some ao reiniciar; com a marca ele tambem escapa da limpeza do server save).
	A equipe continua mexendo: arrastar para outro lugar atualiza a posicao; pegar de volta para a mochila desfaz.
	Itens que ja vem no arquivo do mapa nao viram decoracao salva (o mapa ja os carrega).
	!decoracao: quantas decoracoes estao salvas (so equipe).
]]

DECORACAO_FIXA = 47611

local function ehEquipe(player)
	return player:getGroup():getAccess() or player:getAccountType() >= ACCOUNT_TYPE_GAMEMASTER
end

local function noMapa(pos)
	return pos and pos.x ~= CONTAINER_POSITION
end

local function apagar(pos, itemId)
	db.query(string.format("DELETE FROM `folgaot_decoracoes` WHERE `x` = %d AND `y` = %d AND `z` = %d AND `item` = %d LIMIT 1",
		pos.x, pos.y, pos.z, itemId))
end

local function guardar(pos, item)
	db.query(string.format("INSERT INTO `folgaot_decoracoes` (`x`, `y`, `z`, `item`, `tipo`) VALUES (%d, %d, %d, %d, %d)",
		pos.x, pos.y, pos.z, item:getId(), math.max(1, item:getSubType())))
end

-- item que a equipe criou direto no chao (/i de algo que nao cabe na mochila, como estatuas e moveis)
function folgaotFixarDecoracao(item)
	local pai = item and item:getParent()
	if not pai or not pai.isTile or not pai:isTile() then
		return false
	end
	if item:getActionId() == 0 then
		item:setActionId(DECORACAO_FIXA)
	end
	if item:getActionId() ~= DECORACAO_FIXA then
		return false
	end
	guardar(item:getPosition(), item)
	return true
end

-- jogador comum nao mexe na decoracao fixa
local bloquear = EventCallback
bloquear.onMoveItem = function(self, item, count, fromPosition, toPosition, fromCylinder, toCylinder)
	if item:getActionId() == DECORACAO_FIXA and not ehEquipe(self) then
		self:sendCancelMessage("Esta decoracao e fixa: so a equipe pode mexer nela.")
		return false
	end
	return true
end
bloquear:register(-10)

-- a equipe poe, move ou tira decoracoes
local registrar = EventCallback
registrar.onItemMoved = function(self, item, count, fromPosition, toPosition, fromCylinder, toCylinder)
	if not ehEquipe(self) then
		return
	end
	local eraFixa = item:getActionId() == DECORACAO_FIXA
	if eraFixa and noMapa(fromPosition) then
		apagar(fromPosition, item:getId())
	end
	if noMapa(toPosition) then
		-- itens do proprio mapa (vaso, cadeira...) nao viram decoracao salva: o mapa ja os carrega (senao duplicariam)
		if not eraFixa and item.isLoadedFromMap and item:isLoadedFromMap() then
			return
		end
		if item:getActionId() == 0 then
			item:setActionId(DECORACAO_FIXA)
		end
		if item:getActionId() == DECORACAO_FIXA then
			guardar(toPosition, item)
		end
	elseif eraFixa then
		-- voltou para a mochila da equipe: vira item comum de novo
		item:removeAttribute(ITEM_ATTRIBUTE_ACTIONID)
	end
end
registrar:register()

-- ao ligar, recoloca as decoracoes salvas
local iniciar = GlobalEvent("FolgaOtDecoracoes")
function iniciar.onStartup()
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_decoracoes` (
		`id` int unsigned NOT NULL AUTO_INCREMENT,
		`x` smallint unsigned NOT NULL, `y` smallint unsigned NOT NULL, `z` tinyint unsigned NOT NULL,
		`item` smallint unsigned NOT NULL, `tipo` smallint unsigned NOT NULL DEFAULT 1,
		PRIMARY KEY (`id`), KEY `pos` (`x`, `y`, `z`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8]])
	local postos = 0
	local r = db.storeQuery("SELECT `x`, `y`, `z`, `item`, `tipo` FROM `folgaot_decoracoes` ORDER BY `id`")
	if r then
		repeat
			local pos = Position(result.getNumber(r, "x"), result.getNumber(r, "y"), result.getNumber(r, "z"))
			local itemId, tipo = result.getNumber(r, "item"), result.getNumber(r, "tipo")
			local tile = Tile(pos)
			local ja = tile and tile:getItemById(itemId)
			if ja then
				-- a decoracao ja esta no mapa (era um item do proprio mapa): so garante a marca
				if ja:getActionId() == 0 then ja:setActionId(DECORACAO_FIXA) end
			elseif tile then
				local item = Game.createItem(itemId, tipo, pos)
				if item then
					item:setActionId(DECORACAO_FIXA)
					postos = postos + 1
				end
			end
		until not result.next(r)
		result.free(r)
	end
	print(string.format(">> Decoracoes da equipe: %d recolocadas.", postos))
	return true
end
iniciar:register()

local comando = TalkAction("!decoracao")
function comando.onSay(player, words, param)
	if not ehEquipe(player) then
		return true
	end
	local r = db.storeQuery("SELECT COUNT(*) AS `n` FROM `folgaot_decoracoes`")
	local n = r and result.getNumber(r, "n") or 0
	if r then result.free(r) end
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
		"[Decoracao] %d decoracoes fixas salvas. Tudo que voce poe no chao fica fixo e salvo; para desfazer, pegue de volta para a mochila.", n))
	return false
end
comando:separator(" ")
comando:register()
