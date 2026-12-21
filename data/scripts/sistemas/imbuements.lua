--[[
	Imbuements do Tibia atual (dados do Canary em data/lib/canary/imbuements_dados.lua, gerado por tools/gerar_imbuements.py).

	Perto de um imbuing shrine, com o item equipado:
	  !imbuir                          mostra os itens equipados e os imbuements deles
	  !imbuir <parte>                  lista os imbuements que o item daquela parte aceita
	  !imbuir <parte> <numero>         poe o imbuement (gasta os materiais e o ouro; pode falhar pela chance do nivel)
	  !imbuir <parte> <numero> seguro  paga a protecao e nao falha
	  !imbuir <parte> limpar <espaco>  tira um imbuement (custa ouro)
	  partes: cabeca, amuleto, armadura, arma, escudo, pernas, botas, anel
	Usar o shrine mostra a mesma ajuda.

	Cada imbuement dura 20 horas de uso: o tempo so corre com o item equipado e fora de zona de protecao.
	Efeitos: skills, magic level, life/mana leech e critico (condicao de atributos); velocidade; parte do dano fisico
	vira dano elemental (arma); protecao contra um elemento. (Capacidade e Paralysis Deflection ainda sem efeito.)
	No item: atributo proprio "imbu<espaco>" = "<indice do imbuement>:<segundos restantes>".
]]

if not IMBUEMENTS_OT then
	dofile("data/lib/canary/imbuements_dados.lua")
end
local D = IMBUEMENTS_OT
local PARTES = {cabeca = CONST_SLOT_HEAD, amuleto = CONST_SLOT_NECKLACE, armadura = CONST_SLOT_ARMOR,
	-- com classicEquipmentSlots = false (config.lua), a arma fica na mao esquerda e o escudo na direita
	arma = CONST_SLOT_LEFT, escudo = CONST_SLOT_RIGHT, pernas = CONST_SLOT_LEGS, botas = CONST_SLOT_FEET, anel = CONST_SLOT_RING}
local ORDEM_PARTES = {"cabeca", "amuleto", "armadura", "arma", "escudo", "pernas", "botas", "anel"}
local SHRINES = {25060, 25061, 25174, 25175, 25182, 25183, 24964}
local ELEMENTOS = {fire = COMBAT_FIREDAMAGE, earth = COMBAT_EARTHDAMAGE, ice = COMBAT_ICEDAMAGE, energy = COMBAT_ENERGYDAMAGE,
	death = COMBAT_DEATHDAMAGE, holy = COMBAT_HOLYDAMAGE}
local SKILLS = {axe = CONDITION_PARAM_SKILL_AXE, sword = CONDITION_PARAM_SKILL_SWORD, club = CONDITION_PARAM_SKILL_CLUB,
	shield = CONDITION_PARAM_SKILL_SHIELD, distance = CONDITION_PARAM_SKILL_DISTANCE, fist = CONDITION_PARAM_SKILL_FIST,
	magicpoints = CONDITION_PARAM_STAT_MAGICPOINTS}
local SUBID = 7701
local INTERVALO = 10 -- segundos entre cada atualizacao

IMBUEMENTS_ATIVOS = IMBUEMENTS_ATIVOS or {} -- guid -> {dano = {[elemento] = %}, protecao = {[elemento] = %}}

local function lerEspaco(item, n)
	local v = item:getCustomAttribute("imbu" .. n)
	if not v then
		return nil
	end
	local i, t = tostring(v):match("^(%d+):(%d+)$")
	return tonumber(i), tonumber(t)
end

local function itemAceita(item)
	return D.itens[item:getId()]
end

local function nomeImbuement(t)
	return string.format("%s %s", D.bases[t.base].nome, t.nome)
end

-- opcoes que um item aceita: imbuements cuja categoria o item aceita
local function opcoes(item)
	local ac = itemAceita(item)
	if not ac then
		return {}
	end
	local permite = {}
	for _, c in ipairs(ac.permite) do permite[c] = true end
	local lista = {}
	for i, t in ipairs(D.tipos) do
		if permite[t.categoria] then
			lista[#lista + 1] = i
		end
	end
	return lista
end

local function pertoDoShrine(player)
	local p = player:getPosition()
	for dx = -2, 2 do
		for dy = -2, 2 do
			local tile = Tile(Position(p.x + dx, p.y + dy, p.z))
			if tile then
				for _, id in ipairs(SHRINES) do
					if tile:getItemById(id) then
						return true
					end
				end
			end
		end
	end
	return false
end

-- soma os efeitos dos itens equipados e aplica; desconta o tempo quando conta
local function atualizar(player, descontar)
	local skills, leech, mana, crit, velocidade = {}, 0, 0, 0, 0
	local ativos = {dano = {}, protecao = {}}
	for _, slot in pairs(PARTES) do
		local item = player:getSlotItem(slot)
		local ac = item and itemAceita(item)
		if ac then
			for n = 1, ac.espacos do
				local i, t = lerEspaco(item, n)
				local tipo = i and D.tipos[i]
				if tipo and t > 0 then
					if descontar then
						t = math.max(0, t - INTERVALO)
						if t == 0 then
							item:removeCustomAttribute("imbu" .. n)
							player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("O imbuement %s do seu %s acabou.", nomeImbuement(tipo), item:getName()))
						else
							item:setCustomAttribute("imbu" .. n, i .. ":" .. t)
						end
					end
					if t > 0 then
						local e = tipo.efeito
						if e.type == "skill" then
							if e.value == "lifeleech" then
								leech = leech + (e.bonus or 0) / 100
							elseif e.value == "manaleech" then
								mana = mana + (e.bonus or 0) / 100
							elseif e.value == "critical" then
								crit = crit + (e.bonus or 0) / 100
							elseif SKILLS[e.value] then
								skills[SKILLS[e.value]] = (skills[SKILLS[e.value]] or 0) + (e.bonus or 0)
							end
						elseif e.type == "damage" and ELEMENTOS[e.combat] then
							local el = ELEMENTOS[e.combat]
							ativos.dano[el] = (ativos.dano[el] or 0) + (e.value or 0)
						elseif e.type == "reduction" and ELEMENTOS[e.combat] then
							local el = ELEMENTOS[e.combat]
							ativos.protecao[el] = (ativos.protecao[el] or 0) + (e.value or 0)
						elseif e.type == "speed" then
							velocidade = velocidade + (e.value or 0)
						end
					end
				end
			end
		end
	end
	IMBUEMENTS_ATIVOS[player:getGuid()] = ativos
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, SUBID)
	player:removeCondition(CONDITION_HASTE, CONDITIONID_DEFAULT, SUBID)
	if next(skills) or leech > 0 or mana > 0 or crit > 0 then
		local c = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
		c:setParameter(CONDITION_PARAM_SUBID, SUBID)
		c:setParameter(CONDITION_PARAM_TICKS, -1)
		for param, v in pairs(skills) do
			c:setParameter(param, v)
		end
		if leech > 0 then
			c:setParameter(CONDITION_PARAM_SPECIALSKILL_LIFELEECHCHANCE, 100)
			c:setParameter(CONDITION_PARAM_SPECIALSKILL_LIFELEECHAMOUNT, leech)
		end
		if mana > 0 then
			c:setParameter(CONDITION_PARAM_SPECIALSKILL_MANALEECHCHANCE, 100)
			c:setParameter(CONDITION_PARAM_SPECIALSKILL_MANALEECHAMOUNT, mana)
		end
		if crit > 0 then
			c:setParameter(CONDITION_PARAM_SPECIALSKILL_CRITICALHITCHANCE, 10)
			c:setParameter(CONDITION_PARAM_SPECIALSKILL_CRITICALHITAMOUNT, crit)
		end
		player:addCondition(c)
	end
	if velocidade > 0 then
		local h = Condition(CONDITION_HASTE, CONDITIONID_DEFAULT)
		h:setParameter(CONDITION_PARAM_SUBID, SUBID)
		h:setParameter(CONDITION_PARAM_TICKS, -1)
		h:setParameter(CONDITION_PARAM_SPEED, velocidade)
		player:addCondition(h)
	end
end
IMBUEMENTS_OT.atualizar = atualizar

-- dano elemental da arma e protecao elemental
SISTEMA_DANO.ataque[#SISTEMA_DANO.ataque + 1] = function(player, monstro, d)
	local a = IMBUEMENTS_ATIVOS[player:getGuid()]
	if not a or d.pt ~= COMBAT_PHYSICALDAMAGE or d.s > 0 or (d.origem ~= ORIGIN_MELEE and d.origem ~= ORIGIN_RANGED) then
		return
	end
	for el, pct in pairs(a.dano) do
		local parte = math.floor(d.p * math.min(pct, 100) / 100)
		d.p = d.p - parte
		d.s = parte
		d.st = el
		return
	end
end

SISTEMA_DANO.defesa[#SISTEMA_DANO.defesa + 1] = function(player, monstro, d)
	local a = IMBUEMENTS_ATIVOS[player:getGuid()]
	if not a then
		return
	end
	if a.protecao[d.pt] then
		d.p = d.p * (1 - math.min(a.protecao[d.pt], 100) / 100)
	end
	if d.s > 0 and a.protecao[d.st] then
		d.s = d.s * (1 - math.min(a.protecao[d.st], 100) / 100)
	end
end

local relogio = GlobalEvent("SistemaImbuementsTempo")
function relogio.onThink(interval)
	for _, player in ipairs(Game.getPlayers()) do
		local tile = Tile(player:getPosition())
		atualizar(player, not (tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)))
	end
	return true
end
relogio:interval(INTERVALO * 1000)
relogio:register()

local entrar = CreatureEvent("SistemaImbuementsLogin")
function entrar.onLogin(player)
	atualizar(player, false)
	return true
end
entrar:register()

-- textos
local function descricaoItem(item)
	local ac = itemAceita(item)
	if not ac then
		return item:getName() .. ": nao aceita imbuement"
	end
	local partes = {}
	for n = 1, ac.espacos do
		local i, t = lerEspaco(item, n)
		if i and D.tipos[i] then
			partes[#partes + 1] = string.format("[%d] %s (%dh%02d)", n, nomeImbuement(D.tipos[i]), math.floor(t / 3600), math.floor(t % 3600 / 60))
		else
			partes[#partes + 1] = string.format("[%d] vazio", n)
		end
	end
	return item:getName() .. ": " .. table.concat(partes, " ")
end

local function ajuda(player)
	local linhas = {"Imbuements dos itens equipados:", ""}
	for _, parte in ipairs(ORDEM_PARTES) do
		local item = player:getSlotItem(PARTES[parte])
		if item then
			linhas[#linhas + 1] = parte .. " - " .. descricaoItem(item)
		end
	end
	linhas[#linhas + 1] = ""
	linhas[#linhas + 1] = "Perto de um imbuing shrine: !imbuir <parte> para ver as opcoes, !imbuir <parte> <numero> [seguro] para por,"
	linhas[#linhas + 1] = "!imbuir <parte> limpar <espaco> para tirar."
	return table.concat(linhas, "\n")
end

local function materiais(t)
	local m = {}
	for _, it in ipairs(t.itens) do
		m[#m + 1] = it[2] .. "x " .. ItemType(it[1]):getName()
	end
	return table.concat(m, ", ")
end

-- usado pela janela do cliente (janela_imbuement.lua)
IMBUIR_OT = IMBUIR_OT or {}
IMBUIR_OT.PARTES, IMBUIR_OT.ORDEM_PARTES = PARTES, ORDEM_PARTES
IMBUIR_OT.opcoes, IMBUIR_OT.lerEspaco, IMBUIR_OT.itemAceita, IMBUIR_OT.pertoDoShrine = opcoes, lerEspaco, itemAceita, pertoDoShrine

local cmd = TalkAction("!imbuir", "!imbuement")
COMANDOS_OT.imbuir = function(player, words, param)
	local parte, resto = param:lower():match("^%s*(%S*)%s*(.-)%s*$")
	if parte == "" then
		player:showTextDialog(3502, ajuda(player))
		return false
	end
	local slot = PARTES[parte]
	local item = slot and player:getSlotItem(slot)
	if not item then
		player:sendCancelMessage("Equipe o item. Partes: cabeca, amuleto, armadura, arma, escudo, pernas, botas, anel.")
		return false
	end
	local ac = itemAceita(item)
	if not ac then
		player:sendCancelMessage(item:getName() .. " nao aceita imbuement.")
		return false
	end
	local lista = opcoes(item)
	if resto == "" then
		local linhas = {descricaoItem(item), "", "Opcoes (!imbuir " .. parte .. " <numero> [seguro]):"}
		for k, i in ipairs(lista) do
			local t = D.tipos[i]
			local b = D.bases[t.base]
			linhas[#linhas + 1] = string.format("%d. %s - %s | %d de ouro (+%d seguro), %d%% de chance | %s", k, nomeImbuement(t),
				t.descricao or "", b.preco, b.protecao, b.chance, materiais(t))
		end
		player:showTextDialog(3502, table.concat(linhas, "\n"))
		return false
	end
	if not pertoDoShrine(player) then
		player:sendCancelMessage("Va ate um imbuing shrine.")
		return false
	end
	local espacoLimpar = resto:match("^limpar%s+(%d+)$")
	if espacoLimpar then
		local n = tonumber(espacoLimpar)
		local i = lerEspaco(item, n)
		if not i then
			player:sendCancelMessage("Esse espaco esta vazio.")
			return false
		end
		local preco = D.bases[D.tipos[i].base].remover
		if not player:removeTotalMoney(preco) then
			player:sendCancelMessage(string.format("Tirar custa %d de ouro.", preco))
			return false
		end
		item:removeCustomAttribute("imbu" .. n)
		atualizar(player, false)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Imbuement tirado.")
		return false
	end
	local k, seguro = resto:match("^(%d+)%s*(%a*)$")
	local i = lista[tonumber(k or 0)]
	local t = i and D.tipos[i]
	if not t then
		player:sendCancelMessage("Numero invalido. Veja a lista com !imbuir " .. parte)
		return false
	end
	-- espaco: o primeiro vazio; nao repete a mesma categoria no item
	local livre
	for n = 1, ac.espacos do
		local j = lerEspaco(item, n)
		if j and D.tipos[j] and D.tipos[j].categoria == t.categoria then
			player:sendCancelMessage("Esse item ja tem um imbuement desse tipo.")
			return false
		end
		if not j and not livre then
			livre = n
		end
	end
	if not livre then
		player:sendCancelMessage("Todos os espacos de imbuement do item estao ocupados.")
		return false
	end
	if t.base > 1 and not player:isPremium() then
		player:sendCancelMessage("Imbuements Intricate e Powerful sao so para conta premium.")
		return false
	end
	for _, it in ipairs(t.itens) do
		if player:getItemCount(it[1]) < it[2] then
			player:sendCancelMessage("Faltam materiais: " .. materiais(t))
			return false
		end
	end
	local b = D.bases[t.base]
	local preco = b.preco + (seguro == "seguro" and b.protecao or 0)
	if not player:removeTotalMoney(preco) then
		player:sendCancelMessage(string.format("Voce precisa de %d de ouro.", preco))
		return false
	end
	for _, it in ipairs(t.itens) do
		player:removeItem(it[1], it[2])
	end
	if seguro ~= "seguro" and math.random(100) > b.chance then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "O imbuement falhou. Os materiais e o ouro foram gastos.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	item:setCustomAttribute("imbu" .. livre, i .. ":" .. b.duracao)
	atualizar(player, false)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("%s posto no espaco %d do %s (20 horas de uso).", nomeImbuement(t), livre, item:getName()))
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	return false
end
cmd.onSay = COMANDOS_OT.imbuir
cmd:separator(" ")
cmd:register()

local shrine = Action()
function shrine.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	-- no cliente do OT Tibia abre a janela de imbuement; nos outros, a ajuda em texto
	if IMBUIR_OT.abrirJanela and player:isUsingOtClient() then
		IMBUIR_OT.abrirJanela(player)
		return true
	end
	player:showTextDialog(3502, ajuda(player))
	return true
end
for _, id in ipairs(SHRINES) do
	shrine:id(id)
end
shrine:register()
