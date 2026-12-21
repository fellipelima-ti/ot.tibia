-- Gerado por tools/importar_libs_canary.py: carrega as bibliotecas do Canary sem trocar o que o TFS ja tem.
CORE_DIRECTORY = CORE_DIRECTORY or "data/lib/canary"

local CLASSES = {"Game", "Player", "Creature", "Monster", "Npc", "Item", "Container", "Teleport", "Position",
	"Tile", "Party", "Guild", "Vocation", "Town", "House", "ItemType", "MonsterType", "Combat", "Condition", "Spell",
	"Action", "MoveEvent", "TalkAction", "CreatureEvent", "GlobalEvent", "Weapon", "Group", "Loot", "MonsterSpell",
	"string", "table", "math", "os"}

local function carregar(arquivo)
	local antes = {}
	-- constantes globais do TFS (numeros e textos registrados pelo motor): o Canary nao pode trocar o valor
	local globais = {}
	for k, v in pairs(_G) do
		if type(v) == "number" or type(v) == "string" or type(v) == "function" then globais[k] = v end
	end
	for _, nome in ipairs(CLASSES) do
		local t = rawget(_G, nome)
		if type(t) == "table" then
			antes[nome] = {}
			for k, v in pairs(t) do antes[nome][k] = v end
		end
	end
	local f, erro = loadfile(arquivo)
	local ok = f ~= nil
	if f then ok, erro = pcall(f) end
	if not ok then print("[Canary lib] " .. arquivo .. ": " .. tostring(erro)) end
	for k, v in pairs(globais) do
		if rawget(_G, k) ~= v then rawset(_G, k, v) end
	end
	-- o que o TFS ja tinha volta a ser o do TFS
	for nome, copia in pairs(antes) do
		local t = rawget(_G, nome)
		if type(t) == "table" then
			for k, v in pairs(copia) do
				if rawget(t, k) ~= v then rawset(t, k, v) end
			end
		end
	end
end

carregar("data/lib/canary/libs/functions/bit.lua")
carregar("data/lib/canary/libs/functions/bitwise_flags.lua")
carregar("data/lib/canary/libs/functions/boss_lever.lua")
carregar("data/lib/canary/libs/functions/combat.lua")
carregar("data/lib/canary/libs/functions/constants.lua")
carregar("data/lib/canary/libs/functions/container.lua")
carregar("data/lib/canary/libs/functions/creature.lua")
carregar("data/lib/canary/libs/functions/fs.lua")
carregar("data/lib/canary/libs/functions/functions.lua")
carregar("data/lib/canary/libs/functions/game.lua")
carregar("data/lib/canary/libs/functions/gematelier.lua")
carregar("data/lib/canary/libs/functions/item.lua")
carregar("data/lib/canary/libs/functions/itemtype.lua")
carregar("data/lib/canary/libs/functions/lever.lua")
carregar("data/lib/canary/libs/functions/modal_window_helper.lua")
carregar("data/lib/canary/libs/functions/monster.lua")
carregar("data/lib/canary/libs/functions/monstertype.lua")
carregar("data/lib/canary/libs/functions/party.lua")
carregar("data/lib/canary/libs/functions/player.lua")
carregar("data/lib/canary/libs/functions/position.lua")
carregar("data/lib/canary/libs/functions/pronouns.lua")
carregar("data/lib/canary/libs/functions/quests.lua")
carregar("data/lib/canary/libs/functions/queue.lua")
carregar("data/lib/canary/libs/functions/revscriptsys.lua")
carregar("data/lib/canary/libs/functions/set.lua")
carregar("data/lib/canary/libs/functions/spawn.lua")
carregar("data/lib/canary/libs/functions/spectators.lua")
carregar("data/lib/canary/libs/functions/string.lua")
carregar("data/lib/canary/libs/functions/tables.lua")
carregar("data/lib/canary/libs/functions/teleport.lua")
carregar("data/lib/canary/libs/functions/tile.lua")
carregar("data/lib/canary/libs/functions/vocation.lua")
carregar("data/lib/canary/libs/core/global_storage.lua")
carregar("data/lib/canary/libs/tables/doors.lua")
carregar("data/lib/canary/libs/tables/windows.lua")
carregar("data/lib/canary/libs/systems/blessing.lua")
carregar("data/lib/canary/libs/systems/concoctions.lua")
carregar("data/lib/canary/libs/systems/daily_reward.lua")
carregar("data/lib/canary/libs/systems/encounters.lua")
carregar("data/lib/canary/libs/systems/exaltation_forge.lua")
carregar("data/lib/canary/libs/systems/familiar.lua")
carregar("data/lib/canary/libs/systems/features.lua")
carregar("data/lib/canary/libs/systems/hazard.lua")
carregar("data/lib/canary/libs/systems/hireling.lua")
carregar("data/lib/canary/libs/systems/raids.lua")
carregar("data/lib/canary/libs/systems/reward_boss.lua")
carregar("data/lib/canary/libs/systems/vip.lua")
carregar("data/lib/canary/libs/systems/zones.lua")
carregar("data/lib/canary/otservbr/core/constants.lua")
carregar("data/lib/canary/otservbr/others/dawnport.lua")
carregar("data/lib/canary/otservbr/others/soulpit.lua")
carregar("data/lib/canary/otservbr/quests/quest.lua")
carregar("data/lib/canary/otservbr/quests/bigfoot_burden.lua")
carregar("data/lib/canary/otservbr/quests/demon_oak.lua")
carregar("data/lib/canary/otservbr/quests/grimvale.lua")
carregar("data/lib/canary/otservbr/quests/killing_in_the_name_of.lua")
carregar("data/lib/canary/otservbr/quests/soul_war.lua")
carregar("data/lib/canary/otservbr/quests/svargrond_arena.lua")
carregar("data/lib/canary/otservbr/quests/the_cursed_crystal.lua")
carregar("data/lib/canary/otservbr/quests/the_primal_ordeal.lua")
carregar("data/lib/canary/otservbr/quests/the_queen_of_the_banshees.lua")
carregar("data/lib/canary/otservbr/quests/their_masters_voice.lua")
carregar("data/lib/canary/otservbr/tables/teleport_item_destinations.lua")
carregar("data/lib/canary/otservbr/functions/players.lua")
