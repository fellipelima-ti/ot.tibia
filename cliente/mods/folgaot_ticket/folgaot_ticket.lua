-- FolgaOt: tickets de suporte (servidor: data/scripts/sistemas/tickets.lua, opcode 207)
local OPCODE = 207
local janela, botao = nil, nil
local atual = nil -- id do chamado aberto na direita
local ehStaff = false

local ESTADOS = {aberto = 'aberto', respondido = 'respondido', fechado = 'fechado'}
local CORES = {aberto = '#e0aa48', respondido = '#7fd67f', fechado = '#888888'}

local function enviar(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = d or {}}))
  end
end

local function avisar() enviar('ola') end

local function status(texto, erro)
  if janela then
    janela.rodape.status:setText(texto or '')
    janela.rodape.status:setColor(erro and '#ff7a6a' or '#7fd67f')
  end
end

local function modoNovo(sim)
  if not janela then return end
  janela.novoPainel:setVisible(sim)
  janela.conversa:setVisible(not sim)
  if sim then
    janela.novoPainel.assunto:setText('')
    janela.novoPainel.mensagem:setText('')
    janela.novoPainel.assunto:focus()
  end
end

local function desenharLista(d)
  if not janela then return end
  ehStaff = d.staff
  janela.tituloLista:setText(ehStaff and 'Chamados' or 'Meus chamados')
  janela.lista:destroyChildren()
  for _, t in ipairs(d.tickets or {}) do
    local w = g_ui.createWidget('TicketItem', janela.lista)
    w.assunto:setText(string.format('#%d %s', t.id, t.assunto))
    w.info:setText((ehStaff and (t.jogador .. ' - ') or '') .. (ESTADOS[t.estado] or t.estado) .. (t.novo and '  (novo)' or ''))
    w.info:setColor(t.novo and '#7fd67f' or (CORES[t.estado] or '#a89a88'))
    w.onClick = function()
      modoNovo(false)
      enviar('ver', {id = t.id})
    end
  end
  if #(d.tickets or {}) == 0 then
    local l = g_ui.createWidget('Label', janela.lista)
    l:setText('Nenhum chamado.')
    l:setColor('#a89a88')
    if not atual then modoNovo(true) end
  end
end

local function desenharConversa(d)
  if not janela then return end
  modoNovo(false)
  atual = d.id
  local c = janela.conversa
  c.cabecalho:setText(string.format('#%d %s\n%s%s - aberto em %s', d.id, d.assunto, d.staff and (d.jogador .. ' - ') or '', ESTADOS[d.estado] or d.estado, d.criado))
  c.msgs:destroyChildren()
  for _, m in ipairs(d.msgs or {}) do
    local l = g_ui.createWidget('TicketMsg', c.msgs)
    l:setText(string.format('[%s] %s%s:\n%s', m.quando, m.autor, m.staff and ' (staff)' or '', m.texto))
    l:setColor(m.staff and '#7fd67f' or '#e8d8c0')
  end
  local fechado = d.estado == 'fechado'
  c.resposta:setEnabled(not fechado)
  c.botoes.enviar:setEnabled(not fechado)
  c.botoes.fecharTicket:setEnabled(not fechado)
  c.resposta:setText(fechado and '' or c.resposta:getText())
  scheduleEvent(function() if janela then c.msgsBarra:setValue(c.msgsBarra:getMaximum()) end end, 50)
end

local function onOpcode(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' or not janela then return end
  local d = p.data or {}
  if p.action == 'lista' then desenharLista(d)
  elseif p.action == 'ver' then desenharConversa(d)
  elseif p.action == 'msg' then status(d.texto, d.erro)
  end
end

function fechar()
  if janela then
    janela:destroy()
    janela = nil
  end
  if botao then botao:setOn(false) end
end

local function abrirJanela()
  if janela then fechar() return end
  janela = g_ui.displayUI('folgaot_ticket')
  atual = nil
  janela.novo.onClick = function() atual = nil; modoNovo(true) end
  janela.novoPainel.abrir.onClick = function()
    enviar('abrir', {assunto = janela.novoPainel.assunto:getText(), texto = janela.novoPainel.mensagem:getText()})
  end
  janela.conversa.botoes.enviar.onClick = function()
    if atual then
      enviar('responder', {id = atual, texto = janela.conversa.resposta:getText()})
      janela.conversa.resposta:setText('')
    end
  end
  janela.conversa.botoes.fecharTicket.onClick = function()
    if atual then enviar('fechar', {id = atual}) end
  end
  janela.conversa.cabecalho:setText('Escolha um chamado na lista ou abra um novo.')
  janela:show()
  janela:raise()
  janela:focus()
  if botao then botao:setOn(true) end
  enviar('lista')
end
alternar = abrirJanela

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, onOpcode)
  connect(g_game, {onGameStart = avisar, onGameEnd = fechar})
  if modules.game_mainpanel and modules.game_mainpanel.addToggleButton then
    botao = modules.game_mainpanel.addToggleButton('ticketButton', tr('Suporte'), '/images/options/button_questlog', abrirJanela, false, 99994)
  end
  if g_game.isOnline() then avisar() end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  disconnect(g_game, {onGameStart = avisar, onGameEnd = fechar})
  fechar()
  if botao then botao:destroy() botao = nil end
end
