-- Chama os ganchos de SISTEMA_DANO (data/scripts/lib/sistema_dano.lua) quando um jogador e um monstro se ferem.

local function rodar(lista, player, monstro, primario, tipoP, secundario, tipoS, origem)
	if SISTEMA_DANO.dentro or #lista == 0 then
		return primario, tipoP, secundario, tipoS
	end
	if tipoP == COMBAT_HEALING or (primario <= 0 and secundario <= 0) then
		return primario, tipoP, secundario, tipoS
	end
	local d = {p = primario, pt = tipoP, s = secundario, st = tipoS, origem = origem}
	for _, f in ipairs(lista) do
		local ok, erro = pcall(f, player, monstro, d)
		if not ok then
			print("[Sistema de dano] " .. tostring(erro))
		end
	end
	return math.max(0, math.floor(d.p)), d.pt, math.max(0, math.floor(d.s)), d.st
end

local noMonstro = CreatureEvent("SistemaDanoMonstro")
function noMonstro.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	local player = attacker and attacker:isPlayer() and attacker or nil
	if not player and attacker and attacker:isMonster() and attacker:getMaster() and attacker:getMaster():isPlayer() then
		player = nil -- dano de invocacao nao recebe os bonus do jogador
	end
	if player and creature:isMonster() then
		local p, pt, s, st = rodar(SISTEMA_DANO.ataque, player, creature, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
		if TRACKER_HUNT and pt ~= COMBAT_HEALING then
			-- Analytics (sistemas/tracker_hunt.lua): o dano conta ate a vida que o monstro ainda tem
			local vida = creature:getHealth()
			local p2 = math.min(p, vida)
			TRACKER_HUNT.causado(player, p2, pt)
			TRACKER_HUNT.causado(player, math.min(s, vida - p2), st)
		end
		return p, pt, s, st
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
noMonstro:register()

local noJogador = CreatureEvent("SistemaDanoJogador")
function noJogador.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if attacker and attacker:isMonster() and creature:isPlayer() then
		local p, pt, s, st = rodar(SISTEMA_DANO.defesa, creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
		if TRACKER_HUNT and pt ~= COMBAT_HEALING then
			TRACKER_HUNT.recebido(creature, p, pt, attacker)
			TRACKER_HUNT.recebido(creature, s, st, attacker)
		end
		return p, pt, s, st
	end
	if TRACKER_HUNT and primaryType == COMBAT_HEALING and attacker and attacker:isPlayer() then
		-- cura que o jogador fez (nele ou em outro jogador): conta so o que encheu a vida
		TRACKER_HUNT.cura(attacker, math.min(primaryDamage, creature:getMaxHealth() - creature:getHealth()))
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
noJogador:register()

local nascer = EventCallback
nascer.onSpawn = function(monster, position, startup, artificial)
	monster:registerEvent("SistemaDanoMonstro")
	return true
end
nascer:register()

local entrar = CreatureEvent("SistemaDanoLogin")
function entrar.onLogin(player)
	player:registerEvent("SistemaDanoJogador")
	return true
end
entrar:register()
