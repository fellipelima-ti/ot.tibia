--[[
	FolgaOt - ponte da Roda do Destino (Wheel of Destiny)
	A janela oficial do OTClient (modules/game_wheel) conversa com o servidor por mensagens do Tibia atual que o
	protocolo 8.60 nao tem. Aqui g_game.openWheel e g_game.sendApplyWheelPoints viram o opcode 218, e o estado que o
	servidor manda (data/scripts/sistemas/roda_destino.lua) volta para a janela pelo mesmo evento do protocolo novo
	(g_game.onDestinyWheel). O modules/game_wheel/wheel.lua do FolgaOt deixa a janela ligada quando este mod existe.
]]

local OPCODE = 218
ativo = true

local originais = {}

local function enviar(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = d or {}}))
  end
end

local function aoReceber(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' or p.action ~= 'estado' then return end
  local d = p.data or {}
  local player = g_game.getLocalPlayer()
  if not player then return end
  local investidos = {}
  for i = 1, 36 do
    local lista = d.investidos or {}
    investidos[i] = tonumber(lista[i] or lista[tostring(i)]) or 0
  end
  signalcall(g_game.onDestinyWheel, player:getId(), true, tonumber(d.mudar) or 0, tonumber(d.vocacao) or 0,
    tonumber(d.pontos) or 0, 0, investidos, {}, {}, {}, {}, {}, 0)
end

local function ligar()
  if originais.openWheel then return end
  originais.openWheel = g_game.openWheel
  originais.sendApplyWheelPoints = g_game.sendApplyWheelPoints
  g_game.openWheel = function(playerId)
    if g_game.getClientVersion() >= 1310 and originais.openWheel then
      return originais.openWheel(playerId)
    end
    enviar('abrir')
  end
  g_game.sendApplyWheelPoints = function(pontos, ...)
    if g_game.getClientVersion() >= 1310 and originais.sendApplyWheelPoints then
      return originais.sendApplyWheelPoints(pontos, ...)
    end
    local lista = {}
    for i = 1, 36 do lista[i] = tonumber(pontos and pontos[i]) or 0 end
    enviar('aplicar', {investidos = lista})
  end
end

local function desligar()
  if originais.openWheel then g_game.openWheel = originais.openWheel end
  if originais.sendApplyWheelPoints then g_game.sendApplyWheelPoints = originais.sendApplyWheelPoints end
  originais = {}
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
  ligar()
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  desligar()
end
