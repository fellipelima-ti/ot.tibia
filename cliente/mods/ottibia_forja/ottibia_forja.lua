-- OT Tibia: janela da Exaltation Forge (servidor: data/scripts/sistemas/forja.lua e janela_forja.lua, opcode 208).
-- Mostra os itens equipados que podem subir de tier, o preco de cada fusao/transferencia e o que falta.
local OPCODE = 208
local janela, botao = nil, nil

local function enviar(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = d or {}}))
  end
end

local function formatar(n)
  local s = string.format('%.0f', tonumber(n) or 0)
  local r
  repeat s, r = s:gsub('^(%d+)(%d%d%d)', '%1.%2') until r == 0
  return s
end

local function status(texto, cor)
  if janela then
    janela.rodape.status:setText(texto or '')
    janela.rodape.status:setColor(cor or '#a89a88')
  end
end

local function custo(c, d)
  local t = string.format('%s gold, %d exalted core(s), %d dust', formatar(c.ouro), c.cores, d.dustCusto or 100)
  local faltas = {}
  if c.falta then faltas[#faltas + 1] = c.falta end
  if (d.ouro or 0) < c.ouro then faltas[#faltas + 1] = 'ouro' end
  if (d.cores or 0) < c.cores then faltas[#faltas + 1] = 'exalted cores' end
  if (d.dust or 0) < (d.dustCusto or 100) then faltas[#faltas + 1] = 'dust' end
  return t, faltas
end

local function desenhar(d)
  if not janela then return end
  janela.recursos.coreItem:setItemId(d.coreId or 37110)
  janela.recursos.texto:setText(string.format('Dust: %d/%d     Exalted cores: %d     Ouro (mochila + banco): %s',
    d.dust or 0, d.dustMax or 225, d.cores or 0, formatar(d.ouro)))
  janela.explica:setText(string.format('Fundir: o item equipado + um igual (mesmo tier) na mochila; %d%% de chance de subir um tier, ' ..
    'e se falhar o item da mochila se perde. Transferir: o tier do item equipado (com um a menos) vai para um item de tier 0 ' ..
    'da mesma classe na mochila; o equipado se perde. Use numa zona de protecao.', d.chance or 50))
  local lista = janela.lista
  lista:destroyChildren()
  if #(d.itens or {}) == 0 then
    status('Equipe um item que possa ir para a forja (armas, armaduras, capacetes...).', '#ffd98a')
  elseif not d.pz then
    status('Va para uma zona de protecao para usar a forja.', '#ff7a6a')
  else
    status('')
  end
  for _, e in ipairs(d.itens or {}) do
    local w = g_ui.createWidget('ForjaLinha', lista)
    w.item:setItemId(e.id)
    w.nome:setText(string.format('%s: %s  -  tier %d de %d', e.nomeParte, e.nome, e.tier, e.max))
    local linhas = {}
    if e.efeito then linhas[#linhas + 1] = e.efeito end
    if e.fundir then
      local t, faltas = custo(e.fundir, d)
      linhas[#linhas + 1] = 'Fundir para tier ' .. (e.tier + 1) .. ': ' .. t .. (#faltas > 0 and ('  (falta: ' .. table.concat(faltas, ', ') .. ')') or '')
      w.fundir:setEnabled(d.pz and #faltas == 0)
    else
      linhas[#linhas + 1] = 'Tier maximo.'
      w.fundir:setEnabled(false)
    end
    if e.transferir then
      local t, faltas = custo(e.transferir, d)
      linhas[#linhas + 1] = 'Transferir (tier ' .. (e.tier - 1) .. (e.transferir.destino and (' para ' .. e.transferir.destino) or '') .. '): ' .. t ..
        (#faltas > 0 and ('  (falta: ' .. table.concat(faltas, ', ') .. ')') or '')
      w.transferir:setEnabled(d.pz and #faltas == 0)
    else
      w.transferir:setEnabled(false)
    end
    w.info:setText(table.concat(linhas, '\n'))
    w.fundir.onClick = function() enviar('fundir', {parte = e.parte}) end
    w.transferir.onClick = function() enviar('transferir', {parte = e.parte}) end
  end
end

local function onOpcode(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' then return end
  if p.action == 'estado' then desenhar(p.data or {}) end
end

function fechar()
  if janela then
    janela:destroy()
    janela = nil
  end
  if botao then botao:setOn(false) end
end

function alternar()
  if janela then fechar() return end
  if not g_game.isOnline() then return end
  janela = g_ui.displayUI('ottibia_forja')
  janela:show()
  janela:raise()
  janela:focus()
  if botao then botao:setOn(true) end
  enviar('estado')
end

-- equipar ou tirar itens muda a janela
local function atualizar()
  if janela then enviar('estado') end
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, onOpcode)
  connect(g_game, {onGameEnd = fechar})
  connect(LocalPlayer, {onInventoryChange = atualizar})
  if modules.game_mainpanel and modules.game_mainpanel.addToggleButton then
    botao = modules.game_mainpanel.addToggleButton('forjaButton', tr('Exaltation Forge'), '/images/options/button-exaltation-forge', alternar, false, 99993)
  end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  disconnect(g_game, {onGameEnd = fechar})
  disconnect(LocalPlayer, {onInventoryChange = atualizar})
  fechar()
  if botao then botao:destroy() botao = nil end
end
