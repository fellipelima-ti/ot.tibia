-- Monstros do Canary com mType.onSpawn (data/lib/compat/compat.lua guarda a funcao pelo nome do monstro)
local nascer = EventCallback
nascer.onSpawn = function(monster, position, startup, artificial)
	local f = CANARY_MONSTRO_SPAWN and CANARY_MONSTRO_SPAWN[monster:getName():lower()]
	if f then
		local ok, erro = pcall(f, monster, position)
		if not ok then
			print("[Warning - canary_monstros] onSpawn de " .. monster:getName() .. ": " .. tostring(erro))
		end
	end
	return true
end
nascer:register()
