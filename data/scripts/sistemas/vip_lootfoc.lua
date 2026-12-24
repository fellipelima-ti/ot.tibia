--[[
	FolgaOt - VIP, LootFOC e autoloot (como no FolgaOt antigo; pagos com FolgaCoins - FOC)

	VIP (fica na conta: accounts.vip_ate; configuracao em FOLGAOT_VIP, data/lib/canary/compat_canary.lua):
	  !vip                    mostra o seu VIP, as vantagens e os pacotes
	  !vip comprar 30         compra 30 dias (pacotes: 30 ou 90 dias)
	  !vip recompensa         recompensa VIP do dia (uma por dia por conta)
	  /vip Nome, 30           (GM) da dias de VIP para a conta do jogador (negativo tira)
	  Vantagens: +30% de experiencia de monstros, barco/tapete gratis (NPCs de viagem), autoloot e recompensa diaria.

	LootFOC: bolsa que NAO PESA (item 53074 com desenho proprio e action id 47600, ver LOOTFOC_ACTIONID em src/const.h),
	com 3 paginas dentro: 252 + 3 x 255 = 1.017 espacos. Recebe os itens do autoloot.
	  !lootfoc                mostra o preco; compre na Store ou com !lootfoc comprar

	Autoloot (so VIP; a equipe passa): os itens da sua lista saem do corpo e vao para a LootFOC (ou a mochila).
	  !autoloot               lista e ajuda
	  !autoloot add <item>    poe um item na lista (nome em ingles, como aparece no jogo)
	  !autoloot remove <item> tira da lista
	  !autoloot gold          liga/desliga: moedas do loot vao direto para o banco
	  !autoloot limpar        esvazia a lista
]]

local V = FOLGAOT_VIP

LOOTFOC = {
	preco = 450,     -- FOC
	itemId = 53074,  -- mochila com o desenho proprio do FolgaOt (cliente: tools/ajustar_appearances.py desenho 53074)
	itemAntigo = 5801, -- jewelled backpack: as LootFOCs feitas antes do desenho trocam de aparencia ao logar
	actionId = 47600, -- igual ao LOOTFOC_ACTIONID do servidor
	paginas = 3,     -- bolsas extras dentro da LootFOC (cada uma com 255 espacos)
}

local AUTOLOOT = {maxItens = 100, distancia = 10}
local MOEDAS = {[ITEM_GOLD_COIN] = true, [ITEM_PLATINUM_COIN] = true, [ITEM_CRYSTAL_COIN] = true}

local function ehStaff(player)
	return player:getGroup():getAccess()
end

local function hoje()
	return tonumber(os.date("%Y%m%d"))
end

-- ======================= VIP =======================

function folgaotVipComprar(player, dias)
	local pacote
	for _, p in ipairs(V.pacotes) do
		if p.dias == dias then pacote = p end
	end
	if not pacote then
		return false, "Pacotes: " .. table.concat((function()
			local t = {}
			for _, p in ipairs(V.pacotes) do t[#t + 1] = string.format("%d dias = %d FOC", p.dias, p.preco) end
			return t
		end)(), ", ") .. "."
	end
	local preco = (STORE_FOC and STORE_FOC.precos[("vip" .. dias .. "dias")]) or pacote.preco
	if player:getFolgaCoins() < preco then
		return false, string.format("%d dias de VIP custam %d FOC e voce tem %d FOC.", dias, preco, player:getFolgaCoins())
	end
	if not player:removeFolgaCoins(preco) then
		return false, "Nao foi possivel tirar as FOC. Tente de novo."
	end
	V.adicionar(player:getAccountId(), dias)
	player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[VIP] Agora voce tem %d dia(s) de VIP.", player:getVipDays()))
	return true
end

function folgaotVipDar(player, dias)
	V.adicionar(player:getAccountId(), dias)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[VIP] Agora voce tem %d dia(s) de VIP.", player:getVipDays()))
	return true
end

local function recompensaEstado(conta)
	local r = db.storeQuery("SELECT `dia`, `total` FROM `folgaot_vip_recompensa` WHERE `account_id` = " .. conta)
	if not r then
		return 0, 0
	end
	local dia, total = result.getNumber(r, "dia"), result.getNumber(r, "total")
	result.free(r)
	return dia, total
end

local function pegarRecompensa(player)
	if not player:isVip() then
		player:sendCancelMessage("A recompensa VIP e so para quem tem VIP ativo. Compre com FolgaCoins: !vip")
		return
	end
	local conta = player:getAccountId()
	local dia, total = recompensaEstado(conta)
	if dia == hoje() then
		player:sendCancelMessage("Sua conta ja pegou a recompensa VIP de hoje. Volte amanha!")
		return
	end
	local R = V.recompensa
	local pocao = ItemType(player:getVocation():getBaseId() == 4 and "health potion" or "mana potion")
	local item = pocao and pocao:getId() ~= 0 and Game.createItem(pocao:getId(), R.pocoes)
	if not item or player:addItemEx(item) ~= RETURNVALUE_NOERROR then
		if item then item:remove() end
		player:sendCancelMessage("Libere espaco na mochila para receber as pocoes e tente de novo.")
		return
	end
	total = total + 1
	db.query(string.format("INSERT INTO `folgaot_vip_recompensa` (`account_id`, `dia`, `total`) VALUES (%d, %d, %d) ON DUPLICATE KEY UPDATE `dia` = VALUES(`dia`), `total` = VALUES(`total`)",
		conta, hoje(), total))
	player:setBankBalance(player:getBankBalance() + R.gold)
	local coins = (R.cada > 0 and total % R.cada == 0) and R.coinsExtra or 0
	if coins > 0 then
		player:addFolgaCoins(coins)
	end
	player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
	local texto = string.format("%d gold no banco, %d %s", R.gold, R.pocoes, pocao:getPluralName() ~= "" and pocao:getPluralName() or pocao:getName())
	if coins > 0 then
		texto = texto .. string.format(" e +%d FolgaCoins", coins)
	end
	local falta = R.cada - (total % R.cada)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[VIP] Recompensa VIP: %s.%s", texto,
		coins > 0 and "" or string.format(" Faltam %d recompensa(s) para ganhar +%d FolgaCoins.", falta, R.coinsExtra)))
end

local vip = TalkAction("!vip")
function vip.onSay(player, words, param)
	local acao, resto = param:match("^%s*(%S*)%s*(.-)%s*$")
	acao = (acao or ""):lower()
	if acao == "comprar" then
		local ok, erro = folgaotVipComprar(player, tonumber(resto) or 0)
		if not ok then
			player:sendCancelMessage(erro)
		end
	elseif acao == "recompensa" then
		pegarRecompensa(player)
	else
		local pacotes = {}
		for _, p in ipairs(V.pacotes) do
			pacotes[#pacotes + 1] = string.format("%d dias = %d FOC (!vip comprar %d)", p.dias, p.preco, p.dias)
		end
		local estado = player:isVip() and string.format("Voce tem %d dia(s) de VIP.", player:getVipDays()) or "Voce nao tem VIP."
		player:showTextDialog(LOOTFOC.itemId, table.concat({
			"VIP FolgaOt - pague com FolgaCoins (FOC)",
			estado .. string.format(" Saldo: %d FOC.", player:getFolgaCoins()),
			"",
			"Vantagens (para todos os personagens da conta):",
			string.format("- +%d%% de experiencia de monstros", V.bonusExp),
			"- barco e tapete gratis nos NPCs de viagem",
			"- autoloot: !autoloot (os itens vao para a LootFOC)",
			string.format("- recompensa diaria: !vip recompensa (%d gold, %d pocoes; a cada %d, +%d FOC)", V.recompensa.gold, V.recompensa.pocoes, V.recompensa.cada, V.recompensa.coinsExtra),
			"",
			"Pacotes (comprar de novo soma os dias):",
			table.concat(pacotes, "\n"),
			"",
			"Tambem na Store do cliente (botao Store shop).",
		}, "\n"))
	end
	return false
end
vip:separator(" ")
vip:register()

local darVip = TalkAction("/vip")
function darVip.onSay(player, words, param)
	if not ehStaff(player) then
		return true
	end
	local nome, dias = param:match("^%s*(.-)%s*,%s*(-?%d+)%s*$")
	dias = tonumber(dias)
	if not nome or nome == "" or not dias then
		player:sendCancelMessage("Use: /vip Nome, dias")
		return false
	end
	local r = db.storeQuery("SELECT `account_id`, `name` FROM `players` WHERE `name` = " .. db.escapeString(nome))
	if not r then
		player:sendCancelMessage("Jogador nao encontrado.")
		return false
	end
	local conta, nomeReal = result.getNumber(r, "account_id"), result.getString(r, "name")
	result.free(r)
	V.adicionar(conta, dias)
	local resto = V.fim(conta, true) - os.time()
	local d = resto > 0 and math.ceil(resto / 86400) or 0
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("%s agora tem %d dia(s) de VIP.", nomeReal, d))
	local alvo = Player(nomeReal)
	if alvo and dias > 0 then
		alvo:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[VIP] Voce recebeu %d dia(s) de VIP. Total: %d dia(s).", dias, d))
	end
	return false
end
darVip:separator(" ")
darVip:register()

local entrar = CreatureEvent("FolgaOtVipLogin")
function entrar.onLogin(player)
	if player:isVip() then
		player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[VIP] Voce tem %d dia(s) de VIP.", player:getVipDays()))
		if recompensaEstado(player:getAccountId()) ~= hoje() then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[VIP] Sua recompensa VIP de hoje esta esperando: !vip recompensa")
		end
	end
	return true
end
entrar:register()

local xp = EventCallback
xp.onGainExperience = function(player, source, exp, rawExp)
	if source and source:isMonster() and player:isVip() then
		return exp * (1 + V.bonusExp / 100)
	end
	return exp
end
xp:register()

-- ======================= LootFOC =======================

local function ehPagina(item)
	return item and item:isContainer() and item:getActionId() == LOOTFOC.actionId
end

local function paginas(bolsa)
	local lista = {}
	for i = 0, bolsa:getSize() - 1 do
		local item = bolsa:getItem(i)
		if ehPagina(item) then
			lista[#lista + 1] = item
		end
	end
	return lista
end

local function novaPagina(n)
	local p = Game.createItem(LOOTFOC.itemId, 1)
	if not p then
		return nil
	end
	p:setActionId(LOOTFOC.actionId)
	p:setAttribute(ITEM_ATTRIBUTE_NAME, "LootFOC pagina " .. n)
	p:setAttribute(ITEM_ATTRIBUTE_ARTICLE, "a")
	p:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, "Pagina " .. n .. " da sua LootFOC: nao pesa e recebe o autoloot quando a anterior enche.")
	return p
end

local function garantirPaginas(bolsa)
	for n = #paginas(bolsa) + 2, LOOTFOC.paginas + 1 do
		if bolsa:getEmptySlots(false) < 1 then
			break
		end
		local p = novaPagina(n)
		if not p or bolsa:addItemEx(p) ~= RETURNVALUE_NOERROR then
			if p then p:remove() end
			break
		end
	end
end

function folgaotGuardarNaLootFoc(bolsa, item)
	garantirPaginas(bolsa)
	local destinos = {bolsa}
	for _, p in ipairs(paginas(bolsa)) do
		destinos[#destinos + 1] = p
	end
	for _, d in ipairs(destinos) do
		if d:addItemEx(item) == RETURNVALUE_NOERROR then
			return true
		end
	end
	return false
end

-- procura a LootFOC: no lugar fixo dela (CONST_SLOT_LOOTFOC) e, das compras antigas, no inventario e nas mochilas
function folgaotAcharLootFoc(player)
	local fixa = player:getSlotItem(CONST_SLOT_LOOTFOC)
	if fixa and fixa:isContainer() and fixa:getActionId() == LOOTFOC.actionId then
		return fixa
	end
	local function procurar(container, prof)
		if prof > 5 then
			return nil
		end
		for i = 0, container:getSize() - 1 do
			local item = container:getItem(i)
			if item and item:isContainer() then
				if item:getActionId() == LOOTFOC.actionId then
					return item
				end
				local achou = procurar(item, prof + 1)
				if achou then
					return achou
				end
			end
		end
		return nil
	end
	for slot = CONST_SLOT_HEAD, CONST_SLOT_AMMO do
		local item = player:getSlotItem(slot)
		if item and item:isContainer() then
			if item:getActionId() == LOOTFOC.actionId then
				return item
			end
			local achou = procurar(item, 1)
			if achou then
				return achou
			end
		end
	end
	return nil
end

function folgaotCriarLootFoc()
	local bolsa = Game.createItem(LOOTFOC.itemId, 1)
	if not bolsa then
		return nil
	end
	bolsa:setActionId(LOOTFOC.actionId)
	bolsa:setAttribute(ITEM_ATTRIBUTE_NAME, "LootFOC")
	bolsa:setAttribute(ITEM_ATTRIBUTE_ARTICLE, "a")
	bolsa:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, "Bolsa magica do FolgaOt: nao pesa e guarda o seu autoloot (1.017 espacos em 4 paginas).")
	garantirPaginas(bolsa)
	return bolsa
end

-- A LootFOC fica presa no personagem, num lugar proprio do inventario (no cliente: o botao embaixo do PvP).
-- O jogador nao consegue tirar, trocar nem perder ao morrer; so abre e usa.
function folgaotTemLootFoc(player)
	return folgaotAcharLootFoc(player) ~= nil
end

function folgaotEntregarLootFoc(player)
	if player:getSlotItem(CONST_SLOT_LOOTFOC) then
		return false, "Voce ja tem a LootFOC (botao embaixo do PvP, no inventario)."
	end
	local bolsa = folgaotCriarLootFoc()
	if not bolsa then
		return false, "Nao foi possivel criar a LootFOC. Avise um GM."
	end
	if player:addItemEx(bolsa, false, CONST_SLOT_LOOTFOC) ~= RETURNVALUE_NOERROR then
		bolsa:remove()
		return false, "Nao foi possivel entregar a LootFOC. Avise um GM."
	end
	player:sendTextMessage(MESSAGE_INFO_DESCR, "Sua LootFOC fica presa no personagem: abra pelo botao dela no inventario, embaixo do PvP.")
	return true
end

-- LootFOC comprada antes (solta na mochila) vai para o lugar fixo, com tudo dentro
local function prenderLootFoc(player)
	if player:getSlotItem(CONST_SLOT_LOOTFOC) then
		return
	end
	local bolsa = folgaotAcharLootFoc(player)
	if not bolsa then
		return
	end
	local copia = bolsa:clone()
	if copia and player:addItemEx(copia, false, CONST_SLOT_LOOTFOC) == RETURNVALUE_NOERROR then
		bolsa:remove()
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Sua LootFOC agora fica presa no personagem: abra pelo botao dela no inventario, embaixo do PvP.")
	elseif copia then
		copia:remove()
	end
end

-- LootFOCs antigas (jewelled backpack) viram a mochila com o desenho do FolgaOt, com tudo dentro
local trocar = CreatureEvent("FolgaOtLootFocAparencia")
function trocar.onLogin(player)
	prenderLootFoc(player)
	local bolsa = folgaotAcharLootFoc(player)
	if bolsa then
		if bolsa:getId() == LOOTFOC.itemAntigo then
			bolsa:transform(LOOTFOC.itemId)
		end
		for _, p in ipairs(paginas(bolsa)) do
			if p:getId() == LOOTFOC.itemAntigo then
				p:transform(LOOTFOC.itemId)
			end
		end
	end
	return true
end
trocar:register()

local lootfoc = TalkAction("!lootfoc")
function lootfoc.onSay(player, words, param)
	local preco = (STORE_FOC and STORE_FOC.precos["lootfoc"]) or LOOTFOC.preco
	if param:lower():find("comprar") then
		if player:getFolgaCoins() < preco then
			player:sendCancelMessage(string.format("A LootFOC custa %d FOC e voce tem %d.", preco, player:getFolgaCoins()))
			return false
		end
		if not player:removeFolgaCoins(preco) then
			return false
		end
		local ok, erro = folgaotEntregarLootFoc(player)
		if not ok then
			player:addFolgaCoins(preco)
			player:sendCancelMessage(erro)
			return false
		end
		player:getPosition():sendMagicEffect(CONST_ME_GIFT_WRAPS)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Voce comprou a LootFOC por %d FOC! Ela nao pesa e recebe os itens do !autoloot.", preco))
		return false
	end
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
		"LootFOC: bolsa que nao pesa, com 1.017 espacos, e recebe o !autoloot. Custa %d FOC (voce tem %d). Compre na Store ou com !lootfoc comprar.",
		preco, player:getFolgaCoins()))
	return false
end
lootfoc:separator(" ")
lootfoc:register()

-- ======================= Autoloot =======================

local function lista(player)
	local t = {}
	for id in tostring(player:kv():scoped("autoloot"):get("itens") or ""):gmatch("%d+") do
		t[#t + 1] = tonumber(id)
	end
	return t
end

local function gravar(player, t)
	player:kv():scoped("autoloot"):set("itens", table.concat(t, ","))
end

local function goldLigado(player)
	return player:kv():scoped("autoloot"):get("gold") == 1
end

local function podeUsar(player)
	return ehStaff(player) or player:isVip()
end

local autoloot = TalkAction("!autoloot")
function autoloot.onSay(player, words, param)
	if not podeUsar(player) then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "[VIP] O autoloot e so para VIP: os itens da sua lista caem direto na LootFOC. Compre VIP com FolgaCoins: !vip")
		return false
	end
	local acao, resto = param:match("^%s*(%S*)%s*(.-)%s*$")
	acao = (acao or ""):lower()
	local itens = lista(player)
	if acao == "add" or acao == "adicionar" then
		local it = ItemType(resto)
		if not it or it:getId() == 0 then
			player:sendCancelMessage("Item nao encontrado. Use o nome em ingles, como aparece no jogo (ex.: !autoloot add dragon ham).")
			return false
		end
		if MOEDAS[it:getId()] then
			player:sendCancelMessage("Para o gold use !autoloot gold.")
			return false
		end
		if not it:isPickupable() then
			player:sendCancelMessage("Esse item nao pode ser pego.")
			return false
		end
		for _, id in ipairs(itens) do
			if id == it:getId() then
				player:sendCancelMessage("Esse item ja esta na lista.")
				return false
			end
		end
		if #itens >= AUTOLOOT.maxItens then
			player:sendCancelMessage(string.format("Sua lista ja tem %d itens, o maximo.", AUTOLOOT.maxItens))
			return false
		end
		itens[#itens + 1] = it:getId()
		gravar(player, itens)
		player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("%s entrou no autoloot.", it:getName()))
	elseif acao == "remove" or acao == "remover" or acao == "tirar" then
		local it = ItemType(resto)
		for i, id in ipairs(itens) do
			if it and id == it:getId() then
				table.remove(itens, i)
				gravar(player, itens)
				player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("%s saiu do autoloot.", it:getName()))
				return false
			end
		end
		player:sendCancelMessage("Esse item nao esta na sua lista.")
	elseif acao == "gold" then
		local ligar = not goldLigado(player)
		player:kv():scoped("autoloot"):set("gold", ligar and 1 or 0)
		player:sendTextMessage(MESSAGE_INFO_DESCR, ligar and "Gold do loot agora vai direto para o banco." or "Gold do loot voltou a ficar no corpo.")
	elseif acao == "limpar" then
		gravar(player, {})
		player:sendTextMessage(MESSAGE_INFO_DESCR, "Lista do autoloot esvaziada.")
	else
		local nomes = {}
		for _, id in ipairs(itens) do
			nomes[#nomes + 1] = ItemType(id):getName()
		end
		player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
			"Autoloot (%d/%d): %s. Gold para o banco: %s. Comandos: !autoloot add <item>, !autoloot remove <item>, !autoloot gold, !autoloot limpar.",
			#nomes, AUTOLOOT.maxItens, #nomes > 0 and table.concat(nomes, ", ") or "vazia", goldLigado(player) and "ligado" or "desligado"))
	end
	return false
end
autoloot:separator(" ")
autoloot:register()

-- tira do corpo os itens que o jogador quer (quer(id) -> true) e o gold (para o banco, se querGold);
-- usado pelo autoloot (abaixo) e pela Quick Loot (quick_loot.lua). Devolve quantos itens pegou.
local function coletar(player, corpse, quer, querGold, prefixo)
	local coletados, gold, cheio, pegos = {}, 0, false, 0
	local bolsa = folgaotAcharLootFoc(player)
	for i = corpse:getSize() - 1, 0, -1 do -- de tras para frente: os itens saem do corpo durante o laco
		local item = corpse:getItem(i)
		if item then
			local id = item:getId()
			if querGold and MOEDAS[id] then
				if TRACKER_HUNT then TRACKER_HUNT.loot(player, id, item:getCount()) end -- Analytics
				gold = gold + item:getCount() * ItemType(id):getWorth()
				item:remove()
				pegos = pegos + 1
			elseif quer(id) and not cheio and ItemType(id):isPickupable() then
				local copia = item:clone()
				local foi = bolsa and folgaotGuardarNaLootFoc(bolsa, copia)
				if foi or player:addItemEx(copia) == RETURNVALUE_NOERROR then
					if TRACKER_HUNT then TRACKER_HUNT.loot(player, id, item:getCount()) end -- Analytics
					coletados[#coletados + 1] = item:getCount() > 1 and string.format("%d %s", item:getCount(), ItemType(id):getPluralName()) or ItemType(id):getName()
					item:remove()
					pegos = pegos + 1
				else
					copia:remove()
					cheio = true
				end
			end
		end
	end
	if gold > 0 then
		player:setBankBalance(player:getBankBalance() + gold)
	end
	if #coletados > 0 or gold > 0 or cheio then
		local partes = {}
		if #coletados > 0 then
			partes[#partes + 1] = table.concat(coletados, ", ")
		end
		if gold > 0 then
			partes[#partes + 1] = string.format("%d gold para o banco", gold)
		end
		local msg = "[" .. (prefixo or "Autoloot") .. "] " .. (#partes > 0 and table.concat(partes, " e ") or "nada")
		if cheio then
			msg = msg .. " (mochila cheia ou sem capacidade: o resto ficou no corpo)"
		end
		player:sendTextMessage(MESSAGE_INFO_DESCR, msg .. ".")
	end
	return pegos
end

-- listas da Quick Loot do cliente: "aceitar" (so os itens da lista) ou "pular" (tudo menos os da lista)
local function listaPulados(player)
	local t = {}
	for id in tostring(player:kv():scoped("autoloot"):get("pulados") or ""):gmatch("%d+") do
		t[#t + 1] = tonumber(id)
	end
	return t
end

local function modo(player)
	local m = player:kv():scoped("autoloot"):get("modo")
	if m == "aceitar" or m == "pular" then
		return m, true
	end
	return #lista(player) > 0 and "aceitar" or "pular", false
end

local function filtro(player)
	local m = modo(player)
	local conj = {}
	for _, id in ipairs(m == "aceitar" and lista(player) or listaPulados(player)) do
		conj[id] = true
	end
	if m == "aceitar" then
		return function(id) return conj[id] == true end
	end
	return function(id) return not conj[id] and not MOEDAS[id] end
end

AUTOLOOT_OT = {
	lista = lista, listaPulados = listaPulados, modo = modo, filtro = filtro, coletar = coletar,
	podeUsar = podeUsar, goldLigado = goldLigado, maxItens = AUTOLOOT.maxItens, moedas = MOEDAS,
	gravar = function(player, m, ids)
		local kv = player:kv():scoped("autoloot")
		kv:set("modo", m)
		local t = {}
		for _, id in ipairs(ids or {}) do
			id = tonumber(id)
			if id and id > 0 and not MOEDAS[id] and #t < AUTOLOOT.maxItens then
				t[#t + 1] = id
			end
		end
		kv:set(m == "aceitar" and "itens" or "pulados", table.concat(t, ","))
		return #t
	end,
}

-- coleta automatica (VIP): roda depois do loot normal
local coleta = EventCallback
coleta.onDropLoot = function(monster, corpse)
	local player = Player(corpse:getCorpseOwner())
	if not player or not podeUsar(player) then
		return
	end
	local querGold = goldLigado(player)
	local m, escolhido = modo(player)
	-- sem lista e sem modo escolhido na Quick Loot: o autoloot fica parado (so o gold, se ligado)
	if not escolhido and #lista(player) == 0 and not querGold then
		return
	end
	local pPos, mPos = player:getPosition(), corpse:getPosition()
	if pPos.z ~= mPos.z or math.max(math.abs(pPos.x - mPos.x), math.abs(pPos.y - mPos.y)) > AUTOLOOT.distancia then
		return
	end
	local quer = (escolhido or #lista(player) > 0) and filtro(player) or function() return false end
	coletar(player, corpse, quer, querGold)
end
coleta:register(10)
