--[[
	FolgaOt - base das tasks (!task), da missao do dia (!missao) e das tarefas de caca (!tarefa / janela do Prey)
	  folgaotAoAbater(funcao): a funcao(player, nomeMinusculo, monstro) roda para cada jogador que causou dano no
	    monstro que morreu (todo mundo que ajudou conta o abate);
	  folgaotDia(): numero do dia de hoje (muda a meia-noite);
	  folgaotSorteio(semente, n): numero de 1 a n sempre igual para a mesma semente (o mesmo o dia todo);
	  folgaotMonstrosDoMapa(minimo): monstros que nascem no mapa (pelo menos `minimo` lugares), sem bosses.
]]

local acoes = {}

function folgaotAoAbater(funcao)
	acoes[#acoes + 1] = funcao
end

function folgaotDia()
	local t = os.date("*t")
	return math.floor(os.time({year = t.year, month = t.month, day = t.day, hour = 12}) / 86400)
end

function folgaotSorteio(semente, n)
	local x = (semente * 2654435761) % 4294967296
	return math.floor(x / 65536) % n + 1
end

local nascem
function folgaotMonstrosDoMapa(minimo)
	if not nascem then
		nascem = {}
		local f = io.open("data/world/otservbr-spawn.xml", "r")
		if f then
			for nome in f:read("*a"):gmatch('<monster name="([^"]+)"') do
				nascem[nome:lower()] = (nascem[nome:lower()] or 0) + 1
			end
			f:close()
		end
	end
	local lista = {}
	for nome, qtd in pairs(nascem) do
		local mt = MonsterType(nome)
		if qtd >= (minimo or 1) and mt and not mt:isBoss() and mt:experience() > 0 and (mt:outfit().lookType or 0) > 0 then
			lista[#lista + 1] = {nome = mt:name(), exp = mt:experience()}
		end
	end
	table.sort(lista, function(a, b) return a.exp < b.exp or (a.exp == b.exp and a.nome < b.nome) end)
	return lista
end

local morte = CreatureEvent("FolgaOtAbate")
function morte.onDeath(creature, corpse, killer, mostDamageKiller, lastHitUnjustified, mostDamageUnjustified)
	if #acoes == 0 or creature:getMaster() then
		return true
	end
	local nome = creature:getName():lower()
	for cid in pairs(creature:getDamageMap()) do
		local player = Player(cid)
		if player then
			for _, f in ipairs(acoes) do
				local ok, erro = pcall(f, player, nome, creature)
				if not ok then
					print("[FolgaOt abates] " .. tostring(erro))
				end
			end
		end
	end
	return true
end
morte:register()

local nascer = EventCallback
nascer.onSpawn = function(monster, position, startup, artificial)
	monster:registerEvent("FolgaOtAbate")
	return true
end
nascer:register()
