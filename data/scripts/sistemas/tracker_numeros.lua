--[[
	FolgaOt - numeros reais das hunts (para balancear com dados, nao com achismo)

	Sessao de hunt: comeca no primeiro abate e acaba depois de 10 minutos sem matar nada (ou no logout).
	Mede: exp ganha (diferenca da experiencia, lida a cada minuto), valor do loot que caiu (precos do Mercador de Loot
	+ moedas), pocoes gastas (preco de NPC), mortes e abates. A hunt leva o nome do monstro mais cacado na sessao.
	So grava sessoes de 10 minutos ou mais com pelo menos 20 abates, na tabela folgaot_hunt_sessoes.
	O site mostra as medias por hunt e vocacao dos ultimos 30 dias (templates/folgaot/pages/hunts.php).
]]

local MIN_SEGUNDOS = 600
local MIN_ABATES = 20
local PAUSA = 600                 -- 10 min sem abate fecha a sessao
local MOEDAS = {[3031] = 1, [3035] = 100, [3043] = 10000}
-- preco de NPC das pocoes (so para estimar o gasto)
local POCOES = {
	[266] = 50, [236] = 115, [239] = 225, [7643] = 379, [23375] = 500,
	[268] = 56, [237] = 93, [238] = 144, [23373] = 438, [7642] = 254, [23374] = 438,
}

local sessoes = {}                -- id da criatura (jogador online) -> sessao

local function vocacaoBase(player)
	local id = player:getVocation():getId()
	if id >= 9 then return 9 end
	if id > 4 then return id - 4 end
	return id
end

local function criarTabela()
	db.query([[CREATE TABLE IF NOT EXISTS `folgaot_hunt_sessoes` (
		`id` int unsigned NOT NULL AUTO_INCREMENT,
		`player_id` int NOT NULL,
		`vocacao` tinyint unsigned NOT NULL,
		`level` int unsigned NOT NULL,
		`hunt` varchar(64) NOT NULL,
		`segundos` int unsigned NOT NULL,
		`exp` bigint unsigned NOT NULL DEFAULT 0,
		`loot` bigint unsigned NOT NULL DEFAULT 0,
		`suprimentos` bigint unsigned NOT NULL DEFAULT 0,
		`mortes` smallint unsigned NOT NULL DEFAULT 0,
		`abates` int unsigned NOT NULL DEFAULT 0,
		`criado` int unsigned NOT NULL,
		PRIMARY KEY (`id`),
		KEY `criado` (`criado`),
		KEY `hunt` (`hunt`, `vocacao`)
	) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
end

local function fechar(cid)
	local s = sessoes[cid]
	sessoes[cid] = nil
	if not s then return end
	local segundos = (s.ultimo - s.inicio) + 60
	if segundos < MIN_SEGUNDOS or s.abates < MIN_ABATES then return end
	local hunt, maior = '?', 0
	for nome, n in pairs(s.monstros) do
		if n > maior then hunt, maior = nome, n end
	end
	db.asyncQuery(string.format(
		"INSERT INTO `folgaot_hunt_sessoes` (`player_id`, `vocacao`, `level`, `hunt`, `segundos`, `exp`, `loot`, `suprimentos`, `mortes`, `abates`, `criado`) VALUES (%d, %d, %d, %s, %d, %d, %d, %d, %d, %d, %d)",
		s.guid, s.voc, s.level, db.escapeString(hunt), segundos, s.exp, s.loot, s.sup, s.mortes, s.abates, os.time()))
end

-- experiencia: soma so o que subiu desde a ultima leitura (morte derruba a exp e nao conta como negativo)
local function lerExp(player, s)
	local atual = player:getExperience()
	if atual > s.base then
		s.exp = s.exp + (atual - s.base)
	end
	s.base = atual
end

local function sessao(player)
	local cid = player:getId()
	local s = sessoes[cid]
	if not s then
		s = {guid = player:getGuid(), inicio = os.time(), ultimo = os.time(), base = player:getExperience(), exp = 0, loot = 0, sup = 0,
			mortes = 0, abates = 0, monstros = {}, voc = vocacaoBase(player), level = player:getLevel()}
		sessoes[cid] = s
	end
	return s
end

folgaotAoAbater(function(player, nome, monstro)
	local s = sessao(player)
	s.ultimo = os.time()
	s.abates = s.abates + 1
	local nomeBonito = monstro:getName()
	s.monstros[nomeBonito] = (s.monstros[nomeBonito] or 0) + 1
end)

-- valor do loot que caiu no corpo (dono do corpo), logo depois do loot extra e antes do autoloot
local cair = EventCallback
cair.onDropLoot = function(monster, corpse)
	if not corpse or not corpse:isContainer() then return end
	local player = Player(corpse:getCorpseOwner())
	if not player then return end
	local s = sessoes[player:getId()]
	if not s then return end
	local precos = FOLGAOT_PRECOS_LOOT or {}
	local function somar(cont)
		for i = 0, cont:getSize() - 1 do
			local item = cont:getItem(i)
			if item then
				local id, qtd = item:getId(), item:getCount()
				s.loot = s.loot + (MOEDAS[id] or precos[id] or 0) * math.max(1, qtd)
				if item:isContainer() then somar(item) end
			end
		end
	end
	somar(corpse)
end
cair:register(8)

-- pocoes gastas: embrulha o rastreador de suprimentos do Analytics (tracker_hunt.lua) quando o servidor liga
local ligar = GlobalEvent("FolgaOtNumerosHuntInicio")
function ligar.onStartup()
	criarTabela()
	if TRACKER_HUNT and TRACKER_HUNT.suprimento and not TRACKER_HUNT.numerosLigado then
		local original = TRACKER_HUNT.suprimento
		TRACKER_HUNT.suprimento = function(player, id, quantidade)
			original(player, id, quantidade)
			local s = player and sessoes[player:getId()]
			if s and POCOES[id] then
				s.sup = s.sup + POCOES[id] * (quantidade or 1)
			end
		end
		TRACKER_HUNT.numerosLigado = true
	end
	return true
end
ligar:register()

local relogio = GlobalEvent("FolgaOtNumerosHunt")
function relogio.onThink(interval)
	local agora = os.time()
	for cid, s in pairs(sessoes) do
		local player = Player(cid)
		if player then
			lerExp(player, s)
		end
		if not player or agora - s.ultimo > PAUSA then
			fechar(cid)
		end
	end
	return true
end
relogio:interval(60000)
relogio:register()

local morte = CreatureEvent("FolgaOtNumerosHuntMorte")
function morte.onDeath(player)
	local s = sessoes[player:getId()]
	if s then
		lerExp(player, s)
		s.mortes = s.mortes + 1
	end
	return true
end
morte:register()

local saida = CreatureEvent("FolgaOtNumerosHuntSaida")
function saida.onLogout(player)
	local s = sessoes[player:getId()]
	if s then
		lerExp(player, s)
		fechar(player:getId())
	end
	return true
end
saida:register()

local entrar = CreatureEvent("FolgaOtNumerosHuntLogin")
function entrar.onLogin(player)
	player:registerEvent("FolgaOtNumerosHuntMorte")
	player:registerEvent("FolgaOtNumerosHuntSaida")
	return true
end
entrar:register()
