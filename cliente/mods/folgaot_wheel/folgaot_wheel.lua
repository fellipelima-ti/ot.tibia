--[[
	FolgaOt - ponte da Roda do Destino (Wheel of Destiny)
	A janela oficial do OTClient (modules/game_wheel) conversa com o servidor por mensagens do Tibia atual que o
	protocolo 8.60 nao tem. Aqui g_game.openWheel, g_game.sendApplyWheelPoints e g_game.gemAction (Gem Atelier e
	Fragment Workshop) viram o opcode 218, e o estado que o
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
  -- gemas (sistemas/roda_gemas.lua no servidor)
  local g = d.gemas or {}
  local equipadas, atelier, basicos, supremos = {}, {}, {}, {}
  for i = 1, 4 do
    local lista = g.equipadas or {}
    equipadas[i] = tonumber(lista[i] or lista[tostring(i)]) or -1
  end
  for _, gema in pairs(g.atelier or {}) do
    atelier[#atelier + 1] = {gemID = tonumber(gema.gemID), locked = tonumber(gema.locked) or 0, gemDomain = tonumber(gema.gemDomain),
      gemType = tonumber(gema.gemType), lesserBonus = tonumber(gema.lesserBonus), regularBonus = tonumber(gema.regularBonus),
      supremeBonus = tonumber(gema.supremeBonus)}
  end
  table.sort(atelier, function(a, b) return a.gemID < b.gemID end)
  for k, v in pairs(g.basicos or {}) do basicos[tonumber(k)] = tonumber(v) end
  for k, v in pairs(g.supremos or {}) do supremos[tonumber(k)] = tonumber(v) end
  local r = g.recursos
  if r and player.setResourceBalance and ResourceTypes then
    local function saldo(tipo, valor)
      if tipo then pcall(function() player:setResourceBalance(tipo, tonumber(valor) or 0) end) end
    end
    local gem, frag = r.gemas or {}, r.fragmentos or {}
    saldo(ResourceTypes.LESSER_GEMS, gem[1]); saldo(ResourceTypes.REGULAR_GEMS, gem[2]); saldo(ResourceTypes.GREATER_GEMS, gem[3])
    saldo(ResourceTypes.LESSER_FRAGMENT, frag[1]); saldo(ResourceTypes.GREATER_FRAGMENT, frag[2])
    saldo(ResourceTypes.BANK_BALANCE, r.banco); saldo(ResourceTypes.GOLD_EQUIPPED, r.mao)
  end
  signalcall(g_game.onDestinyWheel, player:getId(), true, tonumber(d.mudar) or 0, tonumber(d.vocacao) or 0,
    tonumber(d.pontos) or 0, 0, investidos, {}, equipadas, atelier, basicos, supremos, 0)
end

local function ligar()
  if originais.openWheel then return end
  originais.openWheel = g_game.openWheel
  originais.sendApplyWheelPoints = g_game.sendApplyWheelPoints
  originais.gemAction = g_game.gemAction
  g_game.gemAction = function(acao, param, pos)
    if g_game.getClientVersion() >= 1310 and originais.gemAction then
      return originais.gemAction(acao, param, pos)
    end
    enviar('gema', {acao = acao, param = param or 0, pos = pos or 0})
  end
  g_game.openWheel = function(playerId)
    if g_game.getClientVersion() >= 1310 and originais.openWheel then
      return originais.openWheel(playerId)
    end
    enviar('abrir')
  end
  g_game.sendApplyWheelPoints = function(pontos, verde, vermelho, azul, roxo, ...)
    if g_game.getClientVersion() >= 1310 and originais.sendApplyWheelPoints then
      return originais.sendApplyWheelPoints(pontos, verde, vermelho, azul, roxo, ...)
    end
    local lista = {}
    for i = 1, 36 do lista[i] = tonumber(pontos and pontos[i]) or 0 end
    enviar('aplicar', {investidos = lista, gemas = {tonumber(verde) or 0, tonumber(vermelho) or 0, tonumber(azul) or 0, tonumber(roxo) or 0}})
  end
end

local function desligar()
  if originais.openWheel then g_game.openWheel = originais.openWheel end
  if originais.sendApplyWheelPoints then g_game.sendApplyWheelPoints = originais.sendApplyWheelPoints end
  if originais.gemAction then g_game.gemAction = originais.gemAction end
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
