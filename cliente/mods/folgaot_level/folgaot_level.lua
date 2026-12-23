--[[
	FolgaOt - aviso de level na tela
	Servidor: data/scripts/sistemas/aviso_level.lua manda o opcode 220 {action = "level", data = {level, magias}}.
	Mostra no meio da tela a logo do FolgaOt, "Parabens!", o level novo e as magias liberadas; some sozinho.
]]
local OPCODE = 220
local TEMPO = 4500
local aviso, sumir

local function fechar()
  if sumir then removeEvent(sumir) sumir = nil end
  if aviso then aviso:destroy() aviso = nil end
end

local function rotulo(pai, texto, fonte, cor, margem)
  local l = g_ui.createWidget('UILabel', pai)
  l:setText(texto)
  l:setFont(fonte)
  l:setColor(cor)
  l:setTextAlign(AlignCenter)
  l:setTextAutoResize(true)
  l:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
  l:setMarginTop(margem)
  l:setPhantom(true)
  return l
end

local function mostrar(d)
  fechar()
  -- por cima de tudo (janelas abertas no login, como a da recompensa diaria), centrado no mapa
  local mapa = modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
  aviso = g_ui.createWidget('UIWidget', rootWidget)
  aviso:setId('folgaotLevel')
  aviso:setPhantom(true)
  aviso:setSize({width = 380, height = (d.magias and #d.magias > 0) and 232 or 206})
  aviso:addAnchor(AnchorTop, 'parent', AnchorTop)
  aviso:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  local r = mapa and mapa:getRect() or rootWidget:getRect()
  aviso:setMarginLeft(math.max(0, r.x + math.floor((r.width - 380) / 2)))
  aviso:setMarginTop(r.y + 40)
  aviso:setBackgroundColor('#0d0a0bf5')
  aviso:setBorderWidth(2)
  aviso:setBorderColor('#e0aa48')

  local logo = g_ui.createWidget('UIWidget', aviso)
  logo:setImageSource('/images/folgaot_logo')
  logo:setSize({width = 300, height = 100})
  logo:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
  logo:addAnchor(AnchorTop, 'parent', AnchorTop)
  logo:setMarginTop(6)
  logo:setPhantom(true)

  local parabens = rotulo(aviso, 'PARABENS!', 'Verdana Bold-13px', '#e0aa48', 0)
  parabens:addAnchor(AnchorTop, 'prev', AnchorBottom)
  parabens:setMarginTop(4)
  local frase = rotulo(aviso, 'Voce chegou ao', 'verdana-11px-rounded', '#ffffff', 0)
  frase:addAnchor(AnchorTop, 'prev', AnchorBottom)
  frase:setMarginTop(4)
  local numero = rotulo(aviso, 'LEVEL ' .. tostring(d.level or '?'), 'Verdana Bold-13px', '#ff6a3c', 0)
  numero:addAnchor(AnchorTop, 'prev', AnchorBottom)
  numero:setMarginTop(4)
  if d.magias and #d.magias > 0 then
    local m = rotulo(aviso, 'Magia nova: ' .. table.concat(d.magias, ', '), 'verdana-11px-rounded', '#7fe08a', 0)
    m:addAnchor(AnchorTop, 'prev', AnchorBottom)
    m:setMarginTop(6)
  end

  aviso:raise()
  if g_effects and g_effects.fadeIn then g_effects.fadeIn(aviso, 400) end
  sumir = scheduleEvent(function()
    sumir = nil
    if aviso and g_effects and g_effects.fadeOut then
      g_effects.fadeOut(aviso, 600)
      local w = aviso
      aviso = nil
      scheduleEvent(function() if w then w:destroy() end end, 650)
    else
      fechar()
    end
  end, TEMPO)
end

local function onOpcode(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' or p.action ~= 'level' then return end
  mostrar(type(p.data) == 'table' and p.data or {})
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, onOpcode)
  connect(g_game, {onGameEnd = fechar})
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  disconnect(g_game, {onGameEnd = fechar})
  fechar()
end
