--[[
	OT Tibia: o servidor fala o protocolo 8.60, mas o cliente desenha com os graficos do Tibia 15.25 (data/things/1525).
	  - o cliente se identifica com o sistema 21 (CLIENTOS_OTTIBIA no servidor, src/enums.h);
	  - com isso o servidor manda os efeitos magicos em 2 bytes (os do Tibia atual passam de 255), e o cliente
	    precisa ler 2 bytes: recurso GameMagicEffectU16;
	  - e manda as montarias (na roupa e na janela de roupa) e aceita montar/desmontar: recurso GamePlayerMounts.
]]

local CLIENTOS_OTTIBIA = 21

local function temGraficosAtuais()
	return g_resources.fileExists('/data/things/1525/catalog-content.json')
end

local function ligarRecursos(versao)
	if versao and versao > 0 and versao < 870 and temGraficosAtuais() then
		g_game.enableFeature(GameMagicEffectU16)
		g_game.enableFeature(GamePlayerMounts)
	end
end

function init()
	if temGraficosAtuais() then
		g_game.setCustomOs(CLIENTOS_OTTIBIA)
	end
	connect(g_game, { onClientVersionChange = ligarRecursos })
	ligarRecursos(g_game.getClientVersion())
end

function terminate()
	disconnect(g_game, { onClientVersionChange = ligarRecursos })
end
