--[[
	FolgaOt - chefes raros
	Bosses do Tibia que nao tem raid nem quest neste mapa aparecem de tempos em tempos no meio de uma hunt de
	monstros do mesmo tipo (o "parente": Xenia entre as amazonas, Dreadmaw entre os crocodilos...).
	  - a cada CHECAR_MIN minutos ha CHANCE% de surgir um (no maximo MAX_VIVOS ao mesmo tempo);
	  - aviso para todos quando ele aparece; se ninguem matar em DURACAO_MIN minutos, ele vai embora;
	  - o lugar e um dos pontos onde o parente nasce no mapa (data/world/otservbr-spawn.xml).
	Equipe: /chefe [nome] faz um aparecer agora.
	(As raids com horario fixo do Tibia ficam em data/raids, no sistema de raids do servidor.)
]]

local CHECAR_MIN, CHANCE, MAX_VIVOS, DURACAO_MIN = 30, 35, 2, 120

local CHEFES = { -- boss = monstro parente (onde ele aparece)
	["Barbaria"] = "Barbarian Brutetamer",
	["Battlemaster Zunzu"] = "Lizard Legionnaire",
	["Captain Jones"] = "Pirate Ghost",
	["Foreman Kneebiter"] = "Dwarf Miner",
	["Grorlam"] = "Stone Golem",
	["Rotworm Queen"] = "Carrion Worm",
	["The Voice of Ruin"] = "Lizard Chosen",
	["Xenia"] = "Amazon",
	["General Murius"] = "Minotaur Guard",
	["Ekatrix"] = "Witch",
	["Yaga the Crone"] = "Witch",
	["Big Boss Trolliver"] = "Troll Champion",
	["Warlord Ruzad"] = "Orc Berserker",
	["Hairman the Huge"] = "Kongra",
	["Smuggler Baron Silvertoe"] = "Smuggler",
	["Dreadmaw"] = "Crocodile",
	["Gravelord Oshuran"] = "Lich",
	["The Abomination"] = "Draken Abomination",
	["Mornenion"] = "Elf Arcanist",
	["Grandfather Tridian"] = "Crypt Shambler",
	["Rukor Zad"] = "Assassin",
	["Robby the Reckless"] = "Bandit",
	["The Evil Eye"] = "Bonelord",
	["Jesse the Wicked"] = "Wild Warrior",
	["Elvira Hammerthrust"] = "Dwarf Guard",
	["The Frog Prince"] = "Azure Frog",
	["Willi Wasp"] = "Wasp",
	-- bosses do Tibia que estavam no servidor sem nenhum jeito de aparecer (sem raid, quest ou spawn neste mapa)
	["Fleabringer"] = "Gnarlhound",
	["Bullwark"] = "Moohtant",
	["Fleshslicer"] = "Spidris",
	["Groam"] = "Deepling Scout",
	["Lisa"] = "Glooth Anemone",
	["Man in the Cave"] = "Monk",
	["Dreadful Disruptor"] = "Reality Reaver",
	["The Blightfather"] = "Lancer Beetle",
	["Zarabustor"] = "Warlock",
	["Sugar Mommy"] = "Sugar Daddy",
	["Chikhaton"] = "Lamassu",
	["Ancient Spawn of Morgathla"] = "Ancient Scarab",
	["Dragon Hoard"] = "Dragon Lord",
	["Mawhawk"] = "Werebear",
	["Tyrn"] = "Hydra",
	["Morshabaal"] = "Juggernaut",
	["The Rootkraken"] = "Quara Predator",
	["The Percht Queen"] = "Percht",
	["The Mutated Pumpkin"] = "Vampire",
}

-- chefes de evento: so aparecem sozinhos nesses meses (a equipe pode chamar com /chefe em qualquer mes)
local SO_NOS_MESES = {
	["The Mutated Pumpkin"] = {[10] = true},            -- Halloween
	["The Percht Queen"] = {[12] = true, [1] = true},  -- inverno
}

local pontos = nil -- parente (minusculas) -> lista de posicoes
local vivos = {}   -- id da criatura -> {nome, ate}

local function carregarPontos()
	pontos = {}
	local procurados = {}
	for _, parente in pairs(CHEFES) do
		procurados[parente:lower()] = true
	end
	local f = io.open("data/world/otservbr-spawn.xml", "r")
	if not f then
		return
	end
	local cx, cy, cz
	for linha in f:lines() do
		local x, y, z = linha:match('<spawn centerx="(%d+)" centery="(%d+)" centerz="(%d+)"')
		if x then
			cx, cy, cz = tonumber(x), tonumber(y), tonumber(z)
		else
			local nome, dx, dy, dz = linha:match('<monster name="([^"]+)" x="(%-?%d+)" y="(%-?%d+)" z="(%d+)"')
			if nome and cx and procurados[nome:lower()] then
				local l = pontos[nome:lower()] or {}
				l[#l + 1] = Position(cx + tonumber(dx), cy + tonumber(dy), tonumber(dz))
				pontos[nome:lower()] = l
			end
		end
	end
	f:close()
end

local function disponiveis(qualquerMes)
	if not pontos then
		carregarPontos()
	end
	local mes = tonumber(os.date("%m"))
	local lista = {}
	for chefe, parente in pairs(CHEFES) do
		local vivo = not qualquerMes and SO_NOS_MESES[chefe] ~= nil and not SO_NOS_MESES[chefe][mes]
		for _, v in pairs(vivos) do
			if v.nome == chefe then vivo = true end
		end
		if not vivo and MonsterType(chefe) and pontos[parente:lower()] and #pontos[parente:lower()] > 0 then
			lista[#lista + 1] = chefe
		end
	end
	table.sort(lista)
	return lista
end

local function contarVivos()
	local n = 0
	for id, v in pairs(vivos) do
		if Monster(id) then
			n = n + 1
		else
			vivos[id] = nil
		end
	end
	return n
end

function folgaotChefeRaro(chefe)
	local lista = disponiveis(chefe ~= nil)
	if #lista == 0 then
		return false, "Nenhum chefe raro disponivel."
	end
	if chefe then
		local achou
		for _, c in ipairs(lista) do
			if c:lower():find(chefe:lower(), 1, true) then achou = c end
		end
		if not achou then
			return false, "Chefe nao encontrado (ou ja esta vivo)."
		end
		chefe = achou
	else
		chefe = lista[math.random(#lista)]
	end
	local lugares = pontos[CHEFES[chefe]:lower()]
	for _ = 1, 10 do
		local pos = lugares[math.random(#lugares)]
		local m = Game.createMonster(chefe, pos, true, false)
		if m then
			vivos[m:getId()] = {nome = chefe, ate = os.time() + DURACAO_MIN * 60}
			Game.broadcastMessage(string.format("[Chefe raro] %s foi visto numa hunt de %s! Vai embora em %d horas se ninguem o derrotar.",
				chefe, CHEFES[chefe], math.floor(DURACAO_MIN / 60)), MESSAGE_EVENT_ADVANCE)
			if FOLGAOT_DISCORD then
				FOLGAOT_DISCORD.enviar(string.format(":dragon_face: Chefe raro **%s** apareceu numa hunt de %s! Some em %d horas.",
					chefe, CHEFES[chefe], math.floor(DURACAO_MIN / 60)))
			end
			return true, chefe
		end
	end
	return false, "Nao achei lugar livre para " .. chefe .. "."
end

local relogio = GlobalEvent("FolgaOtChefesRaros")
function relogio.onThink(interval)
	-- quem passou do tempo vai embora
	for id, v in pairs(vivos) do
		local m = Monster(id)
		if not m then
			vivos[id] = nil
		elseif os.time() >= v.ate then
			m:getPosition():sendMagicEffect(CONST_ME_POFF)
			m:remove()
			vivos[id] = nil
			Game.broadcastMessage(string.format("[Chefe raro] %s foi embora sem ser derrotado.", v.nome), MESSAGE_STATUS_DEFAULT)
		end
	end
	if contarVivos() < MAX_VIVOS and math.random(100) <= CHANCE then
		folgaotChefeRaro()
	end
	return true
end
relogio:interval(CHECAR_MIN * 60 * 1000)
relogio:register()

local gm = TalkAction("/chefe")
function gm.onSay(player, words, param)
	if not player:getGroup():getAccess() then
		return true
	end
	if param == "" then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "[Chefe raro] Disponiveis: " .. table.concat(disponiveis(), ", ") .. ". Use /chefe nome.")
		return false
	end
	local ok, info = folgaotChefeRaro(param)
	player:sendTextMessage(MESSAGE_INFO_DESCR, "[Chefe raro] " .. (ok and ("Apareceu: " .. info) or info))
	return false
end
gm:separator(" ")
gm:register()
