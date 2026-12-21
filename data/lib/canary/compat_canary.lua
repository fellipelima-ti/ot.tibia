-- Compatibilidade com os scripts do Canary (monstros, NPCs, quests) que usam nomes que o TFS 1.5 nao tem

DATA_DIRECTORY = DATA_DIRECTORY or "data"

-- tabela VOCATION do Canary (data/libs/functions/vocation.lua)
VOCATION = {
	ID = {
		NONE = 0,
		SORCERER = 1,
		DRUID = 2,
		PALADIN = 3,
		KNIGHT = 4,
		MASTER_SORCERER = 5,
		ELDER_DRUID = 6,
		ROYAL_PALADIN = 7,
		ELITE_KNIGHT = 8,
		MONK = 9,
		EXALTED_MONK = 10,
	},
	CLIENT_ID = {
		NONE = 0,
		KNIGHT = 1,
		PALADIN = 2,
		SORCERER = 3,
		DRUID = 4,
		MONK = 5,
		ELITE_KNIGHT = 11,
		ROYAL_PALADIN = 12,
		MASTER_SORCERER = 13,
		ELDER_DRUID = 14,
		EXALTED_MONK = 15,
	},
	BASE_ID = {
		NONE = 0,
		SORCERER = 1,
		DRUID = 2,
		PALADIN = 3,
		KNIGHT = 4,
		MONK = 9,
	},
}

-- feras primais do Hazard (Canary): o sistema de Hazard entra numa etapa futura; por enquanto o monstro so nasce normal
RegisterPrimalPackBeast = RegisterPrimalPackBeast or function() end

-- cidades do mapa global (Canary: data-otservbr-global/lib/tables/town.lua)
TOWNS_LIST = {
	DAWNPORT_TUTORIAL = 1,
	DAWNPORT = 2,
	ROOKGAARD = 3,
	ISLAND_OF_DESTINY = 4,
	AB_DENDRIEL = 5,
	CARLIN = 6,
	KAZORDOON = 7,
	THAIS = 8,
	VENORE = 9,
	ANKRAHMUN = 10,
	EDRON = 11,
	FARMINE = 12,
	DARASHIA = 13,
	LIBERTY_BAY = 14,
	PORT_HOPE = 15,
	SVARGROND = 16,
	YALAHAR = 17,
	GRAY_BEACH = 18,
	KRAILOS = 19,
	RATHLETON = 20,
	ROSHAMUUL = 21,
	ISSAVI = 22,
	EVENT_ROOM = 23,
	COBRA_BASTION = 24,
	BOUNAC = 25,
	FEYRIST = 26,

	BLUE_VALLEY = 33,
}

-- No Canary um valor global que nunca foi gravado vale -1 (no TFS vinha nil e quebrava comparacoes como "> 0")
if Game and Game.getStorageValue and not CANARY_STORAGE_GLOBAL_OK then
	CANARY_STORAGE_GLOBAL_OK = true
	local original = Game.getStorageValue
	Game.getStorageValue = function(key)
		local v = original(key)
		if v == nil then
			return -1
		end
		return v
	end
end

-- arma de arremesso (estrelas, lancas): no TFS 1.5 e uma arma de distancia
WEAPON_MISSILE = WEAPON_MISSILE or WEAPON_DISTANCE
