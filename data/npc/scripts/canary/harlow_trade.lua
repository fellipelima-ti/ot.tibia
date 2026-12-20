-- NPC do Canary (opentibiabr) importado por tools/importar_npcs_canary.py
-- roda pela camada data/npc/lib/canary_compat.lua
if not CanaryNpc then dofile("data/npc/lib/canary_compat.lua") end
local ambiente = CanaryNpc.ambiente()
local corpo = function()
local internalNpcName = "Harlow"
local npcType = Game.createNpcType(internalNpcName)
local npcConfig = {}

npcConfig.name = internalNpcName
npcConfig.description = internalNpcName

npcConfig.health = 100
npcConfig.maxHealth = npcConfig.health
npcConfig.walkInterval = 0
npcConfig.walkRadius = 2

npcConfig.outfit = {
	lookType = 151,
	lookHead = 116,
	lookBody = 77,
	lookLegs = 94,
	lookFeet = 97,
	lookAddons = 0,
}

npcConfig.flags = {
	floorchange = false,
	profession = "normal",
}
npcConfig.speechBubble = SPEECHBUBBLE_NORMAL

npcType:register(npcConfig)

end
setfenv(corpo, ambiente)
local ok, erro = pcall(corpo)
if not ok then print("[NPC Canary] Harlow: " .. tostring(erro)) end
CanaryNpc.ligar(ambiente)
