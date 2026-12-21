-- Tabelas e valores globais do Canary (data/global.lua dele) que os scripts usam. So entra o que ainda nao existe.
local function def(nome, valor)
	if _G[nome] == nil then _G[nome] = valor end
end

def("PARTY_PROTECTION", 1)
def("ADVANCED_SECURE_MODE", 1)
def("NORTH", DIRECTION_NORTH)
def("EAST", DIRECTION_EAST)
def("SOUTH", DIRECTION_SOUTH)
def("WEST", DIRECTION_WEST)
def("SOUTHWEST", DIRECTION_SOUTHWEST)
def("SOUTHEAST", DIRECTION_SOUTHEAST)
def("NORTHWEST", DIRECTION_NORTHWEST)
def("NORTHEAST", DIRECTION_NORTHEAST)
def("DIRECTIONS_TABLE", {DIRECTION_NORTH, DIRECTION_EAST, DIRECTION_SOUTH, DIRECTION_WEST, DIRECTION_SOUTHWEST,
	DIRECTION_SOUTHEAST, DIRECTION_NORTHWEST, DIRECTION_NORTHEAST})

def("SCHEDULE_LOOT_RATE", 100)
def("SCHEDULE_EXP_RATE", 100)
def("SCHEDULE_BOSS_LOOT_RATE", 100)
def("SCHEDULE_SKILL_RATE", 100)
def("SCHEDULE_SPAWN_RATE", 100)

def("PROPOSED_STATUS", 1)
def("MARRIED_STATUS", 2)
def("PROPACCEPT_STATUS", 3)
def("LOOK_MARRIAGE_DESCR", true)
def("ITEM_WEDDING_RING", 3004)
def("ITEM_ENGRAVED_WEDDING_RING", 9585)
def("SCARLETT_MAY_TRANSFORM", 0)
def("SCARLETT_MAY_DIE", 0)

def("ropeSpots", {386, 421, 386, 7762, 12202, 12936, 14238, 17238, 23363, 21965, 21966, 21967, 21968})
def("specialRopeSpots", {12935})
def("swimmingTiles", {629, 630, 631, 632, 633, 634, 4809, 4810, 4811, 4812, 4813, 4814})

def("GlobalBosses", {})
def("OnExerciseTraining", {})
def("NextUseStaminaTime", {})
def("NextUseXpStamina", {})
def("NextUseConcoctionTime", {})

def("FAMILIARSNAME", {"sorcerer familiar", "knight familiar", "druid familiar", "paladin familiar", "monk familiar"})
def("staminaBonus", {target = "Training Machine", period = 3 * 60 * 1000, bonus = 1, eventsTrainer = {}, eventsPz = {}})

-- liquidos do Tibia atual que o 8.60 nao tem
def("FLUID_INK", 18)
def("FLUID_CANDY", 19)
def("FLUID_CHOCOLATE", 20)
