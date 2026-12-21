--[[
	FolgaOt - kits de casa da Store de FOC (decoracoes, moveis, upgrades, casks/kegs e camas), como no FolgaOt antigo

	A compra vem num decoration kit (atributo "kit" = id do movel) na mochila. Usando o kit dentro da sua casa,
	o movel e montado no piso para onde o personagem esta olhando. !embrulhar (olhando para um movel montado por kit)
	guarda de novo no kit. So o dono da casa ou quem pode editar a lista de convidados monta e embrulha.
	Camas: o kit monta as 2 metades (a 2a na direcao da cama). Casks e kegs: as cargas ficam no item (charges, o mesmo
	do script do Canary que enche os frascos) e voltam para o kit ao embrulhar.
	A lista e os precos ficam em data/scripts/lib/store_casa.lua.
]]

local KIT = 23398 -- decoration kit

-- extra: {cargas = n} para cask/keg, {par = id da 2a metade, dir = "south"...} para cama
function folgaotCriarKit(id, nome, extra)
	local kit = Game.createItem(KIT, 1)
	if not kit then
		return nil
	end
	extra = extra or {}
	kit:setCustomAttribute("kit", id)
	if extra.cargas then kit:setCustomAttribute("kitcargas", extra.cargas) end
	if extra.par then
		kit:setCustomAttribute("kitpar", extra.par)
		kit:setCustomAttribute("kitdir", extra.dir or "south")
	end
	kit:setAttribute(ITEM_ATTRIBUTE_NAME, "kit: " .. nome:lower())
	kit:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, "Use dentro da sua casa, olhando para um piso livre, para montar. Depois, !embrulhar guarda de novo." ..
		(extra.cargas and string.format(" Cargas: %d.", extra.cargas) or ""))
	return kit
end

local DIRS = {north = {0, -1}, south = {0, 1}, east = {1, 0}, west = {-1, 0}}

-- o servidor nao deixa tirar por script um item fixo (cama, cask, caixa de correio...): vira uma moeda e sai
local function tirar(it)
	if it:remove() then
		return true
	end
	it:transform(ITEM_GOLD_COIN)
	return it:remove()
end

local function frente(player)
	local p = player:getPosition()
	local d = player:getDirection()
	if d == DIRECTION_NORTH then p.y = p.y - 1
	elseif d == DIRECTION_SOUTH then p.y = p.y + 1
	elseif d == DIRECTION_EAST then p.x = p.x + 1
	else p.x = p.x - 1 end
	return p
end

local function podeNaCasa(player, tile)
	local casa = tile and tile:getHouse()
	if not casa then
		return false, "Isso so pode ser feito dentro da sua casa."
	end
	if player:getGroup():getAccess() or casa:getOwnerGuid() == player:getGuid() or casa:canEditAccessList(GUEST_LIST, player) then
		return true
	end
	return false, "Voce nao tem acesso a esta casa."
end

local function livre(t)
	return t and not t:getTopCreature() and not t:hasFlag(TILESTATE_BLOCKSOLID) and not t:hasFlag(TILESTATE_FLOORCHANGE) and t:getItemCount() <= 3
end

local usarKit = Action()
function usarKit.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local id = tonumber(item:getCustomAttribute("kit"))
	if not id then
		return false
	end
	local pos = frente(player)
	local tile = Tile(pos)
	local ok, motivo = podeNaCasa(player, tile)
	if not ok then
		player:sendCancelMessage(motivo)
		return true
	end
	if not livre(tile) then
		player:sendCancelMessage("Olhe para um piso livre da casa para montar.")
		return true
	end
	local par = tonumber(item:getCustomAttribute("kitpar"))
	local dir = tostring(item:getCustomAttribute("kitdir") or "south")
	local pos2
	if par then
		local d = DIRS[dir] or DIRS.south
		pos2 = Position(pos.x + d[1], pos.y + d[2], pos.z)
		local t2 = Tile(pos2)
		if not livre(t2) or t2:getHouse() ~= tile:getHouse() then
			player:sendCancelMessage("A cama precisa de 2 pisos livres da casa (o da frente e o seguinte).")
			return true
		end
	end
	local movel = Game.createItem(id, 1, pos)
	if not movel then
		player:sendCancelMessage("Nao deu para montar aqui.")
		return true
	end
	local nome = item:getName():gsub("^kit: ", "")
	local function marcar(m)
		m:setCustomAttribute("kit", id)
		m:setCustomAttribute("kitnome", nome)
	end
	marcar(movel)
	local cargas = tonumber(item:getCustomAttribute("kitcargas"))
	if cargas then
		movel:setAttribute(ITEM_ATTRIBUTE_CHARGES, cargas)
	end
	if par then
		local m2 = Game.createItem(par, 1, pos2)
		if m2 then
			marcar(m2)
			movel:setCustomAttribute("kitpar", par)
			movel:setCustomAttribute("kitdir", dir)
			m2:setCustomAttribute("kitcabeca", 1)
		end
	end
	item:remove(1)
	pos:sendMagicEffect(CONST_ME_POFF)
	return true
end
usarKit:id(KIT)
usarKit:register()

local embrulhar = TalkAction("!embrulhar")
function embrulhar.onSay(player, words, param)
	local pos = frente(player)
	local tile = Tile(pos)
	local ok, motivo = podeNaCasa(player, tile)
	if not ok then
		player:sendCancelMessage(motivo)
		return false
	end
	for _, it in ipairs(tile and tile:getItems() or {}) do
		local id = tonumber(it:getCustomAttribute("kit"))
		if id then
			-- cama: acha as 2 metades (a da frente pode ser qualquer uma delas)
			local cabeca, pe = it, nil
			if it:getCustomAttribute("kitcabeca") then
				for _, d in pairs(DIRS) do
					local t2 = Tile(Position(pos.x + d[1], pos.y + d[2], pos.z))
					for _, it2 in ipairs(t2 and t2:getItems() or {}) do
						if tonumber(it2:getCustomAttribute("kit")) == id and it2:getCustomAttribute("kitpar") then
							cabeca, pe = it2, it
						end
					end
				end
			end
			local par = tonumber(cabeca:getCustomAttribute("kitpar"))
			if par and not pe then
				local d = DIRS[tostring(cabeca:getCustomAttribute("kitdir") or "south")] or DIRS.south
				local cp = cabeca:getPosition()
				local t2 = Tile(Position(cp.x + d[1], cp.y + d[2], cp.z))
				pe = t2 and t2:getItemById(par)
			end
			local cargas = cabeca:getAttribute(ITEM_ATTRIBUTE_CHARGES)
			local extra = {cargas = (cargas and cargas > 0) and cargas or nil, par = par, dir = cabeca:getCustomAttribute("kitdir")}
			local kit = folgaotCriarKit(id, tostring(cabeca:getCustomAttribute("kitnome") or cabeca:getName()), extra)
			if kit and player:addItemEx(kit) == RETURNVALUE_NOERROR then
				tirar(cabeca)
				if pe then tirar(pe) end
				pos:sendMagicEffect(CONST_ME_POFF)
				player:sendTextMessage(MESSAGE_INFO_DESCR, "Movel guardado no kit (na sua mochila).")
			else
				if kit then kit:remove() end
				player:sendCancelMessage("Voce nao tem espaco na mochila.")
			end
			return false
		end
	end
	player:sendCancelMessage("Olhe para um movel montado com kit da Store.")
	return false
end
embrulhar:register()
