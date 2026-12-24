--[[
	FolgaOt - Roda do Destino (Wheel of Destiny) do Tibia atual
	Do level 51 em diante, personagem promovido ganha 1 ponto por level para distribuir nas 36 fatias da roda (janela
	oficial do cliente; ponte no mod cliente/mods/folgaot_wheel, opcode 218). Os pontos so mudam em zona de protecao.
	Fatias e valores iguais aos do cliente (modules/game_wheel/classes/bonus.lua):
	  dedicacao (cada ponto): vida, mana e capacidade conforme a vocacao; mitigacao 0,03% de dano a menos por ponto;
	  conviccao (fatia cheia): +1 nas skills da vocacao, roubo de vida 0,75% e roubo de mana 0,25% do dano causado.
	Revelacao (fase 2, valores do Canary): cada dominio com 250/500/1000 pontos chega ao estagio 1/2/3 e da +4/+9/+20 de
	dano (e cura) e a habilidade do dominio: verde Gift of Life (sobrevive a um golpe fatal, cura 20/25/30% da vida, recarga
	30/20/10 h); vermelho Executioner's Throw / Divine Grenade / Great Death Beam (Beam Mastery) / Blessing of the Grove /
	Spiritual Outburst; azul Combat Mastery / Divine Empowerment / Drain Body / Twin Burst (Ice e Terra Burst) / Ascetic;
	roxo Avatar of Steel/Light/Storm/Nature/Balance (5/10/15% menos dano recebido e 5/10/15% mais dano enquanto ativo).
	As magias de revelacao (needLearn) sao aprendidas e esquecidas conforme o estagio.
	Magias melhoradas (fatias "spell" cheias, grau 1 e 2): +% de dano, roubo de vida/mana da magia, mana mais barata, alvo
	extra, area maior e duracao (as magias do Canary perguntam com upgradeSpellsWOD e getWheelSpellAdditional*).
	Gemas (vessel): data/scripts/sistemas/roda_gemas.lua (RODA_OT.efeitosGemas soma os efeitos aqui).
	Fase 3: recarga menor nas magias melhoradas e os especiais de cada vocacao (special_1 e special_2), veja abaixo.
	Dados: KV do personagem (scoped "roda": "pontos", "cap" e "giftOfLife").
]]

local OPCODE = 218
local SUBID = 47700

-- [indice 1..36] = {max, dedicacao, conviccao}
local FATIAS = {
	{200, "lifemana", "special_1", 1}, {150, "mitigation", "manaleech", 1}, {100, "health", "vessel", 1}, {100, "mana", "skill", 2},
	{150, "health", "vessel", 2}, {200, "lifemana", "spell_1", 2}, {150, "mitigation", "vessel", 1}, {100, "health", "spell_2", 1},
	{75, "mana", "lifeleech", 1}, {75, "capacity", "vessel", 2}, {100, "mana", "spell_3", 2}, {150, "health", "manaleech", 2},
	{100, "health", "spell_4", 1}, {75, "mana", "skill", 1}, {50, "capacity", "vessel", 1}, {50, "mitigation", "spell_5", 2},
	{75, "capacity", "lifeleech", 2}, {100, "mana", "vessel", 2}, {100, "mitigation", "vessel", 3}, {75, "health", "manaleech", 3},
	{50, "mana", "spell_1", 3}, {50, "health", "vessel", 4}, {75, "mitigation", "skill", 4}, {100, "capacity", "spell_2", 4},
	{150, "capacity", "lifeleech", 3}, {100, "mitigation", "spell_3", 3}, {75, "health", "vessel", 3}, {75, "mitigation", "manaleech", 4},
	{100, "capacity", "spell_4", 4}, {150, "mana", "vessel", 4}, {200, "lifemana", "spell_5", 3}, {150, "capacity", "vessel", 3},
	{100, "mitigation", "skill", 3}, {100, "capacity", "vessel", 4}, {150, "mana", "lifeleech", 4}, {200, "lifemana", "special_2", 4},
}

-- vocacao da roda (numeracao do cliente): 1 knight, 2 paladin, 3 sorcerer, 4 druid, 5 monk
local VIDA = {3, 2, 1, 1, 2}
local MANA = {1, 3, 6, 6, 2}
local CAP = {5, 4, 2, 2, 5}
local MITIGACAO, ROUBO_VIDA, ROUBO_MANA = 0.03, 0.75, 0.25
local SKILLS = {
	{CONDITION_PARAM_SKILL_SWORD, CONDITION_PARAM_SKILL_AXE, CONDITION_PARAM_SKILL_CLUB},
	{CONDITION_PARAM_SKILL_DISTANCE},
	{CONDITION_PARAM_STAT_MAGICPOINTS},
	{CONDITION_PARAM_STAT_MAGICPOINTS},
	{CONDITION_PARAM_SKILL_FIST},
}

RODA_OT = {ativos = {}} -- [guid] = {mitigacao, rouboVida, rouboMana, estagios, graus, revelacao, danoCura}

-- revelacao de cada dominio por vocacao (1 knight, 2 paladin, 3 sorcerer, 4 druid, 5 monk) e as magias que ela ensina
local REVELACAO = {
	[1] = {"Gift of Life", "Gift of Life", "Gift of Life", "Gift of Life", "Gift of Life"},
	[2] = {"Executioner's Throw", "Divine Grenade", "Beam Mastery", "Blessing of the Grove", "Spiritual Outburst"},
	[3] = {"Combat Mastery", "Divine Empowerment", "Drain Body", "Twin Burst", "Ascetic"},
	[4] = {"Avatar of Steel", "Avatar of Light", "Avatar of Storm", "Avatar of Nature", "Avatar of Balance"},
}
local ENSINA = {
	["Executioner's Throw"] = {"Executioner's Throw"}, ["Divine Grenade"] = {"Divine Grenade"},
	["Beam Mastery"] = {"Great Death Beam"}, ["Spiritual Outburst"] = {"Spiritual Outburst"},
	["Divine Empowerment"] = {"Divine Empowerment"}, ["Twin Burst"] = {"Ice Burst", "Terra Burst"},
	["Avatar of Steel"] = {"Avatar of Steel"}, ["Avatar of Light"] = {"Avatar of Light"}, ["Avatar of Storm"] = {"Avatar of Storm"},
	["Avatar of Nature"] = {"Avatar of Nature"}, ["Avatar of Balance"] = {"Avatar of Balance"},
}
local ESTAGIO_PONTOS = {250, 500, 1000}
local ESTAGIO_DANO = {4, 9, 20}
local GIFT_CURA = {20, 25, 30}
local GIFT_RECARGA = {30 * 3600, 20 * 3600, 10 * 3600}
local AVATAR = {5, 10, 15}

-- magias melhoradas pela roda: spell_1..spell_5 de cada vocacao e o efeito em cada grau (valores do Canary)
local MAGIAS_RODA = {
	{"Front Sweep", "Groundshaker", "Chivalrous Challenge", "Intense Wound Cleansing", "Fierce Berserk"},
	{"Sharpshooter", "Strong Ethereal Spear", "Divine Dazzle", "Swift Foot", "Divine Caldera"},
	{"Magic Shield", "Sap Strength", "Energy Wave", "Great Fire Wave", "Any_Focus_Mage_Spell"},
	{"Strong Ice Wave", "Mass Healing", "Nature's Embrace", "Terra Wave", "Heal Friend"},
	{"Mass Spirit Mend", "Mystic Repulse", "Chained Penance", "Flurry of Blows", "Sweeping Takedown"},
}
-- [magia] = {[grau] = {dano %, rouboVida %, rouboMana %, manaMenos %, alvo, area, duracao}}
local EFEITOS = {
	["Front Sweep"] = {{rv = 5}, {dano = 14}}, ["Groundshaker"] = {{dano = 12.5}, {cd = 2}},
	["Chivalrous Challenge"] = {{mana = 20}, {alvo = 1}}, ["Intense Wound Cleansing"] = {{}, {cd = 300}},
	["Fierce Berserk"] = {{mana = 30}, {dano = 10}},
	["Sharpshooter"] = {{}, {cd = 6}}, ["Strong Ethereal Spear"] = {{cd = 2}, {dano = 38}},
	["Divine Dazzle"] = {{alvo = 1}, {duracao = 4, cd = 4}}, ["Swift Foot"] = {{}, {}},
	["Divine Caldera"] = {{mana = 20}, {dano = 8.5}},
	["Magic Shield"] = {{}, {cd = 4}}, ["Sap Strength"] = {{area = true}, {cd = 6}}, ["Energy Wave"] = {{dano = 5}, {area = true}},
	["Great Fire Wave"] = {{}, {dano = 5}}, ["Any_Focus_Mage_Spell"] = {{dano = 5}, {}},
	["Strong Ice Wave"] = {{rm = 3}, {dano = 10}}, ["Mass Healing"] = {{}, {area = true}}, ["Nature's Embrace"] = {{}, {cd = 10}},
	["Terra Wave"] = {{dano = 6.5}, {rv = 5}}, ["Heal Friend"] = {{mana = 10}, {}},
	["Mass Spirit Mend"] = {{}, {area = true}}, ["Mystic Repulse"] = {{}, {dano = 40}},
	["Chained Penance"] = {{alvo = 1}, {alvo = 2}}, ["Flurry of Blows"] = {{rv = 5}, {dano = 12}},
	["Sweeping Takedown"] = {{rm = 3}, {}},
}

local function efeitoMagia(guid, nome, campo)
	local a = RODA_OT.ativos[guid]
	local grau = a and a.graus and a.graus[nome] or 0
	local e = EFEITOS[nome]
	if grau <= 0 or not e then
		return nil
	end
	local total
	for g = 1, grau do
		local v = e[g] and e[g][campo]
		if v ~= nil then
			if type(v) == "boolean" then total = v else total = (total or 0) + v end
		end
	end
	return total
end

local function vocacaoRoda(player)
	local voc = player:getVocation()
	local id = voc:getId()
	local base = voc:getDemotion() and voc:getDemotion():getId() or id
	local promovido = voc:getDemotion() ~= nil
	local mapa = {[4] = 1, [3] = 2, [1] = 3, [2] = 4, [9] = 5}
	return mapa[base] or 0, promovido
end

local function pontosDisponiveis(player)
	local _, promovido = vocacaoRoda(player)
	if not promovido or player:getLevel() < 51 then
		return 0
	end
	return player:getLevel() - 50
end

local function lerPontos(player)
	local t = {}
	local texto = player:kv():scoped("roda"):get("pontos") or ""
	for n in tostring(texto):gmatch("%-?%d+") do
		t[#t + 1] = tonumber(n)
	end
	for i = 1, 36 do
		t[i] = math.max(0, math.min(t[i] or 0, FATIAS[i][1]))
	end
	return t
end

local function gravarPontos(player, t)
	player:kv():scoped("roda"):set("pontos", table.concat(t, ","))
end

local function soma(t)
	local s = 0
	for i = 1, 36 do s = s + (t[i] or 0) end
	return s
end

-- aplica os bonus dos pontos gravados
local function aplicar(player)
	local voc = vocacaoRoda(player)
	local pts = lerPontos(player)
	if soma(pts) > pontosDisponiveis(player) then
		-- perdeu level (ou a promocao): a roda volta a zero
		pts = {}
		for i = 1, 36 do pts[i] = 0 end
		gravarPontos(player, pts)
		if pontosDisponiveis(player) > 0 or soma(lerPontos(player)) > 0 then
			player:sendTextMessage(MESSAGE_INFO_DESCR, "[Roda do Destino] Seus pontos passaram do que o seu level permite: a roda foi zerada. Distribua de novo.")
		end
	end
	local vida, mana, cap, mitig, skill, rv, rm = 0, 0, 0, 0, 0, 0, 0
	for i, f in ipairs(FATIAS) do
		local p = pts[i]
		if voc > 0 and p > 0 then
			local d = f[2]
			if d == "lifemana" then vida = vida + p * VIDA[voc]; mana = mana + p * MANA[voc]
			elseif d == "health" then vida = vida + p * VIDA[voc]
			elseif d == "mana" then mana = mana + p * MANA[voc]
			elseif d == "capacity" then cap = cap + p * CAP[voc]
			elseif d == "mitigation" then mitig = mitig + p * MITIGACAO
			end
			if p >= f[1] then
				local c = f[3]
				if c == "skill" then skill = skill + 1
				elseif c == "lifeleech" then rv = rv + ROUBO_VIDA
				elseif c == "manaleech" then rm = rm + ROUBO_MANA
				end
			end
		end
	end

	-- gemas equipadas (roda_gemas.lua)
	local gem = RODA_OT.efeitosGemas and RODA_OT.efeitosGemas(player, voc, pts, FATIAS) or nil
	if gem then
		vida = vida + math.floor(gem.vida)
		mana = mana + math.floor(gem.mana)
		cap = cap + math.floor(gem.cap)
		mitig = mitig * (1 + gem.mitigMult / 100)
		rv = rv + gem.rv
		rm = rm + gem.rm
	end

	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, SUBID)
	if vida > 0 or mana > 0 or skill > 0 then
		local c = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
		c:setParameter(CONDITION_PARAM_SUBID, SUBID)
		c:setParameter(CONDITION_PARAM_TICKS, -1)
		if vida > 0 then c:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTS, vida) end
		if mana > 0 then c:setParameter(CONDITION_PARAM_STAT_MAXMANAPOINTS, mana) end
		if skill > 0 and SKILLS[voc] then
			for _, param in ipairs(SKILLS[voc]) do
				c:setParameter(param, skill)
			end
		end
		player:addCondition(c)
	end

	-- capacidade: soma na base do personagem (a diferenca do que ja tinha sido dado)
	local kv = player:kv():scoped("roda")
	local antes = tonumber(kv:get("cap")) or 0
	local agora = cap * 100
	if agora ~= antes then
		player:setCapacity(player:getCapacity() - antes + agora)
		kv:set("cap", agora)
	end

	-- estagios de revelacao de cada dominio
	local porDominio = {0, 0, 0, 0}
	for i, f in ipairs(FATIAS) do
		porDominio[f[4]] = porDominio[f[4]] + pts[i]
	end
	if gem then
		for d = 1, 4 do porDominio[d] = porDominio[d] + math.floor(gem.revelacao[d] or 0) end
	end
	local estagios, revelacao, danoCura = {}, {}, 0
	for d = 1, 4 do
		local e = 0
		for n, minimo in ipairs(ESTAGIO_PONTOS) do
			if porDominio[d] >= minimo then e = n end
		end
		estagios[d] = voc > 0 and e or 0
		if estagios[d] > 0 then
			revelacao[REVELACAO[d][voc]] = estagios[d]
			danoCura = danoCura + ESTAGIO_DANO[estagios[d]]
		end
	end
	-- magias de revelacao: aprende as do estagio alcancado e esquece as outras
	for d = 1, 4 do
		for v = 1, 5 do
			local nome = REVELACAO[d][v]
			for _, magia in ipairs(ENSINA[nome] or {}) do
				local deve = v == voc and (revelacao[nome] or 0) > 0
				if deve and not player:hasLearnedSpell(magia) then
					player:learnSpell(magia)
				elseif not deve and v == voc and player:hasLearnedSpell(magia) then
					player:forgetSpell(magia)
				end
			end
		end
	end
	-- grau das magias melhoradas: quantas fatias "spell_N" estao cheias
	local graus = {}
	if voc > 0 then
		for i, f in ipairs(FATIAS) do
			local n = tonumber(f[3]:match("^spell_(%d)$"))
			if n and pts[i] >= f[1] then
				local nome = MAGIAS_RODA[voc][n]
				graus[nome] = math.min(2, (graus[nome] or 0) + 1)
			end
		end
	end
	-- especiais: fatias special_1 e special_2 cheias
	local especiais = {}
	if voc > 0 then
		for i, f in ipairs(FATIAS) do
			local n = tonumber(f[3]:match("^special_(%d)$"))
			if n and pts[i] >= f[1] then
				especiais[n] = true
			end
		end
	end
	RODA_OT.ativos[player:getGuid()] = {mitigacao = mitig, rouboVida = rv, rouboMana = rm, estagios = estagios,
		revelacao = revelacao, graus = graus, danoCura = danoCura, gema = gem, voc = voc, especiais = especiais}
	return {vida = vida, mana = mana, cap = cap, mitigacao = mitig, skill = skill, rouboVida = rv, rouboMana = rm,
		estagios = estagios, revelacao = revelacao, graus = graus, danoCura = danoCura}
end
RODA_OT.aplicar = aplicar

local function naZonaSegura(player)
	local tile = Tile(player:getPosition())
	return tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)
end

local function enviarEstado(player)
	local voc, promovido = vocacaoRoda(player)
	local dados = {
		vocacao = (promovido and player:getLevel() >= 51) and voc or 0,
		pontos = pontosDisponiveis(player),
		investidos = lerPontos(player),
		mudar = naZonaSegura(player) and 1 or 0,
	}
	if RODA_OT.estadoGemas then
		dados.gemas = RODA_OT.estadoGemas(player)
	end
	enviarJanela(player, OPCODE, "estado", dados)
end

JANELAS_OT[OPCODE] = function(player, acao, d)
	if acao == "abrir" then
		enviarEstado(player)
	elseif acao == "gema" then
		if RODA_OT.acaoGema then
			RODA_OT.acaoGema(player, d.acao, d.param, d.pos)
		end
		enviarEstado(player)
	elseif acao == "aplicar" then
		if not naZonaSegura(player) then
			player:sendCancelMessage("A Roda do Destino so muda em zona de protecao (templo, depot, casa...).")
			enviarEstado(player)
			return
		end
		local novos = {}
		local lista = type(d.investidos) == "table" and d.investidos or {}
		for i = 1, 36 do
			local v = math.floor(tonumber(lista[i] or lista[tostring(i)]) or 0)
			if v < 0 or v > FATIAS[i][1] then
				player:sendCancelMessage("Pontos invalidos na roda.")
				enviarEstado(player)
				return
			end
			novos[i] = v
		end
		if soma(novos) > pontosDisponiveis(player) then
			player:sendCancelMessage(string.format("Voce so tem %d pontos para distribuir.", pontosDisponiveis(player)))
			enviarEstado(player)
			return
		end
		gravarPontos(player, novos)
		if RODA_OT.equiparGemas and type(d.gemas) == "table" then
			RODA_OT.equiparGemas(player, d.gemas)
		end
		local b = aplicar(player)
		player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
		local rev = {}
		for nome, e in pairs(b.revelacao) do rev[#rev + 1] = nome .. " " .. e end
		local mg = {}
		for nome, g in pairs(b.graus) do mg[#mg + 1] = nome .. " " .. g end
		if #rev > 0 or #mg > 0 then
			player:sendTextMessage(MESSAGE_INFO_DESCR, "[Roda do Destino] " ..
				(#rev > 0 and ("Revelacao: " .. table.concat(rev, ", ") .. string.format(" (+%d de dano). ", b.danoCura)) or "") ..
				(#mg > 0 and ("Magias melhoradas (grau): " .. table.concat(mg, ", ") .. ".") or ""))
		end
		player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
			"[Roda do Destino] Pontos aplicados (%d de %d): +%d vida, +%d mana, +%d de capacidade, %.2f%% de mitigacao, +%d skill, %.2f%% de roubo de vida, %.2f%% de roubo de mana.",
			soma(novos), pontosDisponiveis(player), b.vida, b.mana, b.cap, b.mitigacao, b.skill, b.rouboVida, b.rouboMana))
		enviarEstado(player)
	end
end

-- avatar ativo (a magia de avatar marca o tempo em player:avatarTimer)
local function estagioAvatar(player, a)
	if not a or not a.revelacao or not player.avatarTimer then
		return 0
	end
	local fim = tonumber(player:avatarTimer()) or 0
	if fim <= os.time() * 1000 then
		return 0
	end
	for nome, e in pairs(a.revelacao) do
		if nome:find("^Avatar of") then return e end
	end
	return 0
end

-- magia que o jogador esta lancando agora (para as melhorias de magia da roda)
local lancando = {}

-- mitigacao, avatar e Gift of Life (dano recebido de monstros)
SISTEMA_DANO.defesa[#SISTEMA_DANO.defesa + 1] = function(player, monstro, d)
	local a = RODA_OT.ativos[player:getGuid()]
	if not a then
		return
	end
	local g = a.gema
	if g then
		if (g.esquiva or 0) > 0 and math.random(10000) <= g.esquiva * 100 then
			d.p, d.s = 0, 0
			player:getPosition():sendMagicEffect(CONST_ME_BLOCKHIT)
			return
		end
		if g.res[d.pt] then d.p = d.p * (1 - math.min(g.res[d.pt], 80) / 100) end
		if d.s > 0 and g.res[d.st] then d.s = d.s * (1 - math.min(g.res[d.st], 80) / 100) end
	end
	local reducao = math.min(a.mitigacao or 0, 50)
	local av = estagioAvatar(player, a)
	if av > 0 then
		reducao = reducao + AVATAR[av]
	end
	if reducao > 0 then
		local f = 1 - math.min(reducao, 80) / 100
		d.p = d.p * f
		d.s = d.s * f
	end
	-- Gift of Life: o golpe que mataria deixa o jogador vivo e cura parte da vida
	local gift = a.revelacao and a.revelacao["Gift of Life"] or 0
	if gift > 0 and d.p + d.s >= player:getHealth() then
		local kv = player:kv():scoped("roda")
		if (tonumber(kv:get("giftOfLife")) or 0) <= os.time() then
			kv:set("giftOfLife", os.time() + GIFT_RECARGA[gift])
			local cura = math.floor(player:getMaxHealth() * GIFT_CURA[gift] / 100)
			d.p = math.max(0, player:getHealth() - 1)
			d.s = 0
			local cid = player:getId()
			addEvent(function()
				local p = Player(cid)
				if p then
					p:addHealth(cura)
					p:getPosition():sendMagicEffect(CONST_ME_WATER_DROP or CONST_ME_MAGIC_BLUE)
					p:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
						"Por pouco! O Gift of Life da Roda do Destino salvou voce (+%d de vida). Proximo em %d horas.", cura, GIFT_RECARGA[gift] / 3600))
				end
			end, 0)
		end
	end
end

SISTEMA_DANO.ataque[#SISTEMA_DANO.ataque + 1] = function(player, monstro, d)
	local guid = player:getGuid()
	local a = RODA_OT.ativos[guid]
	if not a then
		return
	end
	-- revelacao: dano fixo a mais; avatar: % a mais; magia melhorada: % a mais
	local mult = 1
	local av = estagioAvatar(player, a)
	if av > 0 then mult = mult + AVATAR[av] / 100 end
	local magia = lancando[player:getId()]
	local rvMagia, rmMagia = 0, 0
	if magia then
		mult = mult + (efeitoMagia(guid, magia, "dano") or 0) / 100
		if magia ~= "Any_Focus_Mage_Spell" and (efeitoMagia(guid, "Any_Focus_Mage_Spell", "dano") or 0) > 0 and RODA_OT.magiaFoco and RODA_OT.magiaFoco[magia] then
			mult = mult + efeitoMagia(guid, "Any_Focus_Mage_Spell", "dano") / 100
		end
		rvMagia = efeitoMagia(guid, magia, "rv") or 0
		rmMagia = efeitoMagia(guid, magia, "rm") or 0
	end
	local g = a.gema
	if g then
		local critico = g.critico or 0
		if magia and g.magias[magia] then
			mult = mult + (g.magias[magia].dano or 0) / 100
			critico = critico + (g.magias[magia].critico or 0)
		end
		-- dano critico das gemas: 10% de chance de somar o critico
		if critico > 0 and math.random(100) <= 10 then
			mult = mult + critico / 100
		end
	end
	if d.p > 0 then
		d.p = d.p * mult + (a.danoCura or 0)
	end
	if d.s > 0 then
		d.s = d.s * mult
	end
	local total = (d.p or 0) + (d.s or 0)
	local vida = math.floor(total * ((a.rouboVida or 0) + rvMagia) / 100)
	local mana = math.floor(total * ((a.rouboMana or 0) + rmMagia) / 100)
	if vida > 0 then player:addHealth(vida) end
	if mana > 0 then player:addMana(mana) end
end

-- as magias das focus (sorcerer): Any_Focus_Mage_Spell
RODA_OT.magiaFoco = {["Great Fire Wave"] = true, ["Hell's Core"] = true, ["Rage of the Skies"] = true, ["Great Energy Beam"] = true}

-- embrulha o onCastSpell de cada magia: guarda qual magia esta saindo (para o dano e o roubo da magia) e devolve a
-- mana que a roda deixa mais barata
-- O spell:register() move a magia para dentro do servidor e o objeto do script deixa de valer: magia:name() falha
-- na hora de lancar. Por isso o nome, o id, a mana e a runa sao guardados quando a magia e configurada.
local dadosMagia = setmetatable({}, {__mode = "k"}) -- objeto da magia -> {nome, id, mana, runa}
do
	for campo, chave in pairs({name = "nome", id = "id", mana = "mana", runeId = "runa", cooldown = "recarga"}) do
		local original = Spell[campo]
		if original then
			Spell[campo] = function(self, valor, ...)
				if valor ~= nil then
					local d = dadosMagia[self]
					if not d then
						d = {}
						dadosMagia[self] = d
					end
					d[chave] = valor
				end
				return original(self, valor, ...)
			end
		end
	end
end
RODA_OT.dadosMagia = dadosMagia

do
	local mt = rawgetmetatable("Spell")
	local anterior = mt.__newindex
	mt.__newindex = function(self, key, value)
		if key == "onCastSpell" and type(value) == "function" then
			local magia, original = self, value
			local d = dadosMagia[magia]
			if not d then
				d = {}
				dadosMagia[magia] = d
			end
			value = function(creature, variant, ...)
				local player = creature and creature:isPlayer() and creature or nil
				if not player then
					return original(creature, variant, ...)
				end
				local nome = d.nome
				local id = player:getId()
				lancando[id] = nome
				RODA_OT.runa[id] = tonumber(d.runa) and tonumber(d.runa) > 0 or nil
				local r = original(creature, variant, ...)
				lancando[id] = nil
				RODA_OT.runa[id] = nil
				if r and nome then
					RODA_OT.depoisDeLancar(player, d, nome)
				end
				if r and nome then
					local menos = efeitoMagia(player:getGuid(), nome, "mana") or 0
					if menos > 0 then
						local custo = tonumber(d.mana) or 0
						if custo > 0 then
							player:addMana(math.floor(custo * menos / 100))
						end
					end
				end
				return r
			end
		end
		return anterior(self, key, value)
	end
end

-- ============ fase 3: recarga das magias melhoradas e os especiais da roda ============
-- especiais (texto da roda do cliente): [vocacao] = {special_1, special_2}
--   knight: Battle Instinct (+6 escudo e +1 melee por criatura colada, de 5 a 8) / Battle Healing (cura por criatura
--           desafiada, pelo escudo; dobro abaixo de 60% de vida, triplo abaixo de 30%)
--   paladin: Positional Tactics (+3 distancia sem monstro colado; senao +3 magic level) / Ballistic Mastery (+2% de
--           dano com arco)
--   sorcerer: Runic Mastery (runa: 25% de chance de +10% de magic level, aqui +15% no dano da runa) / Focus Mastery
--           (+35% no proximo dano de magia ate 12 s depois de uma magia de foco)
--   druid: Healing Link (curar alguem com Nature's Embrace ou Heal Friend cura voce em 10% do que curou) / Runic Mastery
RODA_OT.runa = {}
local foco = {}
local SUBID_ESPECIAL = SUBID + 10
local FOCO_MAGIAS = {["Expose Weakness"] = true, ["Sap Strength"] = true}
local DESAFIO_MAGIAS = {["Challenge"] = true, ["Chivalrous Challenge"] = true}

local function temEspecial(a, voc, n)
	return a and a.voc == voc and a.especiais and a.especiais[n]
end

function RODA_OT.depoisDeLancar(player, magia, nome)
	local guid, id = player:getGuid(), player:getId()
	local a = RODA_OT.ativos[guid]
	if not a then
		return
	end
	-- recarga menor: o servidor poe a recarga depois desta funcao (Player::comecarRecarga); ajusta logo em seguida
	local cd = efeitoMagia(guid, nome, "cd") or 0
	local normal = tonumber(magia.recarga) or 0
	if cd > 0 and normal > 0 then
		addEvent(function(pid, n, ms)
			local p = Player(pid)
			if p then
				p:recargaMagia(n, ms)
			end
		end, 0, id, nome, math.max(1000, normal - cd * 1000))
	end
	-- Battle Healing (knight, special_2)
	if temEspecial(a, 1, 2) and DESAFIO_MAGIAS[nome] then
		local n = 0
		for _, c in ipairs(Game.getSpectators(player:getPosition(), false, false, 2, 2, 2, 2)) do
			if c:isMonster() and not c:getMaster() then n = n + 1 end
		end
		if n > 0 then
			local cura = n * math.max(1, player:getEffectiveSkillLevel(SKILL_SHIELD))
			local pct = player:getHealth() / math.max(1, player:getMaxHealth())
			if pct < 0.3 then cura = cura * 3 elseif pct < 0.6 then cura = cura * 2 end
			player:addHealth(cura)
		end
	end
	-- Focus Mastery (sorcerer, special_2): a proxima magia de dano em 12 s sai 35% mais forte
	if temEspecial(a, 3, 2) and FOCO_MAGIAS[nome] then
		foco[id] = os.time() + 12
	end
end

-- dano: Runic Mastery, Ballistic Mastery e Focus Mastery
SISTEMA_DANO.ataque[#SISTEMA_DANO.ataque + 1] = function(player, monstro, d)
	local a = RODA_OT.ativos[player:getGuid()]
	if not a then
		return
	end
	local id, mult = player:getId(), 1
	if RODA_OT.runa[id] and (temEspecial(a, 3, 1) or temEspecial(a, 4, 2)) and math.random(100) <= 25 then
		mult = mult + 0.15
	end
	if temEspecial(a, 2, 2) then
		local arma = player:getSlotItem(CONST_SLOT_LEFT) or player:getSlotItem(CONST_SLOT_RIGHT)
		local nome = arma and arma:getName():lower() or ""
		if nome:find("bow") and not nome:find("crossbow") then
			mult = mult + 0.02
		end
	end
	local magia = lancando[id]
	if magia and foco[id] and temEspecial(a, 3, 2) and not FOCO_MAGIAS[magia] then
		if os.time() <= foco[id] then
			mult = mult + 0.35
		end
		foco[id] = nil
	end
	if mult > 1 then
		d.p = d.p * mult
		d.s = d.s * mult
	end
end

-- Battle Instinct (knight, special_1) e Positional Tactics (paladin, special_1): conferidos a cada 2 segundos
local function bonusPosicao(player, a)
	local colados = 0
	for _, c in ipairs(Game.getSpectators(player:getPosition(), false, false, 1, 1, 1, 1)) do
		if c:isMonster() and not c:getMaster() then colados = colados + 1 end
	end
	local cond = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
	cond:setParameter(CONDITION_PARAM_SUBID, SUBID_ESPECIAL)
	cond:setParameter(CONDITION_PARAM_TICKS, 3000)
	if temEspecial(a, 1, 1) then
		if colados < 5 then
			player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, SUBID_ESPECIAL)
			return
		end
		local b = math.min(colados, 8) - 4
		cond:setParameter(CONDITION_PARAM_SKILL_SHIELD, 6 * b)
		cond:setParameter(CONDITION_PARAM_SKILL_MELEE, b)
	elseif temEspecial(a, 2, 1) then
		if colados == 0 then
			cond:setParameter(CONDITION_PARAM_SKILL_DISTANCE, 3)
		else
			cond:setParameter(CONDITION_PARAM_STAT_MAGICPOINTS, 3)
		end
	else
		return
	end
	player:addCondition(cond)
end

local especiaisRelogio = GlobalEvent("RodaEspeciais")
function especiaisRelogio.onThink(interval)
	for guid, a in pairs(RODA_OT.ativos) do
		if temEspecial(a, 1, 1) or temEspecial(a, 2, 1) then
			local player = Player(guid)
			if player then
				bonusPosicao(player, a)
			end
		end
	end
	return true
end
especiaisRelogio:interval(2000)
especiaisRelogio:register()

-- Healing Link (druid, special_1): curar outra pessoa com Nature's Embrace ou Heal Friend cura voce em 10%
local curaLink = CreatureEvent("RodaHealingLink")
function curaLink.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	if primaryType == COMBAT_HEALING and attacker and attacker:isPlayer() and attacker ~= creature then
		local magia = lancando[attacker:getId()]
		if (magia == "Nature's Embrace" or magia == "Heal Friend") and temEspecial(RODA_OT.ativos[attacker:getGuid()], 4, 1) then
			local parte = math.floor(math.abs(primaryDamage) * 0.1)
			if parte > 0 then
				addEvent(function(pid, v) local p = Player(pid) if p then p:addHealth(v) end end, 0, attacker:getId(), parte)
			end
		end
	end
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end
curaLink:register()

local curaLinkLogin = CreatureEvent("RodaHealingLinkLogin")
function curaLinkLogin.onLogin(player)
	player:registerEvent("RodaHealingLink")
	return true
end
curaLinkLogin:register()

-- as magias do Canary perguntam a roda por estas funcoes (antes eram so stubs em data/scripts/lib/canary_magias.lua)
function Player.revelationStageWOD(self, nome)
	local a = RODA_OT.ativos[self:getGuid()]
	return a and a.revelacao and a.revelacao[nome] or 0
end

function Player.instantSkillWOD(self, nome)
	return Player.revelationStageWOD(self, nome) > 0
end

function Player.upgradeSpellsWOD(self, nome)
	if nome == "Drain_Body_Spells" then
		return Player.revelationStageWOD(self, "Drain Body")
	end
	local a = RODA_OT.ativos[self:getGuid()]
	return a and a.graus and a.graus[nome] or 0
end

function Player.getWheelSpellAdditionalArea(self, nome)
	return efeitoMagia(self:getGuid(), nome, "area") == true
end

function Player.getWheelSpellAdditionalTarget(self, nome)
	return efeitoMagia(self:getGuid(), nome, "alvo") or 0
end

function Player.getWheelSpellAdditionalDuration(self, nome)
	return efeitoMagia(self:getGuid(), nome, "duracao") or 0
end

local entrar = CreatureEvent("FolgaOtRodaLogin")
function entrar.onLogin(player)
	aplicar(player)
	return true
end
entrar:register()

local sair = CreatureEvent("FolgaOtRodaLogout")
function sair.onLogout(player)
	RODA_OT.ativos[player:getGuid()] = nil
	return true
end
sair:register()

-- subir de level da mais pontos; perder level pode zerar a roda
local nivel = CreatureEvent("FolgaOtRodaNivel")
function nivel.onAdvance(player, skill, oldLevel, newLevel)
	if skill == SKILL_LEVEL then
		aplicar(player)
		if newLevel > oldLevel and newLevel >= 51 and oldLevel < 51 and pontosDisponiveis(player) > 0 then
			player:sendTextMessage(MESSAGE_INFO_DESCR, "[Roda do Destino] Voce ganhou pontos na Roda do Destino! Abra a roda no botao Wheel of Destiny.")
		end
	end
	return true
end
nivel:register()

local registrar = CreatureEvent("FolgaOtRodaRegistrar")
function registrar.onLogin(player)
	player:registerEvent("FolgaOtRodaLogout")
	player:registerEvent("FolgaOtRodaNivel")
	return true
end
registrar:register()

-- !roda: resumo dos pontos (e "!roda zerar" em zona de protecao)
local cmd = TalkAction("!roda")
function cmd.onSay(player, words, param)
	if param:lower():find("zerar") then
		if not naZonaSegura(player) then
			player:sendCancelMessage("A Roda do Destino so muda em zona de protecao.")
			return false
		end
		local z = {}
		for i = 1, 36 do z[i] = 0 end
		gravarPontos(player, z)
		aplicar(player)
		player:sendTextMessage(MESSAGE_INFO_DESCR, "[Roda do Destino] Roda zerada.")
		return false
	end
	local b = aplicar(player)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format(
		"[Roda do Destino] %d de %d pontos usados: +%d vida, +%d mana, +%d de capacidade, %.2f%% de mitigacao, +%d skill, %.2f%% de roubo de vida, %.2f%% de roubo de mana. Abra no botao Wheel of Destiny (zona de protecao para mudar).",
		soma(lerPontos(player)), pontosDisponiveis(player), b.vida, b.mana, b.cap, b.mitigacao, b.skill, b.rouboVida, b.rouboMana))
	return false
end
cmd:separator(" ")
cmd:register()
