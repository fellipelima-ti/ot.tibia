--[[
	FolgaOt - mais janelas oficiais do Tibia 2025 ligadas ao servidor 8.60 (mod folgaot_janelas_extras do cliente)

	226 Imbuement Tracker: itens equipados com os imbuements (icone, tempo que falta, pausado em zona de protecao).
	    Cliente manda "ligar"/"desligar" (botao da janela); ligado, recebe a lista a cada 10 s.
	227 Unjustified Points: mortes injustificadas do personagem nas ultimas 24 h, 7 e 30 dias e o tempo de skull.
	228 Inspect: "Inspect" no menu do botao direito de um item (chao, mochila ou equipado) ou de um jogador (os
	    equipamentos dele), com ataque, defesa, armadura, peso, level, vocacao e imbuements.
]]

if not FOLGAOT_IMBUEMENT_ICONES then
	dofile("data/lib/folgaot/imbuements_icones.lua")
end

local OP_IMBU, OP_FRAGS, OP_INSPECT = 226, 227, 228
local SLOTS_RASTREADOS = {CONST_SLOT_HEAD, CONST_SLOT_BACKPACK, CONST_SLOT_ARMOR, CONST_SLOT_RIGHT, CONST_SLOT_LEFT, CONST_SLOT_FEET}
local rastreando = {} -- id da criatura -> true

-- ------------------------------------------------------------------------------------------ Imbuement Tracker

local function imbuementsDoItem(player, item)
	local D = IMBUEMENTS_OT
	local R = IMBUIR_OT
	if not D or not R or not item then return nil end
	local ac = R.itemAceita(item)
	if not ac then return nil end
	local tile = Tile(player:getPosition())
	local pausado = tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)
	local slots = {}
	for n = 1, ac.espacos do
		local i, t = R.lerEspaco(item, n)
		local tipo = i and D.tipos[i]
		if tipo and t and t > 0 then
			slots[#slots + 1] = {id = n - 1, nome = D.bases[tipo.base].nome .. " " .. tipo.nome,
				icone = FOLGAOT_IMBUEMENT_ICONES[tipo.nome .. "|" .. tipo.base] or 0, segundos = t, estado = pausado and 0 or 1}
		end
	end
	return {total = ac.espacos, slots = slots}
end

local function enviarImbuements(player)
	local itens = {}
	for _, slot in ipairs(SLOTS_RASTREADOS) do
		local item = player:getSlotItem(slot)
		if item then
			local im = imbuementsDoItem(player, item) or {total = 0, slots = {}}
			itens[#itens + 1] = {slot = slot, id = item:getId(), total = im.total, slots = im.slots}
		end
	end
	enviarJanela(player, OP_IMBU, "lista", {itens = itens})
end

JANELAS_OT[OP_IMBU] = function(player, acao)
	if acao == "ligar" then
		rastreando[player:getId()] = true
		enviarImbuements(player)
	elseif acao == "desligar" then
		rastreando[player:getId()] = nil
	end
end

local relogio = GlobalEvent("FolgaOtImbuementTracker")
function relogio.onThink(interval)
	for cid in pairs(rastreando) do
		local player = Player(cid)
		if player then
			enviarImbuements(player)
		else
			rastreando[cid] = nil
		end
	end
	return true
end
relogio:interval(10000)
relogio:register()

-- ------------------------------------------------------------------------------------------ Unjustified Points

local function contarMortes(nome, segundos)
	local r = db.storeQuery(string.format("SELECT COUNT(*) AS `n` FROM `player_deaths` WHERE `unjustified` = 1 AND `killed_by` = %s AND `time` >= %d",
		db.escapeString(nome), os.time() - segundos))
	if not r then return 0 end
	local n = result.getNumber(r, "n")
	result.free(r)
	return n
end

JANELAS_OT[OP_FRAGS] = function(player, acao)
	if acao ~= "pedir" then return end
	local nome = player:getName()
	enviarJanela(player, OP_FRAGS, "pontos", {
		dia = contarMortes(nome, 86400), semana = contarMortes(nome, 7 * 86400), mes = contarMortes(nome, 30 * 86400),
		skull = math.max(0, player:getSkullTime()), abertas = 0,
	})
end

-- ------------------------------------------------------------------------------------------ Inspect

local function descricoes(item)
	local t = item:getType()
	local lista = {}
	local function add(rotulo, valor)
		if valor ~= nil and valor ~= "" and valor ~= 0 then
			lista[#lista + 1] = {detail = rotulo, description = tostring(valor)}
		end
	end
	local atq = t:getAttack()
	if atq > 0 then
		local el = t:getElementDamage()
		add("Ataque", el > 0 and string.format("%d fisico + %d elemental", atq, el) or atq)
	end
	local def, extra = t:getDefense(), t:getExtraDefense()
	if def > 0 then add("Defesa", extra ~= 0 and string.format("%d %+d", def, extra) or def) end
	add("Armadura", t:getArmor())
	if t:getShootRange() > 1 then add("Alcance", t:getShootRange()) end
	if t:getHitChance() ~= 0 then add("Chance de acerto", string.format("%+d%%", t:getHitChance())) end
	add("Level minimo", t:getMinReqLevel())
	local voc = t:getVocationString()
	if voc and voc ~= "" then add("Vocacao", voc) end
	local peso = item:getWeight()
	if peso > 0 then add("Peso", string.format("%.2f oz", peso / 100)) end
	local im = IMBUIR_OT and IMBUIR_OT.itemAceita(item)
	if im then
		local nomes = {}
		local D = IMBUEMENTS_OT
		for n = 1, im.espacos do
			local i, s = IMBUIR_OT.lerEspaco(item, n)
			local tipo = i and D.tipos[i]
			nomes[#nomes + 1] = (tipo and s and s > 0) and string.format("%s %s (%dh%02d)", D.bases[tipo.base].nome, tipo.nome,
				math.floor(s / 3600), math.floor(s % 3600 / 60)) or "vazio"
		end
		add("Imbuements", table.concat(nomes, ", "))
	end
	local desc = item:getDescription(0)
	if desc and desc ~= "" then
		add("Descricao", desc:gsub("^You see ", ""))
	end
	return lista
end

local function itemNaPosicao(player, pos)
	if type(pos) ~= "table" then return nil end
	local x, y, z = tonumber(pos.x) or 0, tonumber(pos.y) or 0, tonumber(pos.z) or 0
	if x == 0xFFFF then
		if y < 64 then
			return player:getSlotItem(y)
		end
		local cont = player:getContainerById(y - 64)
		return cont and cont:getItem(z)
	end
	local p = Position(x, y, z)
	local meu = player:getPosition()
	if p.z ~= meu.z or math.abs(p.x - meu.x) > 7 or math.abs(p.y - meu.y) > 5 then return nil end
	local tile = Tile(p)
	return tile and tile:getTopDownItem()
end

local function inspecionarItem(player, item)
	enviarJanela(player, OP_INSPECT, "item", {id = item:getId(), nome = item:getName() ~= "" and item:getName() or item:getType():getName(),
		descricoes = descricoes(item)})
end

local function inspecionarJogador(player, alvo)
	local itens = {}
	for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
		local item = alvo:getSlotItem(slot)
		if item then
			itens[#itens + 1] = {slot = slot, id = item:getId(), nome = item:getName(), descricoes = descricoes(item)}
		end
	end
	local o = alvo:getOutfit()
	local info = {
		{detail = "Level", description = tostring(alvo:getLevel())},
		{detail = "Vocacao", description = alvo:getVocation():getName()},
	}
	local guild = alvo:getGuild()
	if guild then info[#info + 1] = {detail = "Guild", description = guild:getName()} end
	enviarJanela(player, OP_INSPECT, "jogador", {cid = alvo:getId(), nome = alvo:getName(), info = info, itens = itens,
		outfit = {type = o.lookType, head = o.lookHead, body = o.lookBody, legs = o.lookLegs, feet = o.lookFeet, addons = o.lookAddons}})
end

JANELAS_OT[OP_INSPECT] = function(player, acao, d)
	d = type(d) == "table" and d or {}
	if acao == "item" then
		local item = itemNaPosicao(player, d.pos)
		if item then
			inspecionarItem(player, item)
		else
			player:sendCancelMessage("Nao da para inspecionar isso daqui.")
		end
	elseif acao == "jogador" then
		local alvo = Creature(tonumber(d.cid) or 0)
		alvo = alvo and alvo:getPlayer()
		if not alvo then
			player:sendCancelMessage("So da para inspecionar jogadores.")
			return
		end
		local a, b = alvo:getPosition(), player:getPosition()
		if a.z ~= b.z or math.abs(a.x - b.x) > 7 or math.abs(a.y - b.y) > 5 then
			player:sendCancelMessage("Chegue mais perto para inspecionar.")
			return
		end
		inspecionarJogador(player, alvo)
	end
end
