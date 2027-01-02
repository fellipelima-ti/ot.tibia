-- FolgaOt - mais janelas oficiais do Tibia 2025 no protocolo 8.60 (servidor: data/scripts/sistemas/janelas_extras.lua)
--   226 Imbuement Tracker (modules/game_imbuementtracker)
--   227 Unjustified Points (modules/game_unjustifiedpoints)
--   228 Inspect (modules/game_inspect) + opcao "Inspect" no menu do botao direito
-- Os modulos oficiais ficam iguais (so a trava de versao foi tirada); aqui as funcoes que mandariam pacotes do
-- Tibia novo viram mensagens do nosso servidor, e as respostas viram os eventos que as janelas ja escutam.

local OP_IMBU, OP_FRAGS, OP_INSPECT = 226, 227, 228
local originais = {}
local pontos = {skullTime = 0, killsDay = 0, killsDayRemaining = 3, killsWeek = 0, killsWeekRemaining = 5,
  killsMonth = 0, killsMonthRemaining = 10}
local abertas = 0
local eventoFrags = nil

local function enviar(op, acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(op, json.encode({action = acao, data = d or {}}))
  end
end

-- listas do JSON podem vir com chaves "1", "2"... e o pacote pode chegar ainda como texto
local function lista(t)
  local r = {}
  if type(t) ~= 'table' then return r end
  for i = 1, 1000 do
    local v = t[i] or t[tostring(i)]
    if v == nil then break end
    r[i] = v
  end
  return r
end

local function decodificar(pacote)
  local ok, p = pcall(function() return type(pacote) == 'table' and pacote or json.decode(pacote) end)
  return ok and type(p) == 'table' and p or nil
end

-- ------------------------------------------------------------------------------------------ Imbuement Tracker

local function aoImbuements(protocolo, opcode, pacote)
  pacote = decodificar(pacote)
  if type(pacote) ~= 'table' or pacote.action ~= 'lista' then return end
  local itens = {}
  for _, i in ipairs(lista(pacote.data and pacote.data.itens)) do
    local ok, item = pcall(Item.create, tonumber(i.id) or 0, 1)
    if ok and item then
      local slots = {}
      for _, s in ipairs(lista(i.slots)) do
        slots[#slots + 1] = {id = tonumber(s.id) or 0, name = tostring(s.nome or ''), iconId = tonumber(s.icone) or 0,
          duration = tonumber(s.segundos) or 0, state = tonumber(s.estado) or 1}
      end
      itens[#itens + 1] = {slot = tonumber(i.slot) or 0, item = item, slots = slots, totalSlots = tonumber(i.total) or 0}
    end
  end
  signalcall(g_game.onUpdateImbuementTracker, itens)
end

-- ------------------------------------------------------------------------------------------ Unjustified Points

local function aoFrags(protocolo, opcode, pacote)
  pacote = decodificar(pacote)
  if type(pacote) ~= 'table' or pacote.action ~= 'pontos' then return end
  local d = pacote.data or {}
  local jogador = g_game.getLocalPlayer()
  local skull = jogador and jogador:getSkull() or 0
  local vermelho = skull == SkullRed or skull == SkullBlack
  local maxDia, maxSemana, maxMes = vermelho and 6 or 3, vermelho and 10 or 5, vermelho and 20 or 10
  local dia, semana, mes = tonumber(d.dia) or 0, tonumber(d.semana) or 0, tonumber(d.mes) or 0
  local segundos = tonumber(d.skull) or 0
  pontos = {
    skullTime = segundos > 0 and math.ceil(segundos / 86400) or 0,
    killsDay = dia, killsDayRemaining = math.max(0, maxDia - dia),
    killsWeek = semana, killsWeekRemaining = math.max(0, maxSemana - semana),
    killsMonth = mes, killsMonthRemaining = math.max(0, maxMes - mes),
  }
  abertas = tonumber(d.abertas) or 0
  signalcall(g_game.onUnjustifiedPointsChange, pontos)
  signalcall(g_game.onOpenPvpSituationsChange, abertas)
end

local function pedirFrags()
  eventoFrags = nil
  if not g_game.isOnline() then return end
  enviar(OP_FRAGS, 'pedir')
  eventoFrags = scheduleEvent(pedirFrags, 60000)
end

-- ------------------------------------------------------------------------------------------ Inspect

local function inspectController()
  local m = modules.game_inspect
  return m and m.InspectController
end

local function descricoes(t)
  local out = {}
  for _, d in ipairs(lista(t)) do
    out[#out + 1] = {detail = tostring(d.detail or ''), description = tostring(d.description or '')}
  end
  return out
end

local function aoInspect(protocolo, opcode, pacote)
  pacote = decodificar(pacote)
  if type(pacote) ~= 'table' then return end
  local c = inspectController()
  if not c or not InspectObjectTypes then return end
  local d = pacote.data or {}
  if pacote.action == 'item' then
    c:onInspection({inspectionType = InspectObjectTypes.INSPECT_NORMALOBJECT, itemId = tonumber(d.id) or 0,
      itemName = tostring(d.nome or ''), descriptions = descricoes(d.descricoes), imbuements = {}})
  elseif pacote.action == 'jogador' then
    local itens = {}
    for _, i in ipairs(lista(d.itens)) do
      itens[#itens + 1] = {slot = tonumber(i.slot) or 0, itemId = tonumber(i.id) or 0, name = tostring(i.nome or ''),
        descriptions = descricoes(i.descricoes), imbuements = {}}
    end
    c:onInspection({inspectionType = InspectObjectTypes.INSPECT_CYCLOPEDIA, playerName = tostring(d.nome or ''),
      playerDescriptions = descricoes(d.info), inventoryItems = itens, outfit = type(d.outfit) == 'table' and d.outfit or nil,
      creatureId = tonumber(d.cid)})
  end
end

local function podeInspecionar(lookThing)
  if not lookThing or g_game.getClientVersion() >= 1281 then return false end
  if lookThing:isCreature() then
    return lookThing:isPlayer()
  end
  return lookThing:isItem() and lookThing:isPickupable()
end

local function inspecionar(menuPosition, lookThing)
  if not lookThing then return end
  if lookThing:isCreature() then
    enviar(OP_INSPECT, 'jogador', {cid = lookThing:getId()})
  else
    local pos = lookThing:getPosition()
    if pos then
      enviar(OP_INSPECT, 'item', {pos = {x = pos.x, y = pos.y, z = pos.z}})
    end
  end
end

-- ------------------------------------------------------------------------------------------ ligar / desligar

local function aoEntrar()
  if eventoFrags then removeEvent(eventoFrags) end
  eventoFrags = scheduleEvent(pedirFrags, 2000)
end

local function aoSair()
  if eventoFrags then removeEvent(eventoFrags) end
  eventoFrags = nil
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OP_IMBU, aoImbuements)
  ProtocolGame.registerExtendedJSONOpcode(OP_FRAGS, aoFrags)
  ProtocolGame.registerExtendedJSONOpcode(OP_INSPECT, aoInspect)
  originais.imbuementDurations = g_game.imbuementDurations
  originais.getUnjustifiedPoints = g_game.getUnjustifiedPoints
  originais.getOpenPvpSituations = g_game.getOpenPvpSituations
  -- no 8.60 estas funcoes mandariam pacotes que o servidor nao conhece: viram mensagens do FolgaOt
  g_game.imbuementDurations = function(ligado)
    if g_game.getClientVersion() >= 1100 and originais.imbuementDurations then
      return originais.imbuementDurations(ligado)
    end
    enviar(OP_IMBU, ligado and 'ligar' or 'desligar')
  end
  g_game.getUnjustifiedPoints = function()
    if g_game.getClientVersion() >= 1100 and originais.getUnjustifiedPoints then
      return originais.getUnjustifiedPoints()
    end
    return pontos
  end
  g_game.getOpenPvpSituations = function()
    if g_game.getClientVersion() >= 1100 and originais.getOpenPvpSituations then
      return originais.getOpenPvpSituations()
    end
    return abertas
  end
  local gi = modules.game_interface
  if gi and gi.addMenuHook then
    gi.addMenuHook('folgaot_inspect', tr('Inspect'), inspecionar, function(menuPosition, lookThing)
      return podeInspecionar(lookThing)
    end)
  end
  connect(g_game, {onGameStart = aoEntrar, onGameEnd = aoSair})
  if g_game.isOnline() then aoEntrar() end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OP_IMBU)
  ProtocolGame.unregisterExtendedJSONOpcode(OP_FRAGS)
  ProtocolGame.unregisterExtendedJSONOpcode(OP_INSPECT)
  g_game.imbuementDurations = originais.imbuementDurations
  g_game.getUnjustifiedPoints = originais.getUnjustifiedPoints
  g_game.getOpenPvpSituations = originais.getOpenPvpSituations
  local gi = modules.game_interface
  if gi and gi.removeMenuHook then gi.removeMenuHook('folgaot_inspect') end
  disconnect(g_game, {onGameStart = aoEntrar, onGameEnd = aoSair})
  aoSair()
end
