--[[
	FolgaOt - Store de FolgaCoins (FOC), como no FolgaOt antigo
	(data/scripts/helblazer/store_janela.lua do projeto antigo).

	Janela: botao "Store shop" do painel do OTClient (modulo game_shop, cliente/modules/game_shop), opcode 201 em JSON.
	O preco que vale e sempre o daqui; o GM muda com /preco nome, valor (fica no banco).
	A FOC fica na conta (accounts.coins): data/lib/canary/compat_canary.lua (FOLGACOINS).

	Ofertas: servicos (XP Boost, bencaos, teleporte), pocoes, runas, outfits, utilidades e montarias.
	VIP e LootFOC: data/scripts/sistemas/vip_lootfoc.lua. Casa: data/scripts/sistemas/kits_casa.lua e data/scripts/lib/store_casa.lua.
]]

local OPCODE = 201
local CAT_ITEM, CAT_MONTARIA, CAT_EXTRA = 1, 4, 5
local XP_BOOST = {porcento = 30, minutos = 60}

STORE_FOC = STORE_FOC or {precos = {}}

local POCOES = { -- nome, quantidade, preco (FOC)
	{"Great Health Potion", 100, 6},
	{"Great Health Potion", 250, 14},
	{"Great Mana Potion", 100, 4},
	{"Great Mana Potion", 250, 9},
	{"Great Spirit Potion", 100, 6},
	{"Great Spirit Potion", 250, 14},
	{"Health Potion", 125, 2},
	{"Health Potion", 300, 4},
	{"Mana Potion", 125, 2},
	{"Mana Potion", 300, 4},
	{"Strong Health Potion", 100, 4},
	{"Strong Health Potion", 250, 7},
	{"Strong Mana Potion", 100, 3},
	{"Strong Mana Potion", 250, 6},
	{"Supreme Health Potion", 100, 16},
	{"Supreme Health Potion", 250, 38},
	{"Ultimate Health Potion", 100, 10},
	{"Ultimate Health Potion", 250, 23},
	{"Ultimate Mana Potion", 100, 11},
	{"Ultimate Mana Potion", 250, 27},
	{"Ultimate Spirit Potion", 100, 11},
	{"Ultimate Spirit Potion", 250, 27},
}

local RUNAS = { -- nome, cargas, preco (FOC)
	{"Animate Dead Rune", 250, 25},
	{"Avalanche Rune", 250, 4},
	{"Chameleon Rune", 250, 14},
	{"Convince Creature Rune", 250, 6},
	{"Cure Poison Rune", 250, 5},
	{"Disintegrate Rune", 250, 2},
	{"Energy Bomb Rune", 250, 14},
	{"Energy Field Rune", 250, 3},
	{"Energy Wall Rune", 250, 6},
	{"Explosion Rune", 250, 2},
	{"Fireball Rune", 250, 2},
	{"Fire Bomb Rune", 250, 10},
	{"Fire Field Rune", 250, 2},
	{"Fire Wall Rune", 250, 4},
	{"Great Fireball Rune", 250, 4},
	{"Icicle Rune", 250, 2},
	{"Intense Healing Rune", 250, 7},
	{"Magic Wall Rune", 250, 8},
	{"Poison Bomb Rune", 250, 6},
	{"Poison Wall Rune", 250, 4},
	{"Soulfire Rune", 250, 3},
	{"Stone Shower Rune", 250, 3},
	{"Sudden Death Rune", 250, 10},
	{"Thunderstorm Rune", 250, 3},
	{"Ultimate Healing Rune", 250, 12},
	{"Wild Growth Rune", 250, 11},
}

local OUTFITS = { -- nome, looktype masculino, feminino, preco (FOC)
	{"Arbalester", 1449, 1450, 200},
	{"Arena Champion", 884, 885, 290},
	{"Beastmaster", 637, 636, 290},
	{"Breezy Garb", 1245, 1246, 200},
	{"Ceremonial Garb", 695, 694, 250},
	{"Champion", 633, 632, 190},
	{"Chaos Acolyte", 665, 664, 300},
	{"Conjurer", 634, 635, 250},
	{"Death Herald", 667, 666, 200},
	{"Dragon Knight", 1444, 1445, 290},
	{"Entrepreneur", 472, 471, 250},
	{"Evoker", 725, 724, 280},
	{"Fencer", 1575, 1576, 250},
	{"Forest Warden", 1415, 1416, 250},
	{"Ghost Blade", 1489, 1490, 200},
	{"Grove Keeper", 908, 909, 290},
	{"Guidon Bearer", 1186, 1187, 290},
	{"Herbalist", 1021, 1020, 250},
	{"Herder", 1279, 1280, 250},
	{"Jouster", 1331, 1332, 290},
	{"Lupine Warden", 899, 900, 280},
	{"Mercenary", 1056, 1057, 290},
	{"Merry Garb", 1382, 1383, 200},
	{"Moth Cape", 1338, 1339, 200},
	{"Nordic Chieftain", 1500, 1501, 250},
	{"Owl Keeper", 1173, 1174, 200},
	{"Pharaoh", 955, 956, 250},
	{"Philosopher", 873, 874, 250},
	{"Pumpkin Mummy", 1127, 1128, 290},
	{"Puppeteer", 697, 696, 290},
	{"Ranger", 684, 683, 250},
	{"Royal Pumpkin", 760, 759, 280},
	{"Rune Master", 1384, 1385, 290},
	{"Sea Dog", 750, 749, 200},
	{"Seaweaver", 733, 732, 190},
	{"Siege Master", 1051, 1050, 200},
	{"Sinister Archer", 1102, 1103, 200},
	{"Spirit Caller", 699, 698, 200},
	{"Sun Priest", 1023, 1024, 250},
	{"Trailblazer", 1292, 1293, 200},
	{"Trophy Hunter", 957, 958, 290},
	{"Veteran Paladin", 1204, 1205, 250},
	{"Void Master", 1202, 1203, 250},
	{"Winter Warden", 853, 852, 290},
	{"Retro Citizen", 974, 975, 290},
	{"Retro Hunter", 972, 973, 290},
	{"Retro Knight", 970, 971, 290},
	{"Retro Mage", 968, 969, 290},
	{"Retro Noble(wo)man", 966, 967, 290},
	{"Retro Summoner", 964, 965, 290},
	{"Retro Warrior", 962, 963, 290},
	{"Armoured Archer", 1618, 1619, 200},
	{"Beekeeper", 1776, 1777, 250},
	{"Blade Dancer", 1745, 1746, 250},
	{"Celestial Avenger", 1725, 1726, 250},
	{"Darklight Evoker", 1675, 1676, 250},
	{"Doom Knight", 1713, 1714, 250},
	{"Dragon Slayer", 1288, 1289, 250},
	{"Flamefury Mage", 1680, 1681, 290},
	{"Formal Dress", 1460, 1461, 250},
	{"Frost Tracer", 1612, 1613, 250},
	{"Lion of War", 1206, 1207, 250},
	{"Martial Artist", 1837, 1838, 250},
	{"Royal Costume", 1457, 1456, 250},
	{"Shadowlotus Disciple", 1581, 1582, 200},
	{"Winged Druid", 1831, 1832, 290},
	{"Afflicted", 430, 431, 350},
	{"Ancient Aucar", 1597, 1598, 350},
	{"Cave Explorer", 574, 575, 350},
	{"Citizen of Issavi", 1386, 1387, 350},
	{"Crystal Warlord", 512, 513, 350},
	{"Decaying Defender", 1662, 1663, 350},
	{"Demon", 541, 542, 350},
	{"Discoverer", 1094, 1095, 350},
	{"Draccoon Herald", 1722, 1723, 350},
	{"Dream Warrior", 1146, 1147, 350},
	{"Elementalist", 432, 433, 350},
	{"Falconer", 1282, 1283, 350},
	{"Fiend Slayer", 1809, 1808, 350},
	{"Fire-Fighter", 1568, 1569, 350},
	{"Hand of the Inquisition", 1243, 1244, 350},
	{"Insectoid", 465, 466, 350},
	{"Makeshift Warrior", 1042, 1043, 350},
	{"Orcsoberfest Garb", 1251, 1252, 350},
	{"Percht Raider", 1161, 1162, 350},
	{"Rootwalker", 1774, 1775, 350},
	{"Royal Bounacean Advisor", 1436, 1437, 350},
	{"Soil Guardian", 516, 514, 350},
}

local MONTARIA_AUMENTO = 1.15 -- dez/2026: montarias 15% mais caras (sobre os valores abaixo, arredondado)
local MONTARIA_PRECO_PADRAO = 50
local MONTARIA_PRECOS = { -- nome em minusculas
	["war horse"] = 30, ["donkey"] = 20, ["rented horse"] = 15, ["rented horse 2"] = 15, ["rented horse 3"] = 15,
	["midnight panther"] = 80, ["draptor"] = 80, ["shadow draptor"] = 120, ["crystal wolf"] = 100,
	["blazebringer"] = 100, ["titanica"] = 120, ["ironblight"] = 100, ["magma crawler"] = 100,
}

local function chave(t)
	return tostring(t or ""):lower():gsub("[^a-z0-9]", "")
end

local categorias, ofertas, montado = {}, {}, false

local function categoria(titulo, icone, tipo, pai)
	categorias[#categorias + 1] = {title = titulo, iconId = icone, categoryId = tipo, parent = pai}
	ofertas[titulo] = ofertas[titulo] or {}
end

-- id: numero = item (o id do item ja e o do cliente) ou montaria (clientId); texto = imagem do modulo game_shop
local function oferta(cat, tipo, nome, id, preco, qtd, descricao, entregar)
	table.insert(ofertas[cat], {
		parent = cat, name = nome, id = id, price = STORE_FOC.precos[chave(nome)] or preco, padrao = preco,
		count = qtd or 1, isSecondPrice = false, categoryId = tipo, descricao = descricao, entregar = entregar,
	})
end

local function semEspaco()
	return false, "Voce nao tem espaco ou capacidade. Libere e tente de novo."
end

-- itens que empilham: pilhas de 100
local function darPilhas(id, qtd)
	return function(player)
		local t = ItemType(id)
		if player:getFreeCapacity() < t:getWeight(qtd) then
			return false, "Voce nao tem capacidade para levar tudo. Libere e tente de novo."
		end
		local feitos, resta = {}, qtd
		while resta > 0 do
			local n = math.min(100, resta)
			local item = Game.createItem(id, n)
			if not item or player:addItemEx(item) ~= RETURNVALUE_NOERROR then
				if item then item:remove() end
				for _, f in ipairs(feitos) do f:remove() end
				return semEspaco()
			end
			feitos[#feitos + 1] = item
			resta = resta - n
		end
		return true
	end
end

-- runas: no 8.60 cada runa leva no maximo 100 cargas (250 = 100 + 100 + 50)
local function darRuna(id, cargas)
	return function(player)
		local feitos, resta = {}, cargas
		while resta > 0 do
			local n = math.min(100, resta)
			local item = Game.createItem(id, n)
			if not item or player:addItemEx(item) ~= RETURNVALUE_NOERROR then
				if item then item:remove() end
				for _, f in ipairs(feitos) do f:remove() end
				return semEspaco()
			end
			feitos[#feitos + 1] = item
			resta = resta - n
		end
		return true
	end
end

local function darItemId(id, qtd)
	return function(player)
		local item = Game.createItem(id, qtd)
		if not item then
			return false, "Nao foi possivel criar o item."
		end
		if player:addItemEx(item) ~= RETURNVALUE_NOERROR then
			item:remove()
			return semEspaco()
		end
		return true
	end
end

-- looktypes que existem no data/XML/outfits.xml (outfit fora dele nao pode ser dado)
local function looktypesDoServidor()
	local lista = {}
	local f = io.open("data/XML/outfits.xml", "r")
	if f then
		for lt in f:read("*a"):gmatch('looktype="(%d+)"') do
			lista[tonumber(lt)] = true
		end
		f:close()
	end
	return lista
end

-- divide uma lista em faixas de letras: cada categoria vai numa mensagem e ela tem tamanho maximo (8 KB)
local function porFaixas(base, lista, nomeDe, maximo, icone, tipo, montarOferta)
	table.sort(lista, function(a, b) return nomeDe(a):lower() < nomeDe(b):lower() end)
	local n = math.max(1, math.ceil(#lista / maximo))
	local por = math.ceil(#lista / n)
	categoria(base, icone, tipo)
	for c = 1, n do
		local parte = {}
		for x = (c - 1) * por + 1, math.min(#lista, c * por) do parte[#parte + 1] = lista[x] end
		if #parte > 0 then
			local titulo = string.format("%s %s-%s", base, nomeDe(parte[1]):sub(1, 1):upper(), nomeDe(parte[#parte]):sub(1, 1):upper())
			categoria(titulo, icone, tipo, base)
			for _, v in ipairs(parte) do montarOferta(titulo, v) end
		end
	end
	ofertas[base] = nil -- a categoria de cima so agrupa as faixas
end

local function montar()
	if montado then
		return
	end
	montado = true

	-- VIP (data/scripts/sistemas/vip_lootfoc.lua)
	if FOLGAOT_VIP and folgaotVipDar then
		local V = FOLGAOT_VIP
		categoria("VIP", 20, 0)
		local imagens = {[30] = "vip30", [90] = "vip90"}
		for _, p in ipairs(V.pacotes) do
			oferta("VIP", 0, string.format("VIP %d dias", p.dias), imagens[p.dias] or "vip30", p.preco, 1,
				string.format("%d dias de VIP para todos os personagens da conta.\n\n+%d%% de experi\234ncia de monstros, barco e tapete gr\225tis nos NPCs de viagem, autoloot (!autoloot) e recompensa VIP di\225ria (!vip recompensa).\n\nComprar com o VIP ativo soma os dias.",
					p.dias, V.bonusExp),
				function(player)
					return folgaotVipDar(player, p.dias)
				end)
		end
	end

	-- Itens exclusivos
	if LOOTFOC and folgaotEntregarLootFoc then
		categoria("Itens FolgaOt", 9, CAT_ITEM)
		oferta("Itens FolgaOt", CAT_ITEM, "LootFOC", LOOTFOC.itemId, LOOTFOC.preco, 1,
			"Bolsa m\225gica que N\195O PESA e tem 1.017 espa\231os (4 p\225ginas de bolsa: a principal e mais 3 dentro dela).\n\nCom ela no invent\225rio, os itens da sua lista do !autoloot (VIP) v\227o direto para ela.",
			folgaotEntregarLootFoc)
	end
	-- Hireling (sistemas/hirelings.lua): a lampada, para usar dentro da sua casa
	oferta("Itens FolgaOt", CAT_ITEM, "Hireling", 29432, 250, 1,
		"Ajudante para a sua casa: banqueiro, vende pocoes, runas e pratos gourmet, e compra o seu loot.\n\nUse a lampada dentro da sua casa, olhando para um piso livre. Ate 2 por casa. !hireling para os comandos.",
		function(player)
			if player:addItem(29432, 1) then
				return true
			end
			return semEspaco()
		end)

	-- Servicos
	local servicos = "Servi\231os"
	categoria(servicos, 17, CAT_EXTRA)
	oferta(servicos, CAT_EXTRA, "XP Boost", "XP_Boost", 15, 1,
		string.format("+%d%% de experi\234ncia de monstros por %d minutos. Comprar de novo soma o tempo.", XP_BOOST.porcento, XP_BOOST.minutos),
		function(player)
			local kv = player:kv():scoped("store")
			local fim = math.max(kv:get("xpBoost") or 0, os.time()) + XP_BOOST.minutos * 60
			kv:set("xpBoost", fim)
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Store] XP Boost ativo por mais %d minutos.", math.ceil((fim - os.time()) / 60)))
			return true
		end)
	oferta(servicos, CAT_EXTRA, "Todas as b\234n\231\227os", "All_regular_Blessings", 15, 1,
		"As 5 b\234n\231\227os de uma vez: ao morrer voc\234 perde bem menos experi\234ncia e itens.",
		function(player)
			local falta = false
			for b = 1, 5 do
				if not player:hasBlessing(b) then falta = true end
			end
			if not falta then
				return false, "Voce ja tem todas as bencaos."
			end
			for b = 1, 5 do
				if not player:hasBlessing(b) then player:addBlessing(b) end
			end
			player:getPosition():sendMagicEffect(CONST_ME_HOLYDAMAGE)
			return true
		end)
	if folgaotDarCoringas then
		oferta(servicos, CAT_EXTRA, "5 coringas de prey", "Prey_Wildcard", 5, 1,
			"Coringas do Prey: 1 troca o b\244nus de um prey e renova as 2 horas; 5 escolhem qualquer monstro. Tamb\233m renovam o prey sozinho quando o tempo acaba. Use na janela do Prey ou com !prey.",
			function(player)
				folgaotDarCoringas(player, 5)
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Store] +5 coringas de prey (voce tem %d). Use na janela do Prey ou com !prey.", PREY_OT.coringas(player)))
				return true
			end)
	end
	oferta(servicos, CAT_EXTRA, "Teleporte para o templo", "Temple_Teleport", 3, 1,
		"Leva voc\234 na hora para o templo da sua cidade. N\227o funciona com battle.",
		function(player)
			if player:isPzLocked() or player:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT) then
				return false, "Nao da para usar com battle."
			end
			local town = player:getTown()
			if not town then
				return false, "Voce nao tem cidade."
			end
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			player:teleportTo(town:getTemplePosition())
			town:getTemplePosition():sendMagicEffect(CONST_ME_TELEPORT)
			return true
		end)

	-- Pocoes (pilhas de 100) e runas (250 cargas em runas de 100)
	local pocoes = "Po\231\245es"
	categoria(pocoes, 10, CAT_ITEM)
	for _, p in ipairs(POCOES) do
		local it = ItemType(p[1])
		if it and it:getId() ~= 0 then
			oferta(pocoes, CAT_ITEM, string.format("%s (%d)", p[1], p[2]), it:getId(), p[3], p[2],
				string.format("%d %s, direto na sua mochila.", p[2], it:getPluralName() ~= "" and it:getPluralName() or p[1]), darPilhas(it:getId(), p[2]))
		end
	end
	categoria("Runas", 10, CAT_ITEM)
	for _, r in ipairs(RUNAS) do
		local it = ItemType(r[1])
		if it and it:getId() ~= 0 then
			oferta("Runas", CAT_ITEM, r[1], it:getId(), r[3], 1,
				string.format("%s: %d cargas (em %d runas), direto na sua mochila.", r[1], r[2], math.ceil(r[2] / 100)), darRuna(it:getId(), r[2]))
		end
	end

	-- Treino: exercise weapons (usadas no exercise dummy da casa ou dos treinadores)
	categoria("Treino", 10, CAT_ITEM)
	local TREINO = {
		{"sword", 28552, 35279, 35285}, {"axe", 28553, 35280, 35286}, {"club", 28554, 35281, 35287},
		{"bow", 28555, 35282, 35288}, {"rod", 28556, 35283, 35289}, {"wand", 28557, 35284, 35290},
		{"shield", 44065, 44066, 44067}, {"wraps", 50293, 50294, 50295},
	}
	local TREINO_PRECO = {8, 25, 180}
	for nivel = 1, 3 do
		for _, t in ipairs(TREINO) do
			local it = ItemType(t[nivel + 1])
			if it and it:getId() ~= 0 then
				local cargas = math.max(1, it:getCharges())
				oferta("Treino", CAT_ITEM, (it:getName():gsub("^%l", string.upper)), it:getId(), TREINO_PRECO[nivel], 1,
					string.format("%s com %d cargas. Use num exercise dummy (casa ou treinadores) para treinar a skill sem parar.", it:getName(), cargas),
					darItemId(it:getId(), cargas))
			end
		end
	end

	-- Outfits completos (os 2 addons, para os dois sexos)
	local existe = looktypesDoServidor()
	local outfits = {}
	for _, o in ipairs(OUTFITS) do
		if existe[o[2]] and existe[o[3]] then outfits[#outfits + 1] = o end
	end
	porFaixas("Outfits", outfits, function(o) return o[1] end, 30, 14, CAT_MONTARIA, function(cat, o)
		oferta(cat, CAT_MONTARIA, "Outfit " .. o[1], o[2], o[4], 1,
			"Outfit " .. o[1] .. " completo, com os 2 addons, para personagem masculino e feminino.\n\nTroque na janela de outfits (Ctrl+O).",
			function(player)
				if player:hasOutfit(o[2], 3) and player:hasOutfit(o[3], 3) then
					return false, "Voce ja tem esse outfit completo."
				end
				player:addOutfitAddon(o[2], 3)
				player:addOutfitAddon(o[3], 3)
				player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
				return true
			end)
	end)

	-- Casa: decoracoes, moveis, upgrades, casks/kegs e camas vem num kit (data/scripts/sistemas/kits_casa.lua)
	if STORE_CASA and folgaotCriarKit then
		local function darKit(id, nome, extra)
			return function(player)
				local kit = folgaotCriarKit(id, nome, extra)
				if not kit then
					return false, "Nao foi possivel criar o kit."
				end
				if player:addItemEx(kit) ~= RETURNVALUE_NOERROR then
					kit:remove()
					return false, "Voce nao tem espaco na mochila. Libere e tente de novo."
				end
				return true
			end
		end
		local KIT_TEXTO = "\n\nVem num kit: use o kit dentro da sua casa, olhando para um piso livre, para montar. Para guardar de novo, !embrulhar olhando para o m\243vel."
		categoria("Casa", 13, CAT_ITEM)
		local function casa(titulo, lista, texto)
			categoria(titulo, 13, CAT_ITEM, "Casa")
			for _, k in ipairs(lista) do
				oferta(titulo, CAT_ITEM, k[1], k[2], k[4], 1, k[1] .. ".\n\n" .. texto .. KIT_TEXTO, darKit(k[2], k[1]))
			end
		end
		-- listas grandes viram faixas de letras (a mensagem de cada categoria tem tamanho maximo)
		local function emFaixas(base, lista, texto)
			local ord = {}
			for _, k in ipairs(lista) do ord[#ord + 1] = k end
			table.sort(ord, function(x, y) return x[1]:lower() < y[1]:lower() end)
			local n = math.max(1, math.ceil(#ord / 45))
			local por = math.ceil(#ord / n)
			for c = 1, n do
				local parte = {}
				for x = (c - 1) * por + 1, math.min(#ord, c * por) do parte[#parte + 1] = ord[x] end
				if #parte > 0 then
					local titulo = n == 1 and base or string.format("%s %s-%s", base, parte[1][1]:sub(1, 1):upper(), parte[#parte][1]:sub(1, 1):upper())
					casa(titulo, parte, texto)
				end
			end
		end
		emFaixas("Decora\231\245es", STORE_CASA.decoracoes, "Decora\231\227o para a sua casa.")
		emFaixas("M\243veis", STORE_CASA.moveis, "M\243vel para a sua casa.")
		casa("Upgrades da casa", STORE_CASA.upgrades, "Funciona de verdade: caixa de correio, santu\225rio de imbuement, santu\225rio de recompensa di\225ria e boneco de treino (use exercise weapons nele; Demon, Ferumbras e Monk treinam 10% mais r\225pido).")
		categoria("Casks e kegs", 13, CAT_ITEM, "Casa")
		for _, lista in ipairs({STORE_CASA.casks, STORE_CASA.kegs}) do
			for _, k in ipairs(lista) do
				oferta("Casks e kegs", CAT_ITEM, k[1], k[2], k[4], 1,
					string.format("%s com %d cargas.\n\nMonte na sua casa e use para encher os frascos vazios (empty potion flask) da sua mochila: cada carga vira uma po\231\227o.", k[1], k[3]) .. KIT_TEXTO,
					darKit(k[2], k[1], {cargas = k[3]}))
			end
		end
		categoria("Camas", 13, CAT_ITEM, "Casa")
		for _, k in ipairs(STORE_CASA.camas) do
			oferta("Camas", CAT_ITEM, k[1], k[2], k[4], 1,
				k[1] .. ".\n\nDurma para recuperar vida e mana e treinar enquanto estiver fora. O kit monta as 2 partes: olhe para um piso livre da casa com outro piso livre depois dele.",
				darKit(k[2], k[1], {par = k[3], dir = k[5]}))
		end
		ofertas["Casa"] = nil -- a categoria de cima so agrupa
	end

	-- Utilidades
	categoria("Utilidades", 17, CAT_EXTRA)
	local conv = ItemType("gold converter")
	if conv and conv:getId() ~= 0 then
		oferta("Utilidades", CAT_EXTRA, "Gold Converter", conv:getId(), 2, 1,
			"Use para trocar o seu dinheiro: 100 gold viram 1 platinum, 100 platinum viram 1 crystal (e o contr\225rio se usar numa pilha).",
			darItemId(conv:getId(), math.max(1, conv:getCharges())))
	end
	-- ferramentas multiuso (faca, corda, pa, picareta, machete, pe-de-cabra, colher, foice)
	for _, id in ipairs({9594, 9596, 9598}) do
		local it = ItemType(id)
		if it and it:getId() ~= 0 then
			oferta("Utilidades", CAT_EXTRA, (it:getName():gsub("(%a)([%w]*)", function(a, b) return a:upper() .. b end)), id, 20, 1,
				"Ferramenta multiuso: serve de faca, corda, pa, picareta, machete, pe-de-cabra, colher e foice.", darItemId(id, 1))
		end
	end
	oferta("Utilidades", CAT_EXTRA, "Troca de sexo", "Sex_Change", 40, 1,
		"Troca o sexo do personagem (os outfits continuam seus).",
		function(player)
			local novo = player:getSex() == PLAYERSEX_FEMALE and PLAYERSEX_MALE or PLAYERSEX_FEMALE
			player:setSex(novo)
			local o = player:getOutfit()
			o.lookType = novo == PLAYERSEX_FEMALE and 136 or 128
			o.lookAddons = 0
			player:setOutfit(o)
			player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
			return true
		end)

	-- Montarias
	local montarias = Game.getMounts() or {}
	porFaixas("Montarias", montarias, function(m) return m.name end, 40, 14, CAT_MONTARIA, function(cat, m)
		oferta(cat, CAT_MONTARIA, m.name, m.clientId, math.floor((MONTARIA_PRECOS[m.name:lower()] or MONTARIA_PRECO_PADRAO) * MONTARIA_AUMENTO + 0.5), 1,
			"Montaria " .. m.name .. ".\n\nMonte com Ctrl+R.",
			function(player)
				if player:hasMount(m.id) then
					return false, "Voce ja tem essa montaria."
				end
				player:addMount(m.id)
				player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
				return true
			end)
	end)
end

-- ============ banco: precos do GM e historico ============
local function instalar()
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_store_precos` (
		`chave` varchar(120) NOT NULL,
		`nome` varchar(120) NOT NULL,
		`preco` int NOT NULL,
		PRIMARY KEY (`chave`)
	) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8]])
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_store_historico` (
		`id` int NOT NULL AUTO_INCREMENT,
		`account_id` int NOT NULL,
		`player_id` int NOT NULL,
		`data` bigint NOT NULL,
		`titulo` varchar(120) NOT NULL,
		`preco` int NOT NULL,
		PRIMARY KEY (`id`), KEY `account_id` (`account_id`)
	) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8]])
	STORE_FOC.precos = {}
	local r = db.storeQuery("SELECT `chave`, `preco` FROM `folgaot_store_precos`")
	if r then
		repeat
			STORE_FOC.precos[result.getString(r, "chave")] = result.getNumber(r, "preco")
		until not result.next(r)
		result.free(r)
	end
end

local function registrarHistorico(accountId, playerId, titulo, preco)
	db.query(string.format("INSERT INTO `folgaot_store_historico` (`account_id`, `player_id`, `data`, `titulo`, `preco`) VALUES (%d, %d, %d, %s, %d)",
		accountId, playerId, os.time(), db.escapeString(titulo), preco))
end

-- ============ envio ao cliente ============
local function enviar(player, acao, dados)
	player:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = dados}))
end

local function enviarPontos(player)
	enviar(player, "points", {points = player:getFolgaCoins(), secondPoints = -1})
end

local function enviarHistorico(player)
	local lista = {}
	local r = db.storeQuery("SELECT `data`, `titulo`, `preco` FROM `folgaot_store_historico` WHERE `account_id` = " .. player:getAccountId() .. " ORDER BY `id` DESC LIMIT 50")
	if r then
		repeat
			lista[#lista + 1] = {
				date = os.date("%d/%m/%Y %H:%M", result.getNumber(r, "data")),
				price = result.getNumber(r, "preco"),
				isSecondPrice = false,
				name = result.getString(r, "titulo"),
			}
		until not result.next(r)
		result.free(r)
	end
	enviar(player, "history", lista)
end

local function msg(player, tipo, texto, fechar)
	enviar(player, "msg", {type = tipo, msg = texto, close = fechar})
end

local function enviarTudo(player)
	montar()
	enviarPontos(player)
	enviarHistorico(player)
	enviar(player, "fetchBase", {categories = categorias, url = ""})
	for cat, lista in pairs(ofertas) do
		local semDescricao = {}
		for _, o in ipairs(lista) do
			semDescricao[#semDescricao + 1] = {parent = o.parent, name = o.name, id = o.id, price = o.price,
				count = o.count, isSecondPrice = false, categoryId = o.categoryId}
		end
		enviar(player, "fetchOffers", {category = cat, offers = semDescricao})
	end
end

-- os nomes sao comparados so pelas letras e numeros: o cliente pode devolver os acentos em outra codificacao
local function acharOferta(cat, nome)
	local kc, kn = chave(cat), chave(nome)
	for c, lista in pairs(ofertas) do
		if chave(c) == kc then
			for _, o in ipairs(lista) do
				if chave(o.name) == kn then return o end
			end
		end
	end
	for _, lista in pairs(ofertas) do -- busca: o cliente pode mandar a categoria "Search Results"
		for _, o in ipairs(lista) do
			if chave(o.name) == kn then return o end
		end
	end
	return nil
end

local exaustao = {}

local function comprar(player, dados)
	local agora = os.mtime()
	if exaustao[player:getId()] and agora - exaustao[player:getId()] < 1000 then
		return msg(player, "error", "Espere um pouco antes de comprar de novo.")
	end
	exaustao[player:getId()] = agora

	local o = acharOferta(dados.originalCategory or dados.parent, dados.name)
	if not o then
		return msg(player, "error", "Oferta nao encontrada.")
	end
	local saldo = player:getFolgaCoins()
	if saldo < o.price then
		return msg(player, "error", string.format("%s custa %d FOC e voce tem %d FOC.", o.name, o.price, saldo))
	end
	if not player:removeFolgaCoins(o.price) then
		return msg(player, "error", "Nao foi possivel tirar as FOC. Tente de novo.")
	end
	local ok, erro = o.entregar(player)
	if not ok then
		player:addFolgaCoins(o.price) -- devolve
		enviarPontos(player)
		return msg(player, "error", erro or "Nao foi possivel concluir a compra.")
	end
	local titulo = (o.count > 1 and o.categoryId == CAT_ITEM) and string.format("%dx %s", o.count, o.name) or o.name
	registrarHistorico(player:getAccountId(), player:getGuid(), titulo, -o.price)
	player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
	enviarPontos(player)
	enviarHistorico(player)
	msg(player, "info", string.format("Voce comprou %s por %d FOC!", titulo, o.price), false)
end

local function transferir(player, dados)
	local quantidade = math.floor(tonumber(dados.amount) or 0)
	local alvoNome = tostring(dados.target or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if quantidade <= 0 then
		return msg(player, "error", "Escolha quantas FOC quer dar.")
	end
	if alvoNome == "" then
		return msg(player, "error", "Digite o nome do personagem que vai receber.")
	end
	local r = db.storeQuery("SELECT `id`, `account_id`, `name` FROM `players` WHERE `name` = " .. db.escapeString(alvoNome))
	if not r then
		return msg(player, "error", "Personagem nao encontrado.")
	end
	local alvoConta, alvoId, nomeReal = result.getNumber(r, "account_id"), result.getNumber(r, "id"), result.getString(r, "name")
	result.free(r)
	if alvoConta == player:getAccountId() then
		return msg(player, "error", "Nao da para dar FOC para a sua propria conta.")
	end
	if not player:removeFolgaCoins(quantidade) then
		return msg(player, "error", string.format("Voce nao tem %d FOC.", quantidade))
	end
	FOLGACOINS.adicionar(alvoConta, quantidade)
	registrarHistorico(player:getAccountId(), player:getGuid(), "Presente para " .. nomeReal, -quantidade)
	registrarHistorico(alvoConta, alvoId, "Presente de " .. player:getName(), quantidade)
	local alvo = Player(nomeReal)
	if alvo then
		alvo:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Store] %s te deu %d FOC!", player:getName(), quantidade))
		enviarPontos(alvo)
		enviarHistorico(alvo)
	end
	enviarPontos(player)
	enviarHistorico(player)
	msg(player, "info", string.format("Voce deu %d FOC para %s.", quantidade, nomeReal), false)
end

JANELAS_OT[OPCODE] = function(player, acao, dados)
	montar()
	if acao == "fetch" then
		enviarTudo(player)
	elseif acao == "getDescription" then
		local o = acharOferta(dados.category, dados.name)
		if o then
			enviar(player, "fetchDescription", {category = dados.category, name = o.name, description = o.descricao})
		end
	elseif acao == "purchase" then
		comprar(player, dados)
	elseif acao == "transfer" then
		transferir(player, dados)
	end
end

local sair = CreatureEvent("FolgaOtStoreSaida")
function sair.onLogout(player)
	exaustao[player:getId()] = nil
	return true
end
sair:register()

local entrar = CreatureEvent("FolgaOtStoreEntrada")
function entrar.onLogin(player)
	player:registerEvent("FolgaOtStoreSaida")
	return true
end
entrar:register()

local iniciar = GlobalEvent("FolgaOtStoreInstalar")
function iniciar.onStartup()
	instalar()
	return true
end
iniciar:register()

-- XP Boost
local xp = EventCallback
xp.onGainExperience = function(player, source, exp, rawExp)
	if source and source:isMonster() and (player:kv():scoped("store"):get("xpBoost") or 0) > os.time() then
		return exp * (1 + XP_BOOST.porcento / 100)
	end
	return exp
end
xp:register()

-- ============ comandos ============
-- !store: no cliente sem a janela, mostra o saldo e como abrir
local store = TalkAction("!store")
function store.onSay(player, words, param)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("Voce tem %d FOC. Abra a Store pelo botao \"Store shop\" do cliente FolgaOt.", player:getFolgaCoins()))
	return false
end
store:register()

local function remontar()
	montado = false
	for k in pairs(ofertas) do ofertas[k] = nil end
	for i = #categorias, 1, -1 do categorias[i] = nil end
	montar()
	for _, p in ipairs(Game.getPlayers()) do
		if p:isUsingOtClient() then enviarTudo(p) end
	end
end

local function procurar(nome)
	montar()
	local k = chave(nome)
	local achadas = {}
	for _, lista in pairs(ofertas) do
		for _, o in ipairs(lista) do
			local ko = chave(o.name)
			if ko == k then return {o} end
			if k ~= "" and ko:find(k, 1, true) then achadas[#achadas + 1] = o end
		end
	end
	return achadas
end

-- /preco nome, valor  (ou /preco nome, padrao): o GM muda o preco de uma oferta dentro do jogo
local preco = TalkAction("/preco")
function preco.onSay(player, words, param)
	if not player:getGroup():getAccess() then
		return true
	end
	montar()
	param = param:gsub("^%s+", ""):gsub("%s+$", "")
	if param == "" then
		local linhas = {"Precos da Store (em FOC). * = mudado por GM", "", "Mudar:   /preco nome, valor", "Voltar:  /preco nome, padrao", ""}
		local cats = {}
		for c in pairs(ofertas) do cats[#cats + 1] = c end
		table.sort(cats)
		for _, c in ipairs(cats) do
			if not c:find("Montarias") and not c:find("Outfits") then
				linhas[#linhas + 1] = "== " .. c
				for _, o in ipairs(ofertas[c]) do
					linhas[#linhas + 1] = string.format("  %s: %d%s", o.name, o.price, o.price ~= o.padrao and (" * (padrao " .. o.padrao .. ")") or "")
				end
			end
		end
		linhas[#linhas + 1] = ""
		linhas[#linhas + 1] = "Montarias e outfits: /preco nome, valor (o nome como aparece na Store)"
		player:showTextDialog(3043, table.concat(linhas, "\n"))
		return false
	end
	local nome, valor = param:match("^(.-)%s*,%s*(%S+)$")
	if not nome then
		player:sendCancelMessage("Uso: /preco nome, valor  (ou /preco nome, padrao). /preco sozinho lista tudo.")
		return false
	end
	local achadas = procurar(nome)
	if #achadas == 0 then
		player:sendCancelMessage("Nenhuma oferta com esse nome. Use /preco para ver a lista.")
		return false
	elseif #achadas > 1 then
		local n = {}
		for i = 1, math.min(6, #achadas) do n[#n + 1] = achadas[i].name end
		player:sendCancelMessage("Mais de uma oferta parecida: " .. table.concat(n, ", ") .. ". Escreva o nome inteiro.")
		return false
	end
	local o = achadas[1]
	local k = chave(o.name)
	if valor:lower() == "padrao" then
		STORE_FOC.precos[k] = nil
		db.query("DELETE FROM `folgaot_store_precos` WHERE `chave` = " .. db.escapeString(k))
		remontar()
		player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Store] %s voltou ao preco padrao: %d FOC.", o.name, o.padrao))
		return false
	end
	local v = tonumber(valor)
	if not v or v < 1 or v > 1000000 or v ~= math.floor(v) then
		player:sendCancelMessage("O valor precisa ser um numero inteiro de 1 a 1000000 (ou a palavra padrao).")
		return false
	end
	STORE_FOC.precos[k] = v
	db.query(string.format("REPLACE INTO `folgaot_store_precos` (`chave`, `nome`, `preco`) VALUES (%s, %s, %d)", db.escapeString(k), db.escapeString(o.name), v))
	remontar()
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Store] %s agora custa %d FOC (padrao %d).", o.name, v, o.padrao))
	return false
end
preco:separator(" ")
preco:register()
