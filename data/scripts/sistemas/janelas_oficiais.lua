--[[
	FolgaOt - janelas oficiais do Tibia atual ligadas ao servidor 8.60 (cliente/mods/folgaot_janelas, opcode 221)
	  - Bencaos (modules/game_blessing): as 8 bencaos do jogador, a reducao de experiencia e a chance de perder
	    mochila e itens na proxima morte (as mesmas contas do servidor: Player::getLostPercent e droploot.lua), e o
	    historico de bencaos recebidas. O botao de bencaos do inventario fica cinza (nenhuma), dourado (algumas) ou
	    verde (as 7 que protegem).
	  - Highscores (modules/game_highscore): ranking de experiencia, magic level, skills, pontos de charm e de boss,
	    com filtro de vocacao, 20 por pagina e "minha posicao".
]]

local OPCODE = 221
local POR_PAGINA = 20
local MAX_HISTORICO = 30

-- ------------------------------------------------------------------ bencaos
local NOMES = {"Twist of Fate", "Wisdom of Solitude", "Spark of the Phoenix", "Fire of the Suns",
	"Spiritual Shielding", "Embrace of Tibia", "Heart of the Mountain", "Blood of the Mountain"}

local function protetoras(player)
	local n = 0
	for i = 2, 8 do
		if player:hasBlessing(i) then
			n = n + 1
		end
	end
	return n
end

-- bits do cliente (gamelib/const.lua Blessings): Adventurer 1, Twist of Fate 2, ... Blood of the Mountain 256
local function bitsCliente(player)
	local bits = 0
	for i = 1, 8 do
		if player:hasBlessing(i) then
			bits = bits + 2 ^ i
		end
	end
	return bits
end

local function enviarBotao(player)
	local n = protetoras(player)
	enviarJanela(player, OPCODE, "botao", {bits = bitsCliente(player), visual = n == 0 and 1 or (n >= 7 and 3 or 2)})
end

local function estadoBencaos(player)
	local lista = {}
	for i = 1, 8 do
		lista[i] = player:hasBlessing(i) and 1 or 0
	end
	local promovido = player:getVocation():getDemotion() ~= nil
	local reducao = (promovido and 30 or 0) + protetoras(player) * 8
	local perda = player:getLossPercent() -- 100/70/45/25/10/0 (mochila); cada item: um decimo disso
	local amuleto = player:getSlotItem(CONST_SLOT_NECKLACE)
	if amuleto and amuleto.itemid == ITEM_AMULETOFLOSS then
		perda = 0
	end
	if table.contains({SKULL_RED, SKULL_BLACK}, player:getSkull()) then
		perda = 100
		reducao = 0
	end
	local historico = {}
	for _, h in ipairs(player:kv():scoped("bencaos"):get("historico") or {}) do
		historico[#historico + 1] = {t = h[1], msg = h[2]}
	end
	return {bencaos = lista, promovido = promovido and 1 or 0, reducao = math.min(100, reducao),
		mochila = perda, itens = math.floor(perda / 10 + 0.5), historico = historico}
end

local function registrar(player, texto)
	local kv = player:kv():scoped("bencaos")
	local h = kv:get("historico") or {}
	table.insert(h, 1, {os.time(), texto})
	while #h > MAX_HISTORICO do
		table.remove(h)
	end
	kv:set("historico", h)
end

-- toda bencao dada pelo servidor (NPCs, Store, quests, comandos) entra no historico e atualiza o botao
local addOriginal = Player.addBlessing
function Player.addBlessing(self, id, ...)
	local tinha = self:hasBlessing(id)
	local r = addOriginal(self, id, ...)
	if not tinha and self:hasBlessing(id) then
		registrar(self, "Recebeu a bencao " .. (NOMES[id] or ("#" .. tostring(id))) .. ".")
		local cid = self:getId()
		addEvent(function()
			local p = Player(cid)
			if p then enviarBotao(p) end
		end, 100)
	end
	return r
end

local removeOriginal = Player.removeBlessing
if removeOriginal then
	function Player.removeBlessing(self, id, ...)
		local r = removeOriginal(self, id, ...)
		local cid = self:getId()
		addEvent(function()
			local p = Player(cid)
			if p then enviarBotao(p) end
		end, 100)
		return r
	end
end

local login = CreatureEvent("FolgaOtJanelasOficiais")
function login.onLogin(player)
	local cid = player:getId()
	addEvent(function()
		local p = Player(cid)
		if p then enviarBotao(p) end
	end, 1500)
	return true
end
login:register()

-- ------------------------------------------------------------------ highscores
local CATEGORIAS = {
	{0, "Experience Points", "p.`experience`"},
	{1, "Magic Level", "p.`maglevel`"},
	{2, "Fist Fighting", "p.`skill_fist`"},
	{3, "Club Fighting", "p.`skill_club`"},
	{4, "Sword Fighting", "p.`skill_sword`"},
	{5, "Axe Fighting", "p.`skill_axe`"},
	{6, "Distance Fighting", "p.`skill_dist`"},
	{7, "Shielding", "p.`skill_shielding`"},
	{8, "Fishing", "p.`skill_fishing`"},
	{9, "Charm Points", "kv", "bestiario"},
	{10, "Boss Points", "kv", "bosstiary"},
}
local VOCACOES = {{1, "Knight"}, {2, "Paladin"}, {3, "Sorcerer"}, {4, "Druid"}, {5, "Monk"}}
-- vocacao do cliente (base) -> vocacoes do servidor (base e promovida)
local VOC_SERVIDOR = {[1] = "4,8", [2] = "3,7", [3] = "1,5", [4] = "2,6", [5] = "9,10"}
local VOC_CLIENTE = {[1] = 3, [2] = 4, [3] = 2, [4] = 1, [5] = 13, [6] = 14, [7] = 12, [8] = 11, [9] = 5, [10] = 15}

local function consulta(cat, voc)
	local filtro = "p.`group_id` <= 1"
	if VOC_SERVIDOR[voc] then
		filtro = filtro .. " AND p.`vocation` IN (" .. VOC_SERVIDOR[voc] .. ")"
	end
	if cat[3] == "kv" then
		return "SELECT p.`id`, p.`name`, p.`vocation`, p.`level`, CAST(k.`valor` AS SIGNED) AS `pontos` FROM `kv_ot` k " ..
			"JOIN `players` p ON k.`chave` = CONCAT('player:', p.`id`, '." .. cat[4] .. ".pontos') WHERE " .. filtro, "CAST(k.`valor` AS SIGNED)"
	end
	return "SELECT p.`id`, p.`name`, p.`vocation`, p.`level`, " .. cat[3] .. " AS `pontos` FROM `players` p WHERE " .. filtro, cat[3]
end

local function ranking(player, d)
	local catId = tonumber(d.categoria) or 0
	local cat = CATEGORIAS[1]
	for _, c in ipairs(CATEGORIAS) do
		if c[1] == catId then
			cat = c
		end
	end
	local voc = tonumber(d.vocacao) or 0
	local base, coluna = consulta(cat, voc)

	local total = 0
	local r = db.storeQuery("SELECT COUNT(*) AS `n` FROM (" .. base .. ") x")
	if r then
		total = result.getNumber(r, "n")
		result.free(r)
	end
	local paginas = math.max(1, math.ceil(total / POR_PAGINA))
	local pagina = math.max(1, math.min(paginas, tonumber(d.pagina) or 1))

	if tonumber(d.minha) == 1 then
		local meu = db.storeQuery("SELECT `pontos` FROM (" .. base .. ") x WHERE x.`id` = " .. player:getGuid())
		if meu then
			local pts = result.getNumber(meu, "pontos")
			result.free(meu)
			local acima = db.storeQuery("SELECT COUNT(*) AS `n` FROM (" .. base .. ") x WHERE x.`pontos` > " .. pts)
			local pos = 1
			if acima then
				pos = result.getNumber(acima, "n") + 1
				result.free(acima)
			end
			pagina = math.max(1, math.ceil(pos / POR_PAGINA))
		end
	end

	local linhas = {}
	r = db.storeQuery(base .. " ORDER BY " .. coluna .. " DESC, p.`level` DESC, p.`name` LIMIT " .. POR_PAGINA ..
		" OFFSET " .. ((pagina - 1) * POR_PAGINA))
	if r then
		repeat
			linhas[#linhas + 1] = {(pagina - 1) * POR_PAGINA + #linhas + 1, result.getString(r, "name"),
				VOC_CLIENTE[result.getNumber(r, "vocation")] or 0, result.getNumber(r, "level"), result.getNumber(r, "pontos")}
		until not result.next(r)
		result.free(r)
	end

	local cats = {}
	for _, c in ipairs(CATEGORIAS) do
		cats[#cats + 1] = {c[1], c[2]}
	end
	enviarJanela(player, OPCODE, "ranking", {servidor = configManager.getString(configKeys.SERVER_NAME), vocacoes = VOCACOES,
		categorias = cats, pagina = pagina, paginas = paginas, linhas = linhas, hora = os.time()})
end

local ultimoRanking = {}

JANELAS_OT[OPCODE] = function(player, acao, d)
	if acao == "botao" then
		enviarBotao(player)
	elseif acao == "bencaos" then
		enviarJanela(player, OPCODE, "bencaos", estadoBencaos(player))
		enviarBotao(player)
	elseif acao == "ranking" then
		local agora = os.mtime()
		local ultimo = ultimoRanking[player:getGuid()] or 0
		if agora - ultimo < 1000 then
			return
		end
		ultimoRanking[player:getGuid()] = agora
		ranking(player, d or {})
	end
end

-- ------------------------------------------------------------------ experiencia em 64 bits (opcode 225)
-- O protocolo 8.60 manda a experiencia em 32 bits (o painel travava em 2.147.483.647). O cliente novo
-- (mods/folgaot_janelas) pede 64 bits; a resposta vai antes das estatisticas novas, entao o cliente liga a
-- leitura de 64 bits no ponto certo. Clientes antigos nao pedem e continuam com 32 bits.
JANELAS_OT[225] = function(player, acao)
	if acao == "ligar" and player.ligarExperiencia64 then
		enviarJanela(player, 225, "ok", {})
		player:ligarExperiencia64()
	end
end
