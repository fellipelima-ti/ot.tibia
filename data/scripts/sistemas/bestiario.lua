--[[
	Bestiario, Charms (pontos) e Bosstiary do Tibia atual.

	Os dados vem dos monstros do Canary (monster.raceId, monster.Bestiary, monster.bosstiary), guardados por
	data/scripts/lib/register_monster_type.lua em BESTIARIO_OT. O progresso fica no KV do jogador:
	  bestiario.<raceId>  = mortes do monstro          bestiario.pontos = pontos de charm
	  bosstiary.<bossId>  = mortes do boss             bosstiary.pontos = pontos de boss
	Conta para todos os jogadores que causaram dano ao monstro (como no Tibia).

	Comandos: !bestiario [monstro]   !bosstiary [boss]
	(as janelas do cliente vem na etapa do cliente)
]]

-- Bosstiary: mortes para cada nivel (prowess, expertise, mastery) e pontos de cada nivel (Canary: io_bosstiary.hpp)
local NIVEIS_BOSS = {
	[RARITY_BANE] = {{25, 5}, {100, 15}, {300, 30}},
	[RARITY_ARCHFOE] = {{5, 10}, {20, 30}, {60, 60}},
	[RARITY_NEMESIS] = {{1, 10}, {3, 30}, {5, 60}},
}
local NOMES_NIVEL = {"Prowess", "Expertise", "Mastery"}

local function dadosDe(nome)
	return BESTIARIO_OT and BESTIARIO_OT.porNome[nome:lower()]
end

local function contarBestiario(player, info)
	if not info.raceId or not info.total or info.total <= 0 then
		return
	end
	local kv = player:kv():scoped("bestiario")
	local chave = tostring(info.raceId)
	local antes = kv:get(chave) or 0
	if antes >= info.total then
		return
	end
	local agora = antes + 1
	kv:set(chave, agora)
	if info.primeiro and antes < info.primeiro and agora >= info.primeiro then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You unlocked details for the creature %s.", info.nome))
	elseif info.segundo and antes < info.segundo and agora >= info.segundo then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You unlocked more details for the creature %s.", info.nome))
	end
	if agora >= info.total then
		local pontos = info.charms or 0
		kv:set("pontos", (kv:get("pontos") or 0) + pontos)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You completed the bestiary entry for %s and gained %d charm points.", info.nome, pontos))
		player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	end
end

local function contarBoss(player, info)
	if not info.bossRaceId then
		return
	end
	local niveis = NIVEIS_BOSS[info.bossRaridade or RARITY_ARCHFOE] or NIVEIS_BOSS[RARITY_ARCHFOE]
	local kv = player:kv():scoped("bosstiary")
	local chave = tostring(info.bossRaceId)
	local antes = kv:get(chave) or 0
	local agora = antes + 1
	kv:set(chave, agora)
	for i, n in ipairs(niveis) do
		if antes < n[1] and agora >= n[1] then
			kv:set("pontos", (kv:get("pontos") or 0) + n[2])
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Bosstiary: you reached %s for %s and gained %d boss points.", NOMES_NIVEL[i], info.nome, n[2]))
		end
	end
end

-- cada monstro so conta uma vez por jogador (o onKill do TFS pode vir pelo ultimo golpe e pelo maior dano)
local creditados = {}

local function creditar(monstro)
	local id = monstro:getId()
	if creditados[id] then
		return
	end
	creditados[id] = true
	addEvent(function() creditados[id] = nil end, 5000)
	local info = dadosDe(monstro:getName())
	if not info then
		return
	end
	for cid in pairs(monstro:getDamageMap() or {}) do
		local p = Player(cid)
		if p then
			contarBestiario(p, info)
			-- talisma do Task Board (quadro_tarefas.lua): chance de contar o abate em dobro
			if BESTIARIO_DOBRO and BESTIARIO_DOBRO(p, monstro) then
				contarBestiario(p, info)
			end
			contarBoss(p, info)
		end
	end
end

local morte = CreatureEvent("SistemaBestiarioKill")
function morte.onKill(player, alvo)
	if alvo and alvo:isMonster() and not alvo:getMaster() then
		creditar(alvo)
	end
	return true
end
morte:register()

local entrar = CreatureEvent("SistemaBestiarioLogin")
function entrar.onLogin(player)
	player:registerEvent("SistemaBestiarioKill")
	return true
end
entrar:register()

-- comandos
local function texto(player, nome, bosses)
	local kv = player:kv():scoped(bosses and "bosstiary" or "bestiario")
	if nome ~= "" then
		local info = dadosDe(nome)
		if not info or (bosses and not info.bossRaceId) or (not bosses and not info.raceId) then
			return "Nao conheco " .. nome .. "."
		end
		if bosses then
			local mortes = kv:get(tostring(info.bossRaceId)) or 0
			local linhas = {string.format("%s: %d mortes.", info.nome, mortes)}
			for i, n in ipairs(NIVEIS_BOSS[info.bossRaridade or RARITY_ARCHFOE]) do
				linhas[#linhas + 1] = string.format("  %s: %d mortes (%s)", NOMES_NIVEL[i], n[1], mortes >= n[1] and "feito" or "falta " .. (n[1] - mortes))
			end
			return table.concat(linhas, "\n")
		end
		local mortes = kv:get(tostring(info.raceId)) or 0
		return string.format("%s (%s): %d/%d mortes. Detalhes em %d e %d. Ao completar: %d pontos de charm.\nOnde: %s",
			info.nome, info.classe or "?", math.min(mortes, info.total or 0), info.total or 0, info.primeiro or 0, info.segundo or 0, info.charms or 0, info.locais or "?")
	end
	if bosses then
		return string.format("Bosstiary: %d pontos de boss. Use !bosstiary <boss> para ver um boss.", kv:get("pontos") or 0)
	end
	return string.format("Bestiario: %d pontos de charm. Use !bestiario <monstro> para ver um monstro.", kv:get("pontos") or 0)
end

local cmd = TalkAction("!bestiario", "!bestiary")
COMANDOS_OT.bestiario = function(player, words, param)
	player:showTextDialog(3502, texto(player, param:gsub("^%s+", ""):gsub("%s+$", ""), false))
	return false
end
cmd.onSay = COMANDOS_OT.bestiario
cmd:separator(" ")
cmd:register()

local cmdBoss = TalkAction("!bosstiary", "!bosstiario")
COMANDOS_OT.bosstiary = function(player, words, param)
	player:showTextDialog(3502, texto(player, param:gsub("^%s+", ""):gsub("%s+$", ""), true))
	return false
end
cmdBoss.onSay = COMANDOS_OT.bosstiary
cmdBoss:separator(" ")
cmdBoss:register()
