-- Metodos de magia e de jogador do Canary que o TFS 1.5 nao tem.
-- Sons (castSound/impactSound) nao existem no protocolo 8.60; o "pz lock" fica sem efeito.
for _, metodo in ipairs({"castSound", "impactSound", "setPzLocked", "allowOnSelf"}) do
	if not Spell[metodo] then
		Spell[metodo] = function(self)
			return true
		end
	end
end

-- Harmonia do Monk (0 a 5): magias "builder" somam 1, magias "spender" gastam tudo e usam o bonus
-- (mesma conta do Canary: Player::getHarmonyBonus / buildHarmony / spendHarmony).
MONK = MONK or {harmonia = {}, virtude = {}, tipoMagia = setmetatable({}, {__mode = "k"})}

function Spell.monkSpellType(self, tipo)
	MONK.tipoMagia[self] = tipo
	return true
end

local function construirHarmonia(player, cargas)
	local id = player:getId()
	MONK.harmonia[id] = math.min(5, (MONK.harmonia[id] or 0) + (cargas or 1))
end

local function gastarHarmonia(player)
	local id = player:getId()
	MONK.harmonia[id] = 0
	if MONK.virtude[id] == Virtue_Harmony then
		construirHarmonia(player, 1)
	end
end

do
	local mt = rawgetmetatable("Spell")
	local anterior = mt.__newindex
	mt.__newindex = function(self, key, value)
		if key == "onCastSpell" and type(value) == "function" then
			local magia, original = self, value
			value = function(creature, variant, ...)
				local ok = original(creature, variant, ...)
				local tipo = MONK.tipoMagia[magia]
				if ok and tipo and tipo ~= MonkSpell_None and creature and creature:isPlayer() then
					if tipo == MonkSpell_Builder then
						construirHarmonia(creature, 1)
					elseif tipo == MonkSpell_Spender then
						gastarHarmonia(creature)
					end
				end
				return ok
			end
		end
		return anterior(self, key, value)
	end
end

function Player.getHarmony(self)
	return MONK.harmonia[self:getId()] or 0
end

function Player.fillHarmony(self)
	MONK.harmonia[self:getId()] = 5
	return true
end

function Player.setVirtue(self, virtude)
	MONK.virtude[self:getId()] = virtude
	return true
end

function Player.getVirtue(self)
	return MONK.virtude[self:getId()] or Virtue_None
end

function Player.getHarmonyDamage(self, minimo, maximo)
	local harmonia = self:getHarmony()
	if harmonia == 0 then
		return minimo, maximo
	end
	local base = 8
	if self:getVirtue() == Virtue_Harmony then
		base = base + 4
	end
	local bonus = 1 + base * (2 ^ (harmonia - 1)) / 100
	return minimo * bonus, maximo * bonus
end

-- dano/cura fixo pelo nivel (Player::calculateFlatDamageHealing do Canary)
function Player.calculateFlatDamageHealing(self)
	local level = self:getLevel()
	local acumulado, baseAtual, fator = 0, 0, 1 / 5
	local limite, passo, faixa = 500, 600, 1
	while level >= limite do
		baseAtual = limite
		fator = 1 / (5 + faixa)
		acumulado = acumulado + limite * (1 / (5 + faixa - 1))
		faixa = faixa + 1
		limite = limite + passo
		passo = passo + 100
	end
	return math.min(math.ceil(acumulado + (level - baseAtual) * fator), 65535)
end

-- Roda do Destino (Wheel of Destiny): o servidor nao tem, entao nenhuma magia recebe bonus dela
local semRoda = {
	upgradeSpellsWOD = 0, revelationStageWOD = 0, instantSkillWOD = false, getWheelSpellAdditionalArea = false,
	getWheelSpellAdditionalTarget = 0, getWheelSpellAdditionalDuration = 0,
}
for nome, valor in pairs(semRoda) do
	if not Player[nome] then
		Player[nome] = function() return valor end
	end
	if not Creature[nome] then
		Creature[nome] = function() return valor end
	end
end
for _, nome in ipairs({"onThinkWheelOfDestiny", "reloadData", "clearSpellCooldowns", "setSerene"}) do
	if not Player[nome] then
		Player[nome] = function() return true end
	end
end
if not Player.avatarTimer then
	function Player.avatarTimer(self, valor)
		local id = self:getId()
		MONK.avatar = MONK.avatar or {}
		if valor == nil then
			return MONK.avatar[id] or 0
		end
		MONK.avatar[id] = valor
		return true
	end
end
if not Creature.avatarTimer then
	Creature.avatarTimer = function(self, ...) local p = self:getPlayer() return p and p:avatarTimer(...) or 0 end
	Creature.reloadData = function() return true end
	Creature.revelationStageWOD = function() return 0 end
end
if not Position.removeMagicEffect then
	function Position.removeMagicEffect() return true end
end
if not Creature.changeTargetDistance then
	function Creature.changeTargetDistance() return true end
end
if not Item.setExpertPvpFieldContext then
	function Item.setExpertPvpFieldContext() return true end
end
if not MonsterType.isRewardBoss then
	function MonsterType.isRewardBoss(self)
		return self.isBoss and self:isBoss() or false
	end
end
if not MonsterType.familiar then
	function MonsterType.familiar(self)
		return self:getName():lower():find("familiar") ~= nil
	end
end
if not MonsterType.raceId then
	function MonsterType.raceId(self) return self.getRaceId and self:getRaceId() or 0 end
end
if not Player.isMonsterBestiaryUnlocked then
	function Player.isMonsterBestiaryUnlocked() return false end
end
