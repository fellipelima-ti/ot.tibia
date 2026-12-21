-- OT Tibia: janela do Prey (servidor: data/scripts/sistemas/prey.lua e janela_prey.lua, opcode 206).
-- As abas Tarefas de caca e Loja de tarefas (opcode 211) ficam escondidas ate o servidor ter esse sistema.
local OPCODE = 206
local OPCODE_TAREFAS = 211
local janela, botao = nil, nil
local aba = 'prey'
local ultimoPrey, ultimoTarefas = nil, nil
local tamanhoGrande = {}
local ICONE = {dano = 'prey_bigdamage', defesa = 'prey_bigdefense', xp = 'prey_bigxp', loot = 'prey_bigloot'}

local function enviar(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = d or {}}))
  end
end

local function enviarTarefas(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE_TAREFAS, json.encode({action = acao, data = d or {}}))
  end
end

local function avisar() enviar('ola') end

local function formatar(n)
  local s = tostring(math.floor(tonumber(n) or 0))
  local r
  repeat s, r = s:gsub('^(%d+)(%d%d%d)', '%1.%2') until r == 0
  return s
end

local function tempo(seg)
  seg = math.max(0, tonumber(seg) or 0)
  return string.format('%dh%02d', math.floor(seg / 3600), math.floor(seg % 3600 / 60))
end

function fechar()
  if janela then
    janela:destroy()
    janela = nil
  end
  if botao then botao:setOn(false) end
end

local desenharTarefas, desenharLoja

local function marcarAbas()
  if not janela then return end
  janela.abaPrey:setOn(aba == 'prey')
  janela.abaTarefas:setOn(aba == 'tarefas')
  janela.abaLoja:setOn(aba == 'loja')
  janela.info:setText(aba == 'prey' and 'Cada prey dá um bônus contra o monstro escolhido por 2 horas: dano, defesa, experiência ou loot (de 5 a 40 por cento).'
    or (aba == 'tarefas' and 'Tarefas de caça: escolha um monstro e mate a quantidade pedida (conta para todos que causarem dano). Ao terminar, colete os pontos e troque na Loja de tarefas.'
    or 'Loja de tarefas: troque os pontos das tarefas de caça.'))
end

local selecionado = {} -- slot -> indice da criatura marcada na grade

local function abrirStore()
  if modules.game_shop and modules.game_shop.show then modules.game_shop.show() end
end

local function rodapePrey(d)
  local prey = aba == 'prey'
  janela.ouro:setVisible(prey)
  -- o Prey do OT Tibia nao usa coringas nem a Store: so o ouro
  janela.cartas:setVisible(false)
  janela.lojaBotao:setVisible(false)
  janela.coringas:setVisible(not prey)
  if prey and d then
    janela.ouro.texto:setText(formatar(d.gold or 0))
    janela.cartas.texto:setText(tostring(d.coringas or 0))
    janela.lojaBotao.onClick = abrirStore
  end
end

local function curto(n)
  n = tonumber(n) or 0
  if n >= 1000000 then return (string.format('%.1fkk', n / 1000000):gsub('%.0kk', 'kk')) end
  if n >= 1000 then return string.format('%dk', math.floor(n / 1000)) end
  return tostring(n)
end

local function outfitDe(lk)
  lk = lk or {}
  if (lk[1] or 0) <= 0 then return nil end
  return {type = lk[1], head = lk[2], body = lk[3], legs = lk[4], feet = lk[5], addons = lk[6]}
end

-- botao de lista nova (gratis a cada 20 h ou gold) e barra do tempo ate a proxima gratis
local function botaoLista(w, slot, s, d, confirmarAntes)
  local total = math.max(1, d.listaGratis or 72000)
  local falta = s.gratisEm or 0
  w.caixa.tempo:setPercent(math.floor(100 * (total - falta) / total))
  w.caixa.tempo:setText(falta > 0 and tempo(falta) or 'Gratis')
  w.preco.texto:setText(falta > 0 and curto(s.custoLista) or '0')
  w:setTooltip(falta > 0 and string.format('Lista nova de criaturas: %s gold (gratis em %s).', formatar(s.custoLista), tempo(falta))
    or 'Lista nova de criaturas: gratis agora.')
  w.caixa.botao.onClick = function()
    if confirmarAntes then
      if janela.confirmar == 'lista' .. slot then
        janela.confirmar = nil
        enviar('lista', {slot = slot})
      else
        janela.confirmar = 'lista' .. slot
        janela.status:setText('Clique de novo para trocar de lista (o prey de ' .. s.monstro .. ' acaba).')
        janela.status:setColor('#ffd98a')
      end
    else
      enviar('lista', {slot = slot})
    end
  end
end

local function botaoEscolher(w, c, slot)
  w.preco.texto:setText('5')
  w:setTooltip('Escolher qualquer criatura do jogo: 5 coringas de prey.')
  w.botao.onClick = function()
    c.nomeCaixa:setVisible(true)
    c.nomeCaixa:raise()
    c.nomeCaixa.nome:setText('')
    c.nomeCaixa.nome:focus()
  end
  c.nomeCaixa.cancelar.onClick = function() c.nomeCaixa:setVisible(false) end
  c.nomeCaixa.ok.onClick = function()
    local nome = c.nomeCaixa.nome:getText()
    if nome ~= '' then enviar('monstro', {slot = slot, nome = nome}) end
    c.nomeCaixa:setVisible(false)
  end
  c.nomeCaixa.nome.onEnter = c.nomeCaixa.ok.onClick
end

local function desenhar(d)
  ultimoPrey = d
  if not janela or aba ~= 'prey' then return end
  marcarAbas()
  rodapePrey(d)
  janela.colunas:destroyChildren()
  for slot, s in ipairs(d.slots or {}) do
    local c = g_ui.createWidget('FpSlot', janela.colunas)
    c.inativo:setVisible(false)
    c.ativo:setVisible(false)
    c.bloqueado:setVisible(false)
    if not s.liberado then
      c.titulo:setText('Prey ' .. slot .. ' - bloqueado')
      c.bloqueado:setVisible(true)
      c.bloqueado.verVip.onClick = abrirStore
    elseif s.ativo then
      c.titulo:setText(s.monstro)
      c.ativo:setVisible(true)
      local a = c.ativo
      local o = outfitDe(s.look)
      if o then a.criatura:setOutfit(o) end
      a.monstro:setText(s.monstro)
      a.bonus.icone:setImageSource('/images/game/prey/' .. (ICONE[s.bonus] or 'prey_bignobonus'))
      a.bonus.icone:setTooltip(string.format('%s +%d%%', s.nomeBonus, s.valor))
      a.bonus.valor:setText(string.format('+%d%%', s.valor))
      a.bonus:setTooltip(string.format('%s +%d%% contra %s (%d de 10 estrelas).', s.nomeBonus, s.valor, s.monstro, s.estrelas))
      for i = 1, 10 do
        local e = g_ui.createWidget('UIWidget', a.bonus.estrelas)
        e:setSize({width = 9, height = 10})
        e:setImageSource('/images/game/prey/' .. (i <= s.estrelas and 'prey_star' or 'prey_nostar'))
        e:setPhantom(true)
      end
      local dur = math.max(1, d.duracao or 7200)
      a.tempo:setPercent(math.floor(100 * (s.resta or 0) / dur))
      a.tempo:setText(tempo(s.resta))
      a.tempo:setTooltip('Tempo que falta deste prey.')
      botaoLista(a.lista, slot, s, d, true)
      botaoEscolher(a.escolher, c, slot)
      a.trocarBonus.preco.texto:setText(curto(s.custoLista))
      a.trocarBonus:setTooltip(string.format('Sortear outro tipo e valor de bonus: %s gold.', formatar(s.custoLista)))
      -- sem coringas no OT Tibia: escolher qualquer criatura e renovar sozinho ficam escondidos
      a.escolher:setVisible(false)
      a.autoBonus:setVisible(false)
      a.autoTravar:setVisible(false)
      a.autoBonusPreco:setVisible(false)
      a.autoTravarPreco:setVisible(false)
      a.trocarBonus.botao.onClick = function() enviar('bonus', {slot = slot}) end
      a.autoBonusPreco.texto:setText('1')
      a.autoTravarPreco.texto:setText('5')
      a.autoBonus:setTooltip('Quando as 2 horas acabam: gasta 1 coringa, sorteia outro bonus e renova.')
      a.autoTravar:setTooltip('Quando as 2 horas acabam: gasta 5 coringas e renova com o mesmo monstro e bonus.')
      a.autoBonus:setChecked(s.auto == 1)
      a.autoTravar:setChecked(s.auto == 2)
      a.autoBonus.onCheckChange = function(w, marcado) enviar('auto', {slot = slot, modo = marcado and 'bonus' or 'nada'}) end
      a.autoTravar.onCheckChange = function(w, marcado) enviar('auto', {slot = slot, modo = marcado and 'travar' or 'nada'}) end
    else
      c.titulo:setText('Escolha a criatura do prey')
      c.inativo:setVisible(true)
      local p = c.inativo
      local caixas = {}
      for i, nome in ipairs(s.opcoes or {}) do
        local b = g_ui.createWidget('FpCriatura', p.grade)
        local o = outfitDe((s.looks or {})[i])
        if o then b.criatura:setOutfit(o) end
        b:setTooltip(nome)
        caixas[i] = b
        b.onClick = function()
          selecionado[slot] = i
          for k, x in pairs(caixas) do x:setChecked(k == i) end
          p.confirmar.botao:setEnabled(true)
          janela.status:setText('Criatura marcada: ' .. nome .. '. Clique no botao de confirmar.')
          janela.status:setColor('#dfdfdf')
        end
      end
      local sel = selecionado[slot]
      if sel and caixas[sel] then caixas[sel]:setChecked(true) else selecionado[slot] = nil end
      p.confirmar.botao:setEnabled(selecionado[slot] ~= nil)
      p.confirmar:setTooltip('Confirmar a criatura marcada (2 horas de prey com um bonus sorteado).')
      p.confirmar.botao.onClick = function()
        if selecionado[slot] then
          enviar('escolher', {slot = slot, n = selecionado[slot]})
          selecionado[slot] = nil
        end
      end
      botaoLista(p.lista, slot, s, d, false)
      p.escolher:setVisible(false)
    end
  end
end

local function tempoTarefa(seg)
  seg = math.max(0, tonumber(seg) or 0)
  return string.format('%dh%02d', math.floor(seg / 3600), math.floor(seg % 3600 / 60))
end

desenharTarefas = function(d)
  ultimoTarefas = d
  if not janela then return end
  if aba == 'loja' then return desenharLoja(d) end
  if aba ~= 'tarefas' then return end
  marcarAbas()
  rodapePrey(nil)
  janela.colunas:destroyChildren()
  janela.coringas:setText(string.format('Pontos de tarefa: %d', d.pontos or 0))
  for slot, s in ipairs(d.slots or {}) do
    local c = g_ui.createWidget('TarefaColuna', janela.colunas)
    c.titulo:setText('Tarefa ' .. slot)
    if not s.liberado then
      c.ativo:setVisible(false)
      c.escolha:setVisible(false)
      c.bloqueado:setVisible(true)
    elseif s.monstro ~= '' then
      c.ativo:setVisible(true)
      c.escolha:setVisible(false)
      local lk = s.look or {}
      if (lk[1] or 0) > 0 then
        c.ativo.criatura:setOutfit({type = lk[1], head = lk[2], body = lk[3], legs = lk[4], feet = lk[5], addons = lk[6]})
      end
      c.ativo.monstro:setText(s.monstro)
      c.ativo.barra:setPercent(math.floor(100 * (s.feito or 0) / math.max(1, s.alvo or 1)))
      c.ativo.barra:setText(string.format('%d / %d', s.feito or 0, s.alvo or 0))
      c.ativo.pontos:setText(string.format('Recompensa: %d pontos', s.pontos or 0))
      local pronta = (s.feito or 0) >= (s.alvo or 1)
      c.ativo.coletar:setEnabled(pronta)
      c.ativo.coletar.onClick = function() enviarTarefas('coletar', {slot = slot}) end
      c.ativo.cancelar:setEnabled(not pronta)
      c.ativo.cancelar.onClick = function()
        if janela.confirmar == 'tarefa' .. slot then
          janela.confirmar = nil
          enviarTarefas('lista', {slot = slot})
        else
          janela.confirmar = 'tarefa' .. slot
          janela.status:setText('Clique de novo para cancelar a tarefa de ' .. s.monstro .. ' (sem pontos).')
          janela.status:setColor('#ffd98a')
        end
      end
    else
      c.ativo:setVisible(false)
      c.escolha:setVisible(true)
      local grande = tamanhoGrande[slot] == true
      c.escolha.pequena:setOn(not grande)
      c.escolha.grande:setOn(grande)
      c.escolha.pequena.onClick = function() tamanhoGrande[slot] = false; desenharTarefas(ultimoTarefas) end
      c.escolha.grande.onClick = function() tamanhoGrande[slot] = true; desenharTarefas(ultimoTarefas) end
      for i, op in ipairs(s.opcoes or {}) do
        local b = g_ui.createWidget('PreyOpcao', c.escolha.opcoes)
        local abates = grande and op.abates * 2 or op.abates
        local pts = grande and math.floor(op.pontos * 2.5) or op.pontos
        b:setText(string.format('%s  (%d, %d pts)', op.nome, abates, pts))
        local lk = (s.looks or {})[i] or {}
        if (lk[1] or 0) > 0 then
          b.criatura:setOutfit({type = lk[1], head = lk[2], body = lk[3], legs = lk[4], feet = lk[5], addons = lk[6]})
        end
        b.onClick = function() enviarTarefas('escolher', {slot = slot, n = i, grande = grande}) end
      end
      if (s.gratisEm or 0) > 0 then
        c.escolha.novaLista:setText(string.format('Lista nova (%s gold)', formatar(s.custoLista)))
        c.escolha.novaLista:setTooltip('Gratis em ' .. tempoTarefa(s.gratisEm))
      else
        c.escolha.novaLista:setText('Lista nova (gratis)')
      end
      c.escolha.novaLista.onClick = function() enviarTarefas('lista', {slot = slot}) end
    end
  end
end

desenharLoja = function(d)
  ultimoTarefas = d
  if not janela or aba ~= 'loja' then return end
  marcarAbas()
  rodapePrey(nil)
  janela.colunas:destroyChildren()
  janela.coringas:setText(string.format('Pontos de tarefa: %d', d.pontos or 0))
  local lista = g_ui.createWidget('Panel', janela.colunas)
  lista:setWidth(720)
  lista:setLayout(UIVerticalLayout.create(lista))
  for i, o in ipairs(d.loja or {}) do
    local l = g_ui.createWidget('LojaLinha', lista)
    if (o.item or 0) > 0 then l.item:setItemId(o.item) else l.item:setVisible(false) end
    l.nome:setText(o.nome)
    l.preco:setText(string.format('%d pontos', o.preco))
    l.comprar:setEnabled((d.pontos or 0) >= o.preco)
    l.comprar.onClick = function() enviarTarefas('comprar', {n = i}) end
  end
end

function mostrarAba(nova)
  aba = nova
  if not janela then return end
  janela.confirmar = nil
  janela.status:setText('')
  if aba == 'prey' then
    if ultimoPrey then desenhar(ultimoPrey) end
    enviar('estado')
  else
    if ultimoTarefas then desenharTarefas(ultimoTarefas) end
    enviarTarefas('estado')
  end
end

local function onOpcodeTarefas(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' or not janela then return end
  local d = p.data or {}
  if p.action == 'estado' then
    desenharTarefas(d)
  elseif p.action == 'msg' then
    janela.status:setText(d.texto or '')
    janela.status:setColor(d.erro and '#ff7a6a' or '#7fd67f')
  end
end

-- ------------------------------------------------------------------ ponte para a janela de Prey oficial (game_prey)
-- A janela de Prey do OTClient fala com o servidor pelas mensagens de prey do Tibia atual, que o 8.60 nao tem.
-- Aqui preyRequest e preyAction viram acoes do opcode 206, e o estado do nosso Prey volta para ela pelos mesmos
-- eventos que o protocolo novo dispararia. Espacos 0 a 2 na janela = 1 a 3 no servidor.
local TIPO = {dano = 0, defesa = 1, xp = 2, loot = 3}
local originais = {}
local PONTE = {
  preyRequest = function() enviar('estado') end,
  preyAction = function(slot, acao, opcao)
    local n = slot + 1
    if acao == 0 then enviar('lista', {slot = n})
    elseif acao == 1 then enviar('bonus', {slot = n})
    elseif acao == 2 then enviar('escolher', {slot = n, n = (opcao or 0) + 1})
    elseif acao == 3 then enviar('todos', {slot = n})
    elseif acao == 4 then enviar('monstro', {slot = n, raceId = opcao})
    elseif acao == 5 then enviar('auto', {slot = n, modo = tostring(opcao or 0)})
    end
  end,
}

local function ponteEstado(d)
  local player = g_game.getLocalPlayer()
  if player and ResourceTypes then
    player:setResourceBalance(ResourceTypes.BANK_BALANCE, d.banco or 0)
    player:setResourceBalance(ResourceTypes.GOLD_EQUIPPED, d.mao or 0)
    player:setResourceBalance(ResourceTypes.PREY_WILDCARDS, d.coringas or 0)
  end
  local slots = d.slots or {}
  if slots[1] then signalcall(g_game.onPreyRerollPrice, slots[1].custoLista or 0) end
  for i, s in ipairs(slots) do
    local slot = i - 1
    if not s.liberado then
      signalcall(g_game.onPreyLocked, slot, 0, s.gratisEm or 0, d.coringas or 0)
    elseif s.ativo then
      signalcall(g_game.onPreyActive, slot, s.monstro, outfitDe(s.look) or {}, TIPO[s.bonus] or 4, s.valor or 0,
        s.estrelas or 0, s.resta or 0, s.gratisEm or 0, d.coringas or 0, s.auto or 0)
    else
      local outfits = {}
      for j = 1, #(s.opcoes or {}) do outfits[j] = outfitDe((s.looks or {})[j]) or {} end
      signalcall(g_game.onPreySelection, slot, s.opcoes or {}, outfits, s.gratisEm or 0, d.coringas or 0, s.auto or 0)
    end
  end
end

local function ligarPonte()
  for nome, f in pairs(PONTE) do
    if originais[nome] == nil then originais[nome] = g_game[nome] or false end
    g_game[nome] = f
  end
end

local function desligarPonte()
  for nome, f in pairs(originais) do g_game[nome] = f or nil end
  originais = {}
end

local function onOpcode(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' then return end
  local d = p.data or {}
  -- a janela oficial (game_prey) so recebe o estado quando esta ligada (recurso GamePrey); um erro nela nao pode
  -- impedir a nossa janela de desenhar
  local oficial = modules.game_prey and g_game.getFeature(GamePrey)
  if p.action == 'estado' then
    if oficial then pcall(ponteEstado, d) end
  elseif p.action == 'todos' and oficial then
    signalcall(g_game.onPreyListSelection, (d.slot or 1) - 1, d.racas or {}, d.gratisEm or 0, d.coringas or 0, d.auto or 0)
    return
  elseif p.action == 'msg' and d.erro and oficial and modules.game_prey.showMessage then
    modules.game_prey.showMessage(tr('Prey'), d.texto or '')
  end
  if not janela then return end
  if p.action == 'estado' then
    desenhar(d)
  elseif p.action == 'msg' then
    janela.status:setText(d.texto or '')
    janela.status:setColor(d.erro and '#ff7a6a' or '#7fd67f')
  end
end

-- a Prey fica na janela oficial (botao Prey Dialog); este botao abre as Tarefas de caca
function alternar()
  if janela then
    fechar()
    return
  end
  aba = 'prey'
  janela = g_ui.displayUI('ottibia_prey')
  -- o OT Tibia ainda nao tem Tarefas de caca: so a aba do Prey
  janela.abaTarefas:hide()
  janela.abaLoja:hide()
  if false then
    -- a Prey fica so na janela oficial (Prey Dialog): aqui ficam as Tarefas de caca e a Loja de tarefas
    janela.abaPrey:hide()
    janela.abaPrey:setWidth(0)
    janela.abaTarefas:setMarginLeft(0)
    janela:setText(tr('Tarefas de caça'))
    if aba == 'prey' then aba = 'tarefas' end
  end
  janela:show()
  janela:raise()
  janela:focus()
  if botao then botao:setOn(true) end
  mostrarAba(aba)
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, onOpcode)
  ProtocolGame.registerExtendedJSONOpcode(OPCODE_TAREFAS, onOpcodeTarefas)
  ligarPonte()
  connect(g_game, { onGameStart = avisar, onGameEnd = fechar })
  if modules.game_mainpanel and modules.game_mainpanel.addToggleButton then
    botao = modules.game_mainpanel.addToggleButton('preyOTTibiaButton', tr('Prey'), '/images/options/button_prey', alternar, false, 99996)
  end
  if g_game.isOnline() then avisar() end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE_TAREFAS)
  desligarPonte()
  disconnect(g_game, { onGameStart = avisar, onGameEnd = fechar })
  fechar()
  if botao then botao:destroy() botao = nil end
end
