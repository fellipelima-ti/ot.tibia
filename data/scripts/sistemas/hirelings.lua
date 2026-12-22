--[[
	FolgaOt - Hirelings (ajudantes da casa) do Tibia atual
	Compre a lampada (hireling lamp, item 29432) na Store de FOC e use dentro da sua casa: o ajudante aparece no piso
	livre em frente (ou embaixo de voce). Ele e banqueiro, vende suprimentos e pratos, e compra loot (NPC "Hireling":
	data/npc/scripts/hireling.lua). Ate 2 ajudantes por casa. Volta sozinho quando o servidor liga.
	  !hireling              lista os seus ajudantes
	  !hireling recolher     guarda o ajudante ao seu lado de volta na lampada
	  !hireling roupa <nome> troca a roupa (cidadao, banqueiro, cozinheiro, mordomo, comerciante, servo, dragao, hydra,
	                         bonelord, ferumbras)
	Se a casa trocar de dono, o ajudante nao aparece mais e a lampada vai para o depot do antigo dono no login.
	Pratos do cozinheiro: os gourmet dishes do Canary (data/scripts/canary/base/actions/items/hireling_foods.lua):
	+7 shielding, +7 distance, +3 magic level, +3 melee, haste, cura e mana, por 1 hora (um a cada 10 min).
	Dados: tabela folgaot_hirelings (criada ao ligar).
]]

local LAMPADA = 29432
local POR_CASA = 2
local ROUPAS = {
	cidadao = {1107, 1108}, banqueiro = {1109, 1110}, comerciante = {1111, 1112}, cozinheiro = {1113, 1114},
	mordomo = {1115, 1116}, servo = {1117, 1118}, bonelord = {1123, 1124}, dragao = {1125, 1126}, hydra = {1129, 1130},
	ferumbras = {1131, 1132},
}

local criados = {} -- [id da linha] = id do npc

local function instalar()
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_hirelings` (
		`id` int NOT NULL AUTO_INCREMENT, `player_id` int NOT NULL, `house_id` int NOT NULL,
		`x` int NOT NULL, `y` int NOT NULL, `z` int NOT NULL, `roupa` varchar(20) NOT NULL DEFAULT 'cidadao',
		`sexo` tinyint NOT NULL DEFAULT 1, PRIMARY KEY (`id`), KEY `player_id` (`player_id`)) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8]])
end

local function lookDe(roupa, sexo)
	local r = ROUPAS[roupa] or ROUPAS.cidadao
	return sexo == 2 and r[1] or r[2]
end

local function criar(linha)
	local npc = Game.createNpc("Hireling", Position(linha.x, linha.y, linha.z), false, true)
	if not npc then
		return nil
	end
	npc:setMasterPos(Position(linha.x, linha.y, linha.z))
	npc:setOutfit({lookType = lookDe(linha.roupa, linha.sexo), lookHead = 0, lookBody = 0, lookLegs = 0, lookFeet = 0})
	criados[linha.id] = npc:getId()
	return npc
end

local function linhas(where)
	local lista = {}
	local r = db.storeQuery("SELECT * FROM `folgaot_hirelings`" .. (where and (" WHERE " .. where) or ""))
	if r then
		repeat
			lista[#lista + 1] = {id = result.getNumber(r, "id"), player_id = result.getNumber(r, "player_id"),
				house_id = result.getNumber(r, "house_id"), x = result.getNumber(r, "x"), y = result.getNumber(r, "y"),
				z = result.getNumber(r, "z"), roupa = result.getString(r, "roupa"), sexo = result.getNumber(r, "sexo")}
		until not result.next(r)
		result.free(r)
	end
	return lista
end

local function donoDaCasa(houseId)
	local casa = House(houseId)
	return casa and casa:getOwnerGuid() or 0
end

local iniciar = GlobalEvent("FolgaOtHirelings")
function iniciar.onStartup()
	instalar()
	local n = 0
	for _, l in ipairs(linhas()) do
		if donoDaCasa(l.house_id) == l.player_id and criar(l) then
			n = n + 1
		end
	end
	print(string.format(">> [Hirelings] %d ajudante(s) nas casas", n))
	return true
end
iniciar:register()

-- a lampada: usada dentro da propria casa
local lampada = Action()
function lampada.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local pos = player:getPosition()
	local frente = Position(pos.x, pos.y, pos.z)
	frente:getNextPosition(player:getDirection())
	local function piso(p)
		local t = Tile(p)
		if not t or not t:getHouse() or t:getCreatureCount() > 0 or t:hasFlag(TILESTATE_BLOCKSOLID) or t:hasFlag(TILESTATE_BLOCKPATH) then
			return nil
		end
		return t
	end
	local tile = piso(frente)
	local onde = frente
	if not tile then
		tile = Tile(pos)
		onde = pos
		if not tile or not tile:getHouse() then
			player:sendCancelMessage("Use a lampada dentro da sua casa, olhando para um piso livre.")
			return true
		end
	end
	local casa = tile:getHouse()
	if casa:getOwnerGuid() ~= player:getGuid() then
		player:sendCancelMessage("So o dono da casa pode chamar um ajudante aqui.")
		return true
	end
	if #linhas("`house_id` = " .. casa:getId()) >= POR_CASA then
		player:sendCancelMessage(string.format("Essa casa ja tem %d ajudantes.", POR_CASA))
		return true
	end
	if onde == pos then
		player:sendCancelMessage("Olhe para um piso livre da casa para o ajudante aparecer.")
		return true
	end
	local sexo = player:getSex() == PLAYERSEX_FEMALE and 2 or 1
	db.query(string.format("INSERT INTO `folgaot_hirelings` (`player_id`, `house_id`, `x`, `y`, `z`, `roupa`, `sexo`) VALUES (%d, %d, %d, %d, %d, 'cidadao', %d)",
		player:getGuid(), casa:getId(), onde.x, onde.y, onde.z, sexo))
	local l = linhas(string.format("`player_id` = %d ORDER BY `id` DESC LIMIT 1", player:getGuid()))[1]
	if not l or not criar(l) then
		player:sendCancelMessage("Nao foi possivel chamar o ajudante. Avise um GM.")
		return true
	end
	item:remove(1)
	onde:sendMagicEffect(CONST_ME_TELEPORT)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Seu ajudante chegou! Diga 'hi' para ele: banco, suprimentos, pratos e compra de loot. !hireling para ver os comandos.")
	return true
end
lampada:id(LAMPADA)
lampada:register()

local function ajudantePerto(player)
	local pos = player:getPosition()
	for _, l in ipairs(linhas("`player_id` = " .. player:getGuid())) do
		if l.z == pos.z and math.max(math.abs(l.x - pos.x), math.abs(l.y - pos.y)) <= 1 then
			return l
		end
	end
	return nil
end

local cmd = TalkAction("!hireling")
function cmd.onSay(player, words, param)
	local a, b = param:lower():match("^%s*(%S*)%s*(.-)%s*$")
	if a == "recolher" then
		local l = ajudantePerto(player)
		if not l then
			player:sendCancelMessage("Fique ao lado do seu ajudante.")
			return false
		end
		local npc = criados[l.id] and Npc(criados[l.id])
		if npc then
			npc:getPosition():sendMagicEffect(CONST_ME_POFF)
			npc:remove()
		end
		criados[l.id] = nil
		db.query("DELETE FROM `folgaot_hirelings` WHERE `id` = " .. l.id)
		player:addItem(LAMPADA, 1)
		player:sendTextMessage(MESSAGE_INFO_DESCR, "O ajudante voltou para a lampada. Use a lampada na casa para chama-lo de novo.")
	elseif a == "roupa" then
		local l = ajudantePerto(player)
		if not l or not ROUPAS[b] then
			local nomes = {}
			for k in pairs(ROUPAS) do nomes[#nomes + 1] = k end
			table.sort(nomes)
			player:sendCancelMessage("Fique ao lado do seu ajudante e escolha: " .. table.concat(nomes, ", ") .. ".")
			return false
		end
		db.query(string.format("UPDATE `folgaot_hirelings` SET `roupa` = %s WHERE `id` = %d", db.escapeString(b), l.id))
		local npc = criados[l.id] and Npc(criados[l.id])
		if npc then
			npc:setOutfit({lookType = lookDe(b, l.sexo), lookHead = 0, lookBody = 0, lookLegs = 0, lookFeet = 0})
			npc:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		end
	else
		local lista = linhas("`player_id` = " .. player:getGuid())
		local t = {}
		for _, l in ipairs(lista) do
			t[#t + 1] = string.format("%d, %d, %d (%s)", l.x, l.y, l.z, l.roupa)
		end
		player:sendTextMessage(MESSAGE_INFO_DESCR, "[Hireling] " .. (#t > 0 and ("Seus ajudantes: " .. table.concat(t, "; ") .. ".") or "Voce nao tem ajudantes.") ..
			" Compre a lampada na Store e use na sua casa. !hireling recolher | !hireling roupa <nome>.")
	end
	return false
end
cmd:separator(" ")
cmd:register()

-- casa que trocou de dono: a lampada volta para o depot do antigo dono
local login = CreatureEvent("FolgaOtHirelingsLogin")
function login.onLogin(player)
	for _, l in ipairs(linhas("`player_id` = " .. player:getGuid())) do
		if donoDaCasa(l.house_id) ~= player:getGuid() then
			db.query("DELETE FROM `folgaot_hirelings` WHERE `id` = " .. l.id)
			local npc = criados[l.id] and Npc(criados[l.id])
			if npc then npc:remove() end
			criados[l.id] = nil
			local town = player:getTown()
			local depot = town and player:getDepotChest(town:getId(), true)
			local lamp = Game.createItem(LAMPADA, 1)
			if depot and lamp and depot:addItemEx(lamp, INDEX_WHEREEVER, FLAG_NOLIMIT) == RETURNVALUE_NOERROR then
				player:sendTextMessage(MESSAGE_INFO_DESCR, "[Hireling] Voce nao e mais dono daquela casa: a lampada do ajudante foi para o seu depot.")
			end
		end
	end
	return true
end
login:register()
