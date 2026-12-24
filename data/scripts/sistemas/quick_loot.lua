--[[
	FolgaOt - Quick Loot oficial do cliente (modules/game_quickloot) ligada ao servidor 8.60 (opcode 223,
	cliente/mods/folgaot_janelas). As listas da janela sao as mesmas do autoloot (vip_lootfoc.lua):
	  - "Accepted Loot List": pega so os itens da lista (a lista do !autoloot add);
	  - "Skipped Loot List": pega tudo menos os itens da lista.
	Pegar o loot na mao, como no Tibia, vale para todo mundo:
	  - botao direito no corpo > "Loot corpse" (ao lado do corpo);
	  - Alt+Q: todos os corpos em volta.
	O autoloot automatico (sem clicar) continua sendo do VIP. Os itens vao para a LootFOC (ou a mochila); o gold vai
	para o banco se o "!autoloot gold" estiver ligado, senao para a mochila.
]]

local OPCODE = 223
local ultimo = {}

local function podeAbrir(player, corpo)
	local dono = corpo:getCorpseOwner()
	if not dono or dono == 0 or dono == player:getId() then
		return true
	end
	local party = player:getParty()
	local outro = Player(dono)
	if party and outro then
		local p2 = outro:getParty()
		return p2 ~= nil and p2:getLeader():getId() == party:getLeader():getId()
	end
	return false
end

local function corposEm(pos)
	local tile = Tile(pos)
	local lista = {}
	if not tile then
		return lista
	end
	for _, item in ipairs(tile:getItems() or {}) do
		if item:isContainer() and (item:getCorpseOwner() ~= 0 or ItemType(item:getId()):isCorpse()) then
			lista[#lista + 1] = item
		end
	end
	return lista
end

local function lootar(player, corpos)
	local A = AUTOLOOT_OT
	if not A then
		return
	end
	local querGold = A.goldLigado(player)
	local quer = A.filtro(player)
	local querComMoedas = function(id)
		return quer(id) or (not querGold and A.moedas[id] == true)
	end
	local pegos, negados = 0, 0
	for _, corpo in ipairs(corpos) do
		if podeAbrir(player, corpo) then
			pegos = pegos + A.coletar(player, corpo, querComMoedas, querGold, "Quick Loot")
		else
			negados = negados + 1
		end
	end
	if pegos == 0 then
		player:sendCancelMessage(negados > 0 and "Voce ainda nao pode pegar o loot deste corpo." or "Nada para pegar.")
	end
end

local function enviarListas(player)
	local A = AUTOLOOT_OT
	if not A then
		return
	end
	enviarJanela(player, OPCODE, "listas", {modo = A.modo(player), aceitos = A.lista(player), pulados = A.listaPulados(player),
		vip = A.podeUsar(player) and 1 or 0, max = A.maxItens})
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	d = d or {}
	if acao == "listas" then
		enviarListas(player)
	elseif acao == "filtro" then
		local n = AUTOLOOT_OT.gravar(player, tonumber(d.filtro) == 1 and "aceitar" or "pular", d.ids or {})
		if #(d.ids or {}) > n then
			player:sendCancelMessage(string.format("A lista guarda ate %d itens.", AUTOLOOT_OT.maxItens))
		end
	elseif acao == "lootar" or acao == "perto" then
		local agora = os.mtime()
		if agora - (ultimo[player:getId()] or 0) < 300 then
			return
		end
		ultimo[player:getId()] = agora
		local pp = player:getPosition()
		local corpos = {}
		if acao == "lootar" then
			local pos = Position(tonumber(d.x) or 0, tonumber(d.y) or 0, tonumber(d.z) or 0)
			if pos.z ~= pp.z or math.max(math.abs(pos.x - pp.x), math.abs(pos.y - pp.y)) > 1 then
				player:sendCancelMessage("Chegue perto do corpo.")
				return
			end
			corpos = corposEm(pos)
		else
			for dx = -1, 1 do
				for dy = -1, 1 do
					for _, c in ipairs(corposEm(Position(pp.x + dx, pp.y + dy, pp.z))) do
						corpos[#corpos + 1] = c
					end
				end
			end
		end
		if #corpos == 0 then
			player:sendCancelMessage("Nao ha corpo para pegar o loot.")
			return
		end
		lootar(player, corpos)
	end
end
