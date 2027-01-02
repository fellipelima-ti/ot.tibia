--[[
	FolgaOt - avisos automaticos no Discord (webhook)
	A URL fica em /etc/folgaot/discord_webhook (configurar-discord.sh); sem o arquivo, nada e enviado.
	FOLGAOT_DISCORD.enviar(texto): poe na fila (1 mensagem a cada 3 s, no maximo 40 na fila). O envio e feito pelo curl
	em segundo plano (o servidor nao espera a resposta). Avisos automaticos daqui:
	  - boss derrotado (com quem ajudou) | - levels marcantes (100, 150, 200, 250, 300 e de 100 em 100 depois)
	Invasoes, eventos do dia e a corrida ao level avisam pelos proprios scripts.
]]

local ARQUIVO = "/etc/folgaot/discord_webhook"
local MARCOS = {[100] = true, [150] = true, [200] = true, [250] = true, [300] = true}

FOLGAOT_DISCORD = FOLGAOT_DISCORD or {}
local fila = {}
local contador = 0

local function ligado()
	local f = io.open(ARQUIVO, "r")
	if not f then return false end
	local t = f:read("*l") or ""
	f:close()
	return t:find("^https://") ~= nil
end

local function json(s)
	s = tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\r', ''):gsub('[%z\1-\31]', '')
	return '"' .. s .. '"'
end

function FOLGAOT_DISCORD.enviar(texto)
	if type(texto) ~= "string" or texto == "" or #fila >= 40 then return end
	-- nao deixa ninguem marcar @everyone/@here pelo nome do personagem
	texto = texto:gsub("@", "@\226\128\139")
	fila[#fila + 1] = texto:sub(1, 1900)
end

local relogio = GlobalEvent("FolgaOtDiscordFila")
function relogio.onThink(interval)
	if #fila == 0 then return true end
	local texto = table.remove(fila, 1)
	if not ligado() then
		fila = {}
		return true
	end
	contador = (contador + 1) % 1000
	local arq = string.format("/tmp/folgaot_discord_%d_%d.json", os.time(), contador)
	local f = io.open(arq, "w")
	if not f then return true end
	f:write('{"username":"FolgaOt","content":' .. json(texto) .. ',"allowed_mentions":{"parse":[]}}')
	f:close()
	os.execute(string.format("(curl -s -m 10 -H 'Content-Type: application/json' -d @%s \"$(cat %s)\" > /dev/null 2>&1; rm -f %s) &",
		arq, ARQUIVO, arq))
	return true
end
relogio:interval(3000)
relogio:register()

-- boss derrotado: junta todos que ajudaram (o abate dispara uma vez por jogador)
local bossesAvisados = {}
folgaotAoAbater(function(player, nome, monstro)
	local mt = MonsterType(monstro:getName())
	if not mt or not mt:isBoss() then return end
	local id = monstro:getId()
	local b = bossesAvisados[id]
	if not b then
		b = {nome = monstro:getName(), jogadores = {}}
		bossesAvisados[id] = b
		addEvent(function()
			local lista = table.concat(b.jogadores, ", ")
			FOLGAOT_DISCORD.enviar(string.format(":crossed_swords: **%s** foi derrotado por %s!", b.nome, lista))
			bossesAvisados[id] = nil
		end, 500)
	end
	if #b.jogadores < 10 then
		b.jogadores[#b.jogadores + 1] = player:getName()
	end
end)

local nivel = CreatureEvent("FolgaOtDiscordLevel")
function nivel.onAdvance(player, skill, oldLevel, newLevel)
	if skill ~= SKILL_LEVEL or newLevel <= oldLevel or player:getGroup():getId() >= 4 then return true end
	for lv = oldLevel + 1, newLevel do
		if MARCOS[lv] or (lv > 300 and lv % 100 == 0) then
			FOLGAOT_DISCORD.enviar(string.format(":star: **%s** (%s) chegou ao level **%d**!", player:getName(),
				player:getVocation():getName(), lv))
		end
	end
	return true
end
nivel:register()

local entrar = CreatureEvent("FolgaOtDiscordLogin")
function entrar.onLogin(player)
	player:registerEvent("FolgaOtDiscordLevel")
	return true
end
entrar:register()
