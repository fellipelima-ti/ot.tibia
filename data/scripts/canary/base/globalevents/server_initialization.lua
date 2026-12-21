-- FolgaOt: a limpeza do banco no boot e feita pelo startup.lua do TFS (data/globalevents/scripts/startup.lua).
-- A versao do Canary apagava o historico do market e as guerras de guild pendentes e usava tabelas
-- que o nosso banco nao tem; aqui fica so o que e dos sistemas do Canary.

local function updateEventRates()
	if not EventsScheduler then
		return
	end
	local lootRate = EventsScheduler.getEventSLoot()
	if lootRate ~= 100 then
		SCHEDULE_LOOT_RATE = lootRate
	end
	local bossLootRate = EventsScheduler.getEventSBossLoot and EventsScheduler.getEventSBossLoot() or 100
	if bossLootRate ~= 100 then
		SCHEDULE_BOSS_LOOT_RATE = bossLootRate
	end
	local expRate = EventsScheduler.getEventSExp()
	if expRate ~= 100 then
		SCHEDULE_EXP_RATE = expRate
	end
	local skillRate = EventsScheduler.getEventSSkill()
	if skillRate ~= 100 then
		SCHEDULE_SKILL_RATE = skillRate
	end
	local spawnRate = EventsScheduler.getSpawnMonsterSchedule()
	if spawnRate ~= 100 then
		SCHEDULE_SPAWN_RATE = spawnRate
	end
end

local serverInitialization = GlobalEvent("Server Initialization")

function serverInitialization.onStartup()
	updateEventRates()
	if HirelingsInit then
		HirelingsInit()
	end
	return true
end

serverInitialization:register()
