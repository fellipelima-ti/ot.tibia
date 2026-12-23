--[[
	FolgaOt - lembrete a cada level que o personagem passa
	Mostra o level novo e o que ele liberou: magias e runas da vocacao (data/lib/folgaot/magias_level.lua, gerado por
	tools/gerar_magias_level.py), tasks novas do !task e lembretes (vocacao no level 8, promocao no 20...).
	Se subir varios levels de uma vez, junta tudo o que foi liberado.
]]

dofile("data/lib/folgaot/magias_level.lua")

-- lembretes fixos: level = {texto, so = funcao(player) que diz se vale para ele}
local LEMBRETES = {
	[8] = {texto = "Voce ja pode escolher sua vocacao! Fale com o NPC da vocacao na ilha de inicio.",
		so = function(p) return p:getVocation():getId() == 0 end},
	[20] = {texto = "Voce ja pode ser promovido: procure um NPC de promocao (diga 'promotion').",
		so = function(p) return p:getVocation():getDemotion() == nil and p:getVocation():getId() ~= 0 end},
	[25] = {texto = "Dica: a missao do dia (!missao) e as tasks (!task) dao muita experiencia."},
	[50] = {texto = "Dica: com Prey (janela do Prey) voce ganha bonus de experiencia, dano ou loot num monstro."},
	[100] = {texto = "Level 100! A Forja e os imbuements deixam seu equipamento muito mais forte."},
}

local function vocacaoBase(player)
	local voc = player:getVocation()
	while voc and voc:getDemotion() do
		voc = voc:getDemotion()
	end
	local nome = voc and voc:getName():lower() or ""
	for _, v in ipairs({"knight", "paladin", "sorcerer", "druid", "monk"}) do
		if nome:find(v) then
			return v
		end
	end
	return nil
end

local function temVocacao(lista, voc)
	for _, v in ipairs(lista) do
		if v == voc then
			return true
		end
	end
	return false
end

local evento = CreatureEvent("FolgaOtAvisoLevel")
function evento.onAdvance(player, skill, oldLevel, newLevel)
	if skill ~= SKILL_LEVEL or newLevel <= oldLevel then
		return true
	end
	local voc = vocacaoBase(player)
	local magias, tasks, lembretes = {}, {}, {}
	for _, m in ipairs(FOLGAOT_MAGIAS_LEVEL or {}) do
		if m.level > oldLevel and m.level <= newLevel and voc and temVocacao(m.vocacoes, voc) then
			magias[#magias + 1] = m.palavras ~= "" and string.format("%s (%s)", m.nome, m.palavras) or m.nome
		end
	end
	for _, t in ipairs(FOLGAOT_TASKS or {}) do
		if t.level > oldLevel and t.level <= newLevel then
			tasks[#tasks + 1] = t.nome
		end
	end
	for lv = oldLevel + 1, newLevel do
		local l = LEMBRETES[lv]
		if l and (not l.so or l.so(player)) then
			lembretes[#lembretes + 1] = l.texto
		end
	end

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[Level] Parabens! Voce chegou ao level %d.", newLevel))
	-- aviso na tela do cliente FolgaOt (mod folgaot_level): logo, mensagem e o level novo
	if enviarJanela and player:isUsingOtClient() then
		local nomes = {}
		for _, m in ipairs(FOLGAOT_MAGIAS_LEVEL or {}) do
			if m.level > oldLevel and m.level <= newLevel and voc and temVocacao(m.vocacoes, voc) then
				nomes[#nomes + 1] = m.nome
			end
		end
		enviarJanela(player, 220, "level", {level = newLevel, magias = nomes})
	end
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	if #magias > 0 then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "[Level " .. newLevel .. "] Magias novas: " .. table.concat(magias, ", ") ..
			". Veja todas na lista de magias ou no site.")
	end
	if #tasks > 0 then
		player:sendTextMessage(MESSAGE_INFO_DESCR, "[Level " .. newLevel .. "] Task nova liberada: " .. table.concat(tasks, ", ") .. " (digite !task).")
	end
	for _, l in ipairs(lembretes) do
		player:sendTextMessage(MESSAGE_INFO_DESCR, "[Level " .. newLevel .. "] " .. l)
	end
	if #magias == 0 and #tasks == 0 and #lembretes == 0 then
		-- sempre deixa um lembrete do proximo objetivo
		local proxima
		for _, m in ipairs(FOLGAOT_MAGIAS_LEVEL or {}) do
			if m.level > newLevel and voc and temVocacao(m.vocacoes, voc) then
				proxima = m
				break
			end
		end
		if proxima then
			player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Level %d] Proxima magia: %s no level %d.", newLevel, proxima.nome, proxima.level))
		end
	end
	return true
end
evento:register()

local login = CreatureEvent("FolgaOtAvisoLevelLogin")
function login.onLogin(player)
	player:registerEvent("FolgaOtAvisoLevel")
	return true
end
login:register()
