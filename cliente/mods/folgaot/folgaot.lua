--[[
	FolgaOt: o servidor fala o protocolo 8.60, mas o cliente desenha com os graficos do Tibia 15.25 (data/things/1525).
	  - o cliente se identifica com o sistema 21 (CLIENTOS_FOLGAOT no servidor, src/enums.h);
	  - com isso o servidor manda os efeitos magicos em 2 bytes (os do Tibia atual passam de 255), e o cliente
	    precisa ler 2 bytes: recurso GameMagicEffectU16;
	  - e manda as montarias (na roupa e na janela de roupa) e aceita montar/desmontar: recurso GamePlayerMounts.
]]

local CLIENTOS_FOLGAOT = 21

local function temGraficosAtuais()
	return g_resources.fileExists('/data/things/1525/catalog-content.json')
end

local function ligarRecursos(versao)
	if versao and versao > 0 and versao < 870 and temGraficosAtuais() then
		g_game.enableFeature(GameMagicEffectU16)
		g_game.enableFeature(GamePlayerMounts)
	end
end


-- Vocacao: o protocolo 8.60 nao manda a vocacao; o servidor manda pelo opcode 210 (data/scripts/helblazer/vocacao_cliente.lua).
-- Sem isso a barra de atalhos achava que o jogador nao tinha vocacao e mostrava todas as magias apagadas.
local OPCODE_VOCACAO = 210
FolgaOtVocacao = 0
local getVocacaoOriginal

local function receberVocacao(protocol, opcode, buffer)
	FolgaOtVocacao = tonumber(buffer) or 0
	local player = g_game.getLocalPlayer()
	if player then
		signalcall(player.onVocationChange, player, FolgaOtVocacao, 0)
	end
end

local function trocarGetVocation()
	if getVocacaoOriginal or not LocalPlayer or not LocalPlayer.getVocation then
		return
	end
	getVocacaoOriginal = LocalPlayer.getVocation
	LocalPlayer.getVocation = function(self)
		local v = getVocacaoOriginal(self)
		if (not v or v == 0) and FolgaOtVocacao > 0 then
			return FolgaOtVocacao
		end
		return v
	end
end

local function zerarVocacao()
	FolgaOtVocacao = 0
end


-- Cooldown das magias na barra de atalhos: o protocolo 8.60 nao manda o cooldown das magias (so do 8.70 em diante).
-- Quando a magia sai de verdade, o servidor repete as palavras do jogador no chat; ai o cliente liga o cooldown da
-- magia e do grupo dela (os tempos vem da lista de magias do cliente, a mesma do Tibia atual).
local function cooldownDaFala(name, level, mode, text, channelId, pos)
	local player = g_game.getLocalPlayer()
	if not player or name ~= player:getName() or not text or not Spells or not Spells.getSpellDataByParamWords then
		return
	end
	if mode ~= MessageModes.Say and mode ~= MessageModes.Spell and mode ~= MessageModes.MonsterSay then
		return
	end
	local ok, spell = pcall(Spells.getSpellDataByParamWords, text:lower())
	if not ok or not spell or not spell.id then
		return
	end
	if spell.exhaustion and spell.exhaustion > 0 then
		signalcall(g_game.onSpellCooldown, spell.id, spell.exhaustion)
	end
	for grupo, tempo in pairs(spell.group or {}) do
		if tempo and tempo > 0 then
			signalcall(g_game.onSpellGroupCooldown, grupo, tempo)
		end
	end
end


-- Runas: o protocolo 8.60 nao manda o cooldown. Quando a runa e usada de verdade, o servidor manda
-- "Using one of 5 ultimate healing runes..." (ou "Using the last ... rune..."); com essa mensagem o cliente liga o
-- cooldown da runa e do grupo dela. Nao mexe nas funcoes de usar item (mouse e atalhos ficam como no cliente original).
local runaPorNome = nil
local function cooldownRunaDaMensagem(mode, text)
	if not text or not Spells or not SpellRunesData then
		return
	end
	local nome = text:match("^Using one of %d+ (.-)s%.%.%.") or text:match("^Using the last (.-)%.%.%.")
	if not nome then
		return
	end
	if not runaPorNome then
		runaPorNome = {}
		for _, r in pairs(SpellRunesData) do
			if r.name then
				runaPorNome[r.name:lower()] = r
			end
		end
	end
	local runa = runaPorNome[nome:lower()]
	if not runa then
		return
	end
	signalcall(g_game.onSpellCooldown, runa.id, runa.exhaustion or 2000)
	if runa.group then
		signalcall(g_game.onSpellGroupCooldown, runa.group, runa.exhaustion or 2000)
	end
end

function init()
	if temGraficosAtuais() then
		g_game.setCustomOs(CLIENTOS_FOLGAOT)
	end
	connect(g_game, { onClientVersionChange = ligarRecursos })
	ProtocolGame.registerExtendedOpcode(OPCODE_VOCACAO, receberVocacao)
	trocarGetVocation()
	connect(g_game, { onGameEnd = zerarVocacao, onTalk = cooldownDaFala, onTextMessage = cooldownRunaDaMensagem })
	ligarRecursos(g_game.getClientVersion())
end

function terminate()
	disconnect(g_game, { onClientVersionChange = ligarRecursos })
	ProtocolGame.unregisterExtendedOpcode(OPCODE_VOCACAO)
	disconnect(g_game, { onGameEnd = zerarVocacao, onTalk = cooldownDaFala, onTextMessage = cooldownRunaDaMensagem })
end
