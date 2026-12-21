-- OT Tibia: janela da recompensa diaria (servidor: data/scripts/sistemas/recompensa_diaria.lua e janela_diario.lua, opcode 217)
local OPCODE = 217
local janela, botao, relogio = nil, nil, nil
local faltaAte = 0

local function enviar(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = d or {}}))
  end
end

local function atualizarRelogio()
  if not janela then return end
  local s = math.max(0, faltaAte - os.time())
  if janela.rodape.pegar:isEnabled() then
    janela.rodape.status:setText('Sua recompensa de hoje esta esperando!')
    janela.rodape.status:setColor('#7fd67f')
  else
    janela.rodape.status:setText(string.format('Proxima recompensa em %02d:%02d:%02d', math.floor(s / 3600), math.floor(s % 3600 / 60), s % 60))
    janela.rodape.status:setColor('#a89a88')
  end
  relogio = scheduleEvent(atualizarRelogio, 1000)
end

local function desenhar(d)
  if not janela then return end
  faltaAte = os.time() + (d.falta or 0)
  janela.sequencia:setText(string.format('Sequencia: %d dia(s) seguidos. Pegue todo dia para o premio crescer; se pular um dia, volta ao dia 1.', d.sequencia or 0))
  janela.dias:destroyChildren()
  for i, texto in ipairs(d.premios or {}) do
    local c = g_ui.createWidget('DiaCard', janela.dias)
    c.titulo:setText('Dia ' .. i)
    c.premio:setText((texto:gsub(', ', '\n')))
    if d.disponivel and i == d.dia then
      c:setBorderColor('#e0aa48')
      c:setBackgroundColor('#3a2e1a')
      c.estado:setText('HOJE')
      c.estado:setColor('#e0aa48')
    elseif not d.disponivel and i == d.hoje then
      c:setBorderColor('#5a8a4a')
      c.estado:setText('pego hoje')
    elseif (d.disponivel and i < d.dia) or (not d.disponivel and i < d.hoje) then
      c:setOpacity(0.6)
      c.estado:setText('ok')
    else
      c.estado:setText('')
    end
  end
  local linhas = {}
  for _, b in ipairs(d.descanso or {}) do
    linhas[#linhas + 1] = string.format('%s  %d+ dias: %s', b.ativo and '[ativo]' or '[  --  ]', b.dias, b.nome)
  end
  janela.descanso:setText(table.concat(linhas, '\n'))
  janela.descansoTitulo:setVisible(#linhas > 0)
  janela.rodape.pegar:setEnabled(d.disponivel and true or false)
  if relogio then removeEvent(relogio) relogio = nil end
  atualizarRelogio()
end

local function onOpcode(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' then return end
  if p.action == 'abrir' then
    if not janela then alternar(true) end
  elseif p.action == 'estado' then
    desenhar(p.data or {})
  end
end

function fechar()
  if relogio then removeEvent(relogio) relogio = nil end
  if janela then
    janela:destroy()
    janela = nil
  end
  if botao then botao:setOn(false) end
end

function alternar(semPedir)
  if janela then fechar() return end
  if not g_game.isOnline() then return end
  janela = g_ui.displayUI('ottibia_diario')
  janela.rodape.pegar.onClick = function() enviar('pegar') end
  janela:show()
  janela:raise()
  janela:focus()
  if botao then botao:setOn(true) end
  if semPedir ~= true then enviar('ver') end
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, onOpcode)
  connect(g_game, {onGameEnd = fechar})
  if modules.game_mainpanel and modules.game_mainpanel.addToggleButton then
    botao = modules.game_mainpanel.addToggleButton('diarioButton', tr('Recompensa diaria'), '/images/options/button_reward_wall', alternar, false, 99991)
  end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  disconnect(g_game, {onGameEnd = fechar})
  fechar()
  if botao then botao:destroy() botao = nil end
end
