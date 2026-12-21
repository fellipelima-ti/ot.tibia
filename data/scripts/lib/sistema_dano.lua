--[[
	Ganchos de dano entre jogador e monstro, usados pelos charms, Prey e imbuements.

	SISTEMA_DANO.ataque[#+1] = function(player, monstro, d) ... end   -- o jogador causa dano ao monstro
	SISTEMA_DANO.defesa[#+1] = function(player, monstro, d) ... end   -- o monstro causa dano ao jogador
	d = {p = dano principal, pt = tipo principal, s = dano secundario, st = tipo secundario, origem = ORIGIN_*}
	Os valores de dano sao positivos; a funcao muda d no lugar.
	SISTEMA_DANO.extra(...) causa um dano extra sem passar de novo pelos ganchos.
	Os eventos que chamam os ganchos ficam em data/scripts/sistemas/combate.lua.
]]

SISTEMA_DANO = SISTEMA_DANO or {ataque = {}, defesa = {}, dentro = false}

function SISTEMA_DANO.extra(origem, alvo, tipo, valor, efeito)
	if valor <= 0 then
		return
	end
	SISTEMA_DANO.dentro = true
	doTargetCombatHealth(origem and origem:getId() or 0, alvo, tipo, -valor, -valor, efeito or CONST_ME_NONE)
	SISTEMA_DANO.dentro = false
end
