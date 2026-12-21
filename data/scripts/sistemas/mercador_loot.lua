--[[
	FolgaOt - Mercador de Loot em cada cidade
	Ao ligar, o servidor poe um "Mercador de Loot" perto do templo de cada cidade (num piso livre a 2-8 sqm do
	templo; nao precisa editar o mapa). O NPC compra de uma vez todo o loot que tem preco: data/npc/scripts/mercador_loot.lua (precos em data/lib/folgaot/precos_loot.lua).
	Para tirar uma cidade, ponha o nome dela em SEM_MERCADOR.
]]

local SEM_MERCADOR = {} -- nomes de cidades sem mercador (ex.: ["Rookgaard"] = true)

local function livre(pos, aceitaItens)
	local tile = Tile(pos)
	if not tile or not tile:getGround() or tile:getCreatureCount() > 0 then
		return false
	end
	if tile:hasFlag(TILESTATE_BLOCKSOLID) or tile:hasFlag(TILESTATE_FLOORCHANGE) or tile:hasFlag(TILESTATE_TELEPORT)
			or tile:hasFlag(TILESTATE_BLOCKPATH) or tile:hasFlag(TILESTATE_HOUSE) then
		return false
	end
	if tile:getItemCount() == 0 then
		return true -- so o chao: longe de escadas, portas e moveis
	end
	if not aceitaItens then
		return false
	end
	-- segunda tentativa: aceita bordas e enfeites que nao atrapalham (nada que se mova ou bloqueie)
	for _, item in ipairs(tile:getItems()) do
		local it = item:getType()
		if it:isMovable() or it:isDoor() or it:isContainer() then
			return false
		end
	end
	return true
end

local function lugarPerto(templo, aceitaItens)
	for raio = 2, 8 do
		for dy = -raio, raio do
			for dx = -raio, raio do
				if math.max(math.abs(dx), math.abs(dy)) == raio then
					local p = Position(templo.x + dx, templo.y + dy, templo.z)
					if livre(p, aceitaItens) then
						return p
					end
				end
			end
		end
	end
	return nil
end

FOLGAOT_MERCADORES = {} -- {cidade, pos} de cada mercador criado

local iniciar = GlobalEvent("FolgaOtMercadorLoot")
function iniciar.onStartup()
	local postos, faltou = 0, {}
	for _, town in ipairs(Game.getTowns()) do
		if not SEM_MERCADOR[town:getName()] then
			local templo = town:getTemplePosition()
			local p = lugarPerto(templo, false) or lugarPerto(templo, true)
			local npc = p and Game.createNpc("Mercador de Loot", p)
			if npc then
				npc:setMasterPos(p)
				FOLGAOT_MERCADORES[#FOLGAOT_MERCADORES + 1] = {cidade = town:getName(), pos = p}
				postos = postos + 1
			else
				faltou[#faltou + 1] = town:getName()
			end
		end
	end
	print(string.format(">> [Mercador de Loot] %d cidades%s", postos, #faltou > 0 and (" (sem lugar: " .. table.concat(faltou, ", ") .. ")") or ""))
	return true
end
iniciar:register()
