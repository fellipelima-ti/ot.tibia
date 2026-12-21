-- OT Tibia: janela do Bestiario, dos Charms e do Bosstiary (servidor: data/scripts/sistemas/janela_bestiario.lua, opcode 205)
local OPCODE = 205
local janela, botao = nil, nil
local pagina, totalPaginas = 1, 1
local modo = 'best' -- 'best' ou 'bosses' (o painel da lista e o mesmo)
local NIVEIS = {[0] = 'nenhum', [1] = 'Prowess', [2] = 'Expertise', [3] = 'Mastery'}
local ETAPAS = {[0] = 'nao descoberto', [1] = 'etapa 1 de 3', [2] = 'etapa 2 de 3', [3] = 'completo'}

local function enviar(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = d or {}}))
  end
end

local ligarAbertura
local function avisar()
  enviar('ola')
  if ligarAbertura then ligarAbertura() end
end

local function formatar(n)
  local s = tostring(math.floor(tonumber(n) or 0))
  local r
  repeat s, r = s:gsub('^(%d+)(%d%d%d)', '%1.%2') until r == 0
  return s
end

function fechar()
  if janela then
    janela:destroy()
    janela = nil
  end
  if botao then botao:setOn(false) end
end

local function status(texto, erro)
  if janela then
    janela.status:setText(texto or '')
    janela.status:setColor(erro and '#ff7a6a' or '#7fd67f')
  end
end

function buscar(p)
  if janela then enviar(modo == 'bosses' and 'blista' or 'lista', {busca = janela.best.busca:getText(), pagina = p or 1}) end
end

function mudarPagina(d)
  local p = math.max(1, math.min(totalPaginas, pagina + d))
  if p ~= pagina then buscar(p) end
end

function mostrar(qual)
  if not janela then return end
  janela.best:setVisible(qual ~= 'charms')
  janela.charms:setVisible(qual == 'charms')
  janela.abaBest:setColor(qual == 'best' and '#ffd98a' or '#a89a88')
  janela.abaCharms:setColor(qual == 'charms' and '#ffd98a' or '#a89a88')
  janela.abaBosses:setColor(qual == 'bosses' and '#ffd98a' or '#a89a88')
  if qual == 'charms' then enviar('charms') return end
  if modo ~= qual then
    modo = qual
    pagina = 1
    janela.best.busca:setText('')
    janela.best.lista:destroyChildren()
  end
  buscar(pagina)
end

local function abrirJanela()
  if not janela then
    janela = g_ui.displayUI('ottibia_bestiario')
    janela.best.busca.onTextChange = function()
      if janela.buscaEvento then removeEvent(janela.buscaEvento) end
      janela.buscaEvento = scheduleEvent(function() buscar(1) end, 300)
    end
  end
  janela:show()
  janela:raise()
  janela:focus()
  if botao then botao:setOn(true) end
  mostrar('best')
end

local function desenharLista(d)
  local l = janela.best.lista
  l:destroyChildren()
  pagina = d.pagina or 1
  totalPaginas = math.max(1, math.ceil((d.total or 0) / (d.porPagina or 60)))
  janela.pontos:setText(string.format('%d completos  -  %d pontos de charm', d.completos or 0, d.pontos or 0))
  if #(d.itens or {}) == 0 then
    status('Mate monstros para eles aparecerem aqui.')
  end
  for _, it in ipairs(d.itens or {}) do
    local w = g_ui.createWidget('BestLinha', l)
    w:setText(it[1])
    w.prog:setText(it[4] == 3 and 'completo' or (formatar(it[2]) .. '/' .. formatar(it[3])))
    w.prog:setColor(it[4] == 3 and '#7fd67f' or '#c8bba8')
    w.onClick = function() enviar('detalhe', {nome = it[1]}) end
  end
end

local function desenharDetalhe(d)
  local info = janela.best.info
  if d.erro then status(d.erro, true) return end
  local lk = d.look or {}
  if (lk[1] or 0) > 0 then
    info.criatura:setOutfit({type = lk[1], head = lk[2], body = lk[3], legs = lk[4], feet = lk[5], addons = lk[6]})
  end
  info.nome:setText(d.nome)
  local t = {string.format('%s/%s mortes (%s)', formatar(d.mortes), formatar(d.total), ETAPAS[d.etapa] or '')}
  if d.vida then
    t[#t + 1] = string.format('Vida: %s   Experiencia: %s   Velocidade: %d', formatar(d.vida), formatar(d.exp), d.vel or 0)
  else
    t[#t + 1] = 'Mate mais deste monstro para ver vida e experiencia (etapa 1).'
  end
  if d.el then
    if #d.el > 0 then
      local e = {}
      for _, x in ipairs(d.el) do e[#e + 1] = string.format('%s %+d%%', x[1], -x[2]) end
      t[#t + 1] = 'Dano que recebe: ' .. table.concat(e, ', ')
    else
      t[#t + 1] = 'Sem resistencias ou fraquezas.'
    end
  end
  if d.etapa == 3 then
    t[#t + 1] = string.format('Completo (+%d pontos de charm).', d.pontos or 0) .. (d.charm and (' Charm: ' .. d.charm) or ' Pode receber um charm.')
  end
  info.dados:setText(table.concat(t, '\n'))
  info.loot:destroyChildren()
  if d.loot then
    info.tituloLoot:setText('Loot (' .. #d.loot .. ' itens):')
    for _, l in ipairs(d.loot) do
      local w = g_ui.createWidget('BestLoot', info.loot)
      w:setItemId(l[2])
      if (l[4] or 1) > 1 then w:setItemCount(l[4]) end
      w:setTooltip(string.format('%s - %s%%', l[1], tostring(l[3]):gsub('%.', ',')))
    end
  else
    info.tituloLoot:setText('Loot: mate mais deste monstro para ver (etapa 2).')
  end
  janela.charms.monstro:setText(d.nome)
end

local function desenharBosses(d)
  local l = janela.best.lista
  l:destroyChildren()
  pagina = d.pagina or 1
  totalPaginas = math.max(1, math.ceil((d.total or 0) / (d.porPagina or 60)))
  janela.pontos:setText(string.format('%d pontos de boss  -  loot em dobro %d%%  -  %d em Mastery', d.pontos or 0, d.bonus or 0, d.mestres or 0))
  for _, it in ipairs(d.itens or {}) do
    local w = g_ui.createWidget('BestLinha', l)
    w:setText(it[1] .. '  (' .. it[5] .. ')')
    w.prog:setText(it[4] == 3 and 'Mastery' or (formatar(it[2]) .. '/' .. formatar(it[3])))
    w.prog:setColor(it[4] == 3 and '#7fd67f' or (it[2] > 0 and '#ffd98a' or '#7a6e60'))
    w.onClick = function() enviar('bdetalhe', {nome = it[1]}) end
  end
end

local function desenharBoss(d)
  local info = janela.best.info
  if d.erro then status(d.erro, true) return end
  local lk = d.look or {}
  if (lk[1] or 0) > 0 then
    info.criatura:setOutfit({type = lk[1], head = lk[2], body = lk[3], legs = lk[4], feet = lk[5], addons = lk[6]})
  end
  info.nome:setText(d.nome)
  local m, p = d.metas or {}, d.pts or {}
  local t = {string.format('%s  -  %s mortes  -  %s', d.classe or '', formatar(d.mortes), NIVEIS[d.nivel or 0] or '')}
  t[#t + 1] = string.format('Metas: %d / %d / %d mortes', m[1] or 0, m[2] or 0, m[3] or 0)
  t[#t + 1] = string.format('Pontos: %d / %d / %d  (ganhos: %d)', p[1] or 0, p[2] or 0, p[3] or 0, d.pontos or 0)
  if d.doDia then t[#t + 1] = 'Boss do dia: cada morte conta 2!' end
  if d.vida then t[#t + 1] = string.format('Vida: %s   Experiencia: %s', formatar(d.vida), formatar(d.exp)) end
  info.dados:setText(table.concat(t, '\n'))
  info.loot:destroyChildren()
  if d.loot then
    info.tituloLoot:setText('Loot (' .. #d.loot .. ' itens):')
    for _, l in ipairs(d.loot) do
      local w = g_ui.createWidget('BestLoot', info.loot)
      w:setItemId(l[2])
      if (l[4] or 1) > 1 then w:setItemCount(l[4]) end
      w:setTooltip(string.format('%s - %s%%', l[1], tostring(l[3]):gsub('%.', ',')))
    end
  else
    info.tituloLoot:setText('Loot: derrote este boss uma vez para ver.')
  end
end

local function desenharCharms(d)
  local l = janela.charms.listaCharms
  l:destroyChildren()
  janela.pontos:setText(string.format('%d pontos de charm', d.pontos or 0))
  for _, c in ipairs(d.charms or {}) do
    local w = g_ui.createWidget('CharmLinha', l)
    w.nome:setText(c[2])
    w.texto:setText(c[4])
    if not c[5] then
      w.estado:setText(string.format('(%d pontos)', c[3]))
      w.estado:setColor((d.pontos or 0) >= c[3] and '#7fd67f' or '#a89a88')
      w.acao:setText('Desbloquear')
      w.acao.onClick = function() enviar('desbloquear', {charm = c[1]}) end
    elseif c[6] == '' then
      w.estado:setText('(livre)')
      w.estado:setColor('#ffd98a')
      w.acao:setText('Usar no monstro')
      w.acao.onClick = function() enviar('usar', {charm = c[1], monstro = janela.charms.monstro:getText()}) end
    else
      w.estado:setText('(em ' .. c[6] .. ')')
      w.estado:setColor('#7fd67f')
      w.acao:setText('Tirar')
      w.acao.onClick = function() enviar('tirar', {charm = c[1]}) end
    end
  end
end

-- ------------------------------------------------------------------ ponte para a Cyclopedia oficial (game_cyclopedia)
-- A Cyclopedia do OTClient pede o Bestiary e os Charms por mensagens do protocolo do Tibia atual, que o nosso
-- servidor 8.60 nao tem. Aqui essas chamadas viram acoes cy_* deste opcode, e as respostas do servidor voltam para
-- a Cyclopedia pelos mesmos eventos que o protocolo novo dispararia.
local originais = {}
local PONTE = {
  requestBestiary = function() enviar('cy_bestiario') end,
  requestBestiaryOverview = function(nome, busca, lista)
    if busca or (type(lista) == 'table' and #lista > 0) then
      enviar('cy_overview', {classe = 'Result', ids = lista or {}})
    else
      enviar('cy_overview', {classe = nome})
    end
  end,
  requestBestiarySearch = function(raceId) enviar('cy_monstro', {id = raceId}) end,
  BuyCharmRune = function(a, b, c)
    if b == 1 then enviar('cy_charm', {id = a, acao = 1, raceId = c})
    elseif b == 2 then enviar('cy_charm', {id = a, acao = 2})
    else enviar('cy_charm', {id = a, acao = 0}) end
  end,
  sendStatusTrackerBestiary = function() end,
  requestBosstiaryInfo = function() enviar('cy_bosstiary') end,
  -- o OT Tibia nao tem os boss slots do Tibia atual: a aba fica vazia em vez de pedir ao servidor
  requestBossSlootInfo = function() end,
  requestBossSlotAction = function() end,
}

local function ligarPonte()
  for nome, f in pairs(PONTE) do
    if originais[nome] == nil then originais[nome] = g_game[nome] or false end
    g_game[nome] = f
  end
end

local function desligarPonte()
  for nome, f in pairs(originais) do
    g_game[nome] = f or nil
  end
  originais = {}
end

-- o 8.60 nao manda o saldo do banco nem os pontos de charm: o rodape da Cyclopedia recebe os nossos
local function mostrarOuro(ouro, pontos)
  local cy = modules.game_cyclopedia
  local ui = cy and cy.controllerCyclopedia and cy.controllerCyclopedia.ui
  if not ui or not cy.Cyclopedia or not cy.Cyclopedia.formatGold then return end
  if ui.GoldBase and ouro then ui.GoldBase.Value:setText(cy.Cyclopedia.formatGold(ouro)) end
  if ui.CharmsBase and pontos then ui.CharmsBase.Value:setText(cy.Cyclopedia.formatGold(pontos)) end
end

-- cada vez que a Cyclopedia abre, pede o ouro e os pontos de charm
local showOriginal = nil
function ligarAbertura()
  local cy = modules.game_cyclopedia
  if showOriginal or not cy or not cy.show then return end
  showOriginal = cy.show
  cy.show = function(...)
    local r = showOriginal(...)
    enviar('cy_ouro')
    return r
  end
end

local function ponte(acao, d)
  if acao == 'cy_racas' then signalcall(g_game.onParseBestiaryRaces, d)
  elseif acao == 'cy_charms' then
    signalcall(g_game.onUpdateBestiaryCharmsData, d)
    mostrarOuro(d.ouro)
  elseif acao == 'cy_ouro' then
    mostrarOuro(d.ouro, d.pontos)
  elseif acao == 'cy_overview' then signalcall(g_game.onParseBestiaryOverview, d.nome or 'Result', d.lista or {}, 0)
  elseif acao == 'cy_monstro' then signalcall(g_game.onUpdateBestiaryMonsterData, d)
  elseif acao == 'cy_bosstiary' then
    local l = {}
    for _, b in ipairs(d.b or {}) do
      l[#l + 1] = {raceId = b[1], kills = b[2], category = b[3], isTrackerActived = 0}
    end
    signalcall(g_game.onParseSendBosstiary, l)
  else return false end
  return true
end

local function onOpcode(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' then return end
  if type(p.action) == 'string' and p.action:sub(1, 3) == 'cy_' then
    ponte(p.action, p.data or {})
    return
  end
  if not janela then return end
  local d = p.data or {}
  if p.action == 'lista' then desenharLista(d)
  elseif p.action == 'detalhe' then desenharDetalhe(d)
  elseif p.action == 'charms' then desenharCharms(d)
  elseif p.action == 'blista' then desenharBosses(d)
  elseif p.action == 'bdetalhe' then desenharBoss(d)
  elseif p.action == 'msg' then status(d.texto, d.erro)
  end
end

function alternar()
  -- com a Cyclopedia oficial carregada, o botao abre o Bestiary dela; senao, a nossa janela
  local cy = modules.game_cyclopedia
  if not janela and cy and cy.toggle and g_game.getClientVersion() < 1310 then
    cy.toggle('bestiary')
    return
  end
  if janela then fechar() else abrirJanela() end
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, onOpcode)
  ligarPonte()
  ligarAbertura()
  connect(g_game, { onGameStart = avisar, onGameEnd = fechar })
  if modules.game_mainpanel and modules.game_mainpanel.addToggleButton then
    botao = modules.game_mainpanel.addToggleButton('bestiarioButton', tr('Bestiario e Charms'), '/images/options/bestiaryTracker', alternar, false, 99997)
  end
  if g_game.isOnline() then avisar() end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  desligarPonte()
  if showOriginal and modules.game_cyclopedia then modules.game_cyclopedia.show = showOriginal end
  showOriginal = nil
  disconnect(g_game, { onGameStart = avisar, onGameEnd = fechar })
  fechar()
  if botao then botao:destroy() botao = nil end
end
