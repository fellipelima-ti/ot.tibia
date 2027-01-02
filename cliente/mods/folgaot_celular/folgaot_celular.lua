-- FolgaOt - tela do jogo no celular
--
-- 1) Mapa na tela toda, por baixo dos botoes transparentes. O 8.60 manda 18x14 quadrados; o que passasse disso era
--    pintado de "mar" (azul). Aqui o mapa usa ate 17x13 quadrados, na combinacao que melhor cabe na tela.
--    Coluna da esquerda: Use, Attack, Follow, Look e Chat. Analogico no canto de baixo a direita.
-- 2) Barra de cima limpa: so zoom, opcoes, loja, assistente e sair; o resto aparece no botao "Mais".
-- 3) Chat recolhivel: botao Chat na coluna da esquerda abre/fecha o chat (comeca fechado).
-- 5) Analogico: o do OTClient chama g_game.walk a cada 20 ms (50 pacotes/s) e o servidor derruba quem passa de 25/s
--    ("disconnected for exceeding packet per second limit"). Aqui so manda o proximo passo quando o anterior acabou.
-- 4) Atalhos de toque (acima do analogico): pocao de vida, pocao de mana e magia de ataque.
--    Toque = usa. Segurar (meio segundo) = troca a pocao/magia (fica salvo por personagem).

local aplicado = false
local painel = nil            -- faixa da esquerda com os botoes
local botoes = {}
local maisAberto = false
local escondidos = {}

local function celular()
  return g_platform and g_platform.isMobile and g_platform.isMobile()
end

-- ----------------------------------------------------------------------------------------------------------------
-- pocoes e magias
local POCOES_VIDA = {
  {id = 266, nivel = 0}, {id = 236, nivel = 50}, {id = 239, nivel = 80}, {id = 7643, nivel = 130},
  {id = 23375, nivel = 200}, {id = 7642, nivel = 80, spirit = true}, {id = 23374, nivel = 130, spirit = true},
}
local POCOES_MANA = {
  {id = 268, nivel = 0}, {id = 237, nivel = 50}, {id = 238, nivel = 80}, {id = 23373, nivel = 130},
  {id = 7642, nivel = 80, spirit = true}, {id = 23374, nivel = 130, spirit = true},
}
-- por vocacao base (1 sorcerer, 2 druid, 3 paladin, 4 knight, 9 monk); {palavras, nivel}
local ATAQUES = {
  [1] = {{'exori vis', 12}, {'exori mort', 16}, {'exori max vis', 100}},
  [2] = {{'exori tera', 13}, {'exori frigo', 15}, {'exori max frigo', 100}, {'exori max tera', 100}},
  [3] = {{'exori con', 23}, {'exori san', 40}},
  [4] = {{'exori ico', 16}, {'exori hur', 28}, {'exori', 35}, {'exori gran', 90}, {'exori min', 70}},
  [9] = {{'exori infir pug', 0}, {'exori pug', 14}, {'exori med pug', 70}},
}

local function vocacaoBase(v)
  v = tonumber(v) or 0
  if v >= 9 then return 9 end
  if v > 4 then return v - 4 end
  return v
end

local function chaveSalvar()
  return 'folgaotAtalhosCelular/' .. (g_game.getCharacterName() or 'padrao')
end

local function lerCfg()
  return g_settings.getNode(chaveSalvar()) or {}
end

local function salvarCfg(cfg)
  g_settings.setNode(chaveSalvar(), cfg)
  g_settings.save()
end

local function temNaMochila(id)
  local ok, item = pcall(g_game.findItemInContainers, id, -1, 0)
  return ok and item ~= nil
end

-- melhor pocao para o nivel (preferindo uma que esteja numa mochila aberta)
local function pocaoPadrao(lista, nivel)
  local melhor, melhorVisivel
  for _, p in ipairs(lista) do
    if nivel >= p.nivel then
      -- spirit potion so quando o jogador tem uma numa mochila aberta (paladin/monk); empate fica com a primeira
      if not p.spirit and (not melhor or p.nivel > melhor.nivel) then melhor = p end
      if temNaMochila(p.id) and (not melhorVisivel or p.nivel > melhorVisivel.nivel) then melhorVisivel = p end
    end
  end
  return (melhorVisivel or melhor or lista[1]).id
end

local function ataquePadrao(voc, nivel)
  local lista = ATAQUES[voc]
  if not lista then return nil end
  local melhor = lista[1][1]
  for _, a in ipairs(lista) do
    if nivel >= a[2] and a[2] <= 30 then melhor = a[1] end  -- padrao: magia de alvo unico, nivel baixo
  end
  return melhor
end

local function proximoDaLista(lista, atual, campo)
  for i, v in ipairs(lista) do
    local x = campo and v[campo] or v
    if x == atual then
      local n = lista[i % #lista + 1]
      return campo and n[campo] or n
    end
  end
  local n = lista[1]
  return campo and n[campo] or n
end

local function aviso(texto)
  if modules.game_textmessage and modules.game_textmessage.displayStatusMessage then
    modules.game_textmessage.displayStatusMessage(texto)
  end
end

-- ----------------------------------------------------------------------------------------------------------------
-- botoes de toque

local function atualizarBotoes()
  local jogador = g_game.getLocalPlayer()
  if not jogador or not botoes.vida then return end
  local cfg = lerCfg()
  local nivel = jogador:getLevel()
  botoes.vida:setItemId(cfg.vida or pocaoPadrao(POCOES_VIDA, nivel))
  botoes.mana:setItemId(cfg.mana or pocaoPadrao(POCOES_MANA, nivel))
  local magia = cfg.ataque or ataquePadrao(vocacaoBase(jogador:getVocation()), nivel) or '-'
  botoes.ataque.magia = magia
  botoes.ataque:setTooltip(magia)
  local curto = (magia:gsub('^exori%s*', '')):upper()
  botoes.ataqueTexto:setText(curto ~= '' and curto or 'EXORI')
end

local function usarPocao(botao)
  local jogador = g_game.getLocalPlayer()
  local item = botao:getItem()
  if jogador and item then
    g_game.useInventoryItemWith(item:getId(), jogador)
  end
end

local function usarAtaque()
  local magia = botoes.ataque and botoes.ataque.magia
  if magia and magia ~= '-' then
    g_game.talk(magia)
  end
end

local function trocar(qual)
  local jogador = g_game.getLocalPlayer()
  if not jogador then return end
  local cfg = lerCfg()
  if qual == 'vida' or qual == 'mana' then
    local lista = qual == 'vida' and POCOES_VIDA or POCOES_MANA
    cfg[qual] = proximoDaLista(lista, botoes[qual]:getItem() and botoes[qual]:getItem():getId(), 'id')
    salvarCfg(cfg)
    atualizarBotoes()
    aviso('Atalho de ' .. qual .. ' trocado (segure de novo para trocar mais)')
  elseif qual == 'ataque' then
    local lista = ATAQUES[vocacaoBase(jogador:getVocation())]
    if not lista then return end
    local nomes = {}
    for _, a in ipairs(lista) do nomes[#nomes + 1] = a[1] end
    cfg.ataque = proximoDaLista(nomes, botoes.ataque.magia)
    salvarCfg(cfg)
    atualizarBotoes()
    aviso('Magia do atalho: ' .. cfg.ataque .. ' (segure de novo para trocar)')
  end
end

-- toque curto = acao; segurar 500 ms = troca
local function tocar(widget, acao, qual)
  widget.onMousePress = function(w)
    w.apertouEm = g_clock.millis()
    w:setOpacity(0.7)
    return true
  end
  widget.onMouseRelease = function(w, pos)
    w:setOpacity(1.0)
    local tempo = g_clock.millis() - (w.apertouEm or g_clock.millis())
    w.apertouEm = nil
    if not w:containsPoint(pos) then return true end
    if tempo >= 500 then
      trocar(qual)
    else
      acao(w)
    end
    return true
  end
end

-- layout no estilo "mapa na tela toda": botoes transparentes por cima do mapa
--   esquerda: Use, Attack, Follow, Look e Chat em coluna | direita embaixo: analogico | acima dele: pocoes e ataque
local LARGURA_COLUNA = 84
local TAM_ATALHO = 52

local function topoDaTela()
  local tm = modules.client_topmenu
  local menu = tm and tm.getTopMenu and tm.getTopMenu()
  return (menu and menu:isVisible()) and menu:getHeight() or 0
end

local function arrumarColunaEsquerda()
  local sc = modules.game_shortcuts and modules.game_shortcuts.getPanel and modules.game_shortcuts.getPanel()
  if not sc then return nil end
  local icones = sc:getChildById('shortcutIcons')
  if not icones then return nil end
  local ordem = {'use', 'attack', 'follow', 'look'}
  sc:breakAnchors()
  sc:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  sc:addAnchor(AnchorTop, 'parent', AnchorTop)
  sc:setMarginTop(topoDaTela() + 46)          -- abaixo das barras de vida/mana
  sc:setMarginLeft(4)
  sc:setSize({width = LARGURA_COLUNA, height = #ordem * 72 + 70})
  sc:setBackgroundColor('#00000000')
  local anterior
  for i, id in ipairs(ordem) do
    local w = icones:getChildById(id)
    if w then
      w:breakAnchors()
      w:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
      if anterior then
        w:addAnchor(AnchorTop, anterior, AnchorBottom)
      else
        w:addAnchor(AnchorTop, 'parent', AnchorTop)
      end
      w:setMarginTop(i == 1 and 0 or 8)
      w:setMarginLeft(0)
      w:setMarginRight(0)
      w:setOpacity(0.85)
      anterior = id
    end
  end
  return sc
end

local function arrumarAnalogico()
  local js = modules.game_joystick and modules.game_joystick.getPanel and modules.game_joystick.getPanel()
  if not js then return nil end
  js:breakAnchors()
  js:addAnchor(AnchorRight, 'parent', AnchorRight)
  js:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  js:setMarginRight(6)
  js:setMarginBottom(6)
  js:setBackgroundColor('#00000000')
  js:setOpacity(0.8)
  return js
end

-- barra de acoes (magias/itens) sempre colada no pe da tela; o chat, quando aberto, fica logo acima dela.
-- (no OTClient ela fica presa no divisor do chat: com o chat escondido, ficava parada no meio da tela)
local function arrumarBarraDeAcoes()
  local gi = modules.game_interface
  local barra = gi and gi.getBottomActionPanel and gi.getBottomActionPanel()
  local chat = gi and gi.getBottomPanel and gi.getBottomPanel()
  if not barra then return 0 end
  barra:breakAnchors()
  barra:addAnchor(AnchorLeft, 'bottomSplitter', AnchorLeft)
  barra:addAnchor(AnchorRight, 'bottomSplitter', AnchorRight)
  barra:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  barra:setMarginBottom(2)
  if chat then
    chat:breakAnchors()
    chat:addAnchor(AnchorLeft, 'bottomSplitter', AnchorLeft)
    chat:addAnchor(AnchorRight, 'bottomSplitter', AnchorRight)
    chat:addAnchor(AnchorBottom, 'gameBottomActionPanel', AnchorTop)
  end
  return barra:getHeight()
end

local function mostrarChat(mostrar)
  local gi = modules.game_interface
  local chat = gi and gi.getBottomPanel and gi.getBottomPanel()
  if not chat then return end
  chat:setVisible(mostrar)
  g_settings.set('folgaotChatCelular', mostrar)
  if botoes.chat then
    botoes.chat:setOpacity(mostrar and 1.0 or 0.6)
  end
end

local function criarBotaoItem(pai, id)
  local b = g_ui.createWidget('UIItem', pai)
  b:setId(id)
  b:setSize({width = TAM_ATALHO, height = TAM_ATALHO})
  b:setVirtual(true)
  b:setBackgroundColor('#00000055')
  b:setBorderWidth(1)
  b:setBorderColor('#c9a24a99')
  b:setOpacity(0.9)
  b:setPhantom(false)
  return b
end

local function montarPainel()
  local gi = modules.game_interface
  local raiz = gi and gi.getRootPanel and gi.getRootPanel()
  if not raiz then return end

  local sc = arrumarColunaEsquerda()
  local js = arrumarAnalogico()
  local alturaBarra = arrumarBarraDeAcoes()

  -- painel da direita (minimapa, inventario, mochilas) para antes dos atalhos e do analogico
  local direita = gi.getRightPanel and gi.getRightPanel()
  if direita and js then
    direita:setMarginBottom(js:getHeight() + 8)
  end
  local esquerda = gi.getLeftPanel and gi.getLeftPanel()
  if esquerda then
    esquerda:setMarginBottom(0)
  end

  if painel then
    painel:setMarginRight((js and js:getWidth() or 175) + 14)
    painel:setMarginBottom((alturaBarra or 0) + 10)
    return
  end

  -- chat: ultimo botao da coluna da esquerda (fora do shortcutIcons, que o modulo de atalhos percorre)
  if sc then
    botoes.chat = g_ui.createWidget('UIWidget', sc)
    botoes.chat:setId('folgaotChat')
    botoes.chat:setSize({width = 56, height = 56})
    botoes.chat:setImageSource('/images/game/mobile/chat')
    botoes.chat:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    botoes.chat:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    botoes.chat:setPhantom(false)
    botoes.chat.onClick = function()
      local gi2 = modules.game_interface
      local chat = gi2 and gi2.getBottomPanel and gi2.getBottomPanel()
      mostrarChat(not (chat and chat:isVisible()))
    end
  end

  -- pocao de vida, pocao de mana e ataque: fileira logo acima do analogico
  painel = g_ui.createWidget('UIWidget', raiz)
  painel:setId('folgaotAtalhosCelular')
  painel:setPhantom(true)
  painel:setFocusable(false)
  painel:setSize({width = TAM_ATALHO, height = TAM_ATALHO * 3 + 12})
  painel:addAnchor(AnchorRight, 'parent', AnchorRight)
  painel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  painel:setMarginRight((js and js:getWidth() or 175) + 14)
  painel:setMarginBottom((alturaBarra or 0) + 10)

  botoes.ataque = g_ui.createWidget('UIWidget', painel)
  botoes.ataque:setId('folgaotAtaque')
  botoes.ataque:setSize({width = TAM_ATALHO, height = TAM_ATALHO})
  botoes.ataque:setImageSource('/images/game/mobile/attack')
  botoes.ataque:setBackgroundColor('#5a0d0d55')
  botoes.ataque:setBorderWidth(1)
  botoes.ataque:setBorderColor('#c9a24a99')
  botoes.ataque:setOpacity(0.9)
  botoes.ataque:addAnchor(AnchorRight, 'parent', AnchorRight)
  botoes.ataque:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  botoes.ataque:setPhantom(false)
  tocar(botoes.ataque, usarAtaque, 'ataque')
  botoes.ataqueTexto = g_ui.createWidget('UILabel', botoes.ataque)
  botoes.ataqueTexto:setPhantom(true)
  botoes.ataqueTexto:setTextAlign(AlignCenter)
  botoes.ataqueTexto:setColor('#ffffff')
  botoes.ataqueTexto:setFont('Verdana Bold-11px-outline')
  botoes.ataqueTexto:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  botoes.ataqueTexto:addAnchor(AnchorRight, 'parent', AnchorRight)
  botoes.ataqueTexto:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  botoes.ataqueTexto:setHeight(14)
  botoes.ataqueTexto:setMarginBottom(1)

  botoes.mana = criarBotaoItem(painel, 'folgaotMana')
  botoes.mana:addAnchor(AnchorRight, 'parent', AnchorRight)
  botoes.mana:addAnchor(AnchorBottom, 'folgaotAtaque', AnchorTop)
  botoes.mana:setMarginBottom(6)
  botoes.mana:setTooltip('Pocao de mana (segure para trocar)')
  tocar(botoes.mana, usarPocao, 'mana')

  botoes.vida = criarBotaoItem(painel, 'folgaotVida')
  botoes.vida:addAnchor(AnchorRight, 'parent', AnchorRight)
  botoes.vida:addAnchor(AnchorBottom, 'folgaotMana', AnchorTop)
  botoes.vida:setMarginBottom(6)
  botoes.vida:setTooltip('Pocao de vida (segure para trocar)')
  tocar(botoes.vida, usarPocao, 'vida')

  atualizarBotoes()
  -- chat comeca escondido (abre no botao Chat); depois lembra a escolha do jogador
  mostrarChat(g_settings.getBoolean('folgaotChatCelular', false))
end

local function desmontarPainel()
  if painel then
    painel:destroy()
    painel = nil
  end
  if botoes.chat then
    botoes.chat:destroy()
  end
  botoes = {}
  local gi = modules.game_interface
  local chat = gi and gi.getBottomPanel and gi.getBottomPanel()
  if chat then chat:setVisible(true) end
end

-- ----------------------------------------------------------------------------------------------------------------
-- barra de cima limpa

local MANTER = {'zoom', 'option', 'logout', 'exit', 'store', 'shop', 'assistente', 'folgaotmais'}

local function manter(id)
  id = tostring(id or ''):lower()
  for _, m in ipairs(MANTER) do
    if id:find(m, 1, true) then return true end
  end
  return false
end

local function paineisDaBarra()
  local tm = modules.client_topmenu
  local menu = tm and tm.getTopMenu and tm.getTopMenu()
  if not menu then return {} end
  local lista = {}
  for _, id in ipairs({'leftButtonsPanel', 'rightButtonsPanel', 'rightGameButtonsPanel', 'topLeftButtonsPanel',
    'topLeftTogglesPanel'}) do
    local p = menu:recursiveGetChildById(id)
    if p then lista[#lista + 1] = p end
  end
  return lista
end

local function limparBarra()
  for _, p in ipairs(paineisDaBarra()) do
    for _, b in ipairs(p:getChildren()) do
      if not manter(b:getId()) and (b:isVisible() or escondidos[b]) then
        escondidos[b] = true
        b:setVisible(maisAberto)
      end
    end
  end
  -- discord/youtube/jogadores online no canto esquerdo ocupam espaco no celular
  local tm = modules.client_topmenu
  local menu = tm and tm.getTopMenu and tm.getTopMenu()
  if menu then
    for _, id in ipairs({'topLeftDiscord', 'topLeftYoutube'}) do
      local w = menu:recursiveGetChildById(id)
      if w then w:setVisible(false) end
    end
  end
end

local function alternarMais()
  maisAberto = not maisAberto
  limparBarra()
end

local function montarBarra()
  local tm = modules.client_topmenu
  if tm and tm.addTopRightToggleButton and not (tm.getButton and tm.getButton('folgaotMais')) then
    pcall(tm.addTopRightToggleButton, 'folgaotMais', 'Mais botoes', '/images/topbuttons/buttons', alternarMais, true)
  end
  limparBarra()
end

-- ----------------------------------------------------------------------------------------------------------------
-- analogico sem inundar o servidor

local ultimoPasso = 0

local function andarAnalogico(dir)
  local jogador = g_game.getLocalPlayer()
  if not jogador or not g_game.isOnline() then return end
  local agora = g_clock.millis()
  if agora - ultimoPasso < 90 then return end          -- nunca mais que ~11 pedidos por segundo
  if jogador:isAutoWalking() then
    jogador:stopAutoWalk()
    g_game.stop()
    ultimoPasso = agora
    return
  end
  if not jogador:canWalk() then return end             -- ainda no meio do passo anterior
  if g_game.isFollowing() then g_game.cancelFollow() end
  ultimoPasso = agora
  if g_game.getFeature(GameAllowPreWalk) then
    local destino = Position.translatedToDirection(jogador:getPosition(), dir)
    local tile = g_map.getTile(destino)
    if tile and tile:isWalkable() then
      jogador:preWalk(dir)
    end
  end
  if modules.game_interface then
    modules.game_interface.lastManualWalk = agora
  end
  g_game.walk(dir)
end

local function ligarAnalogico()
  local js = modules.game_joystick
  if js and js.addOnJoystickMoveListener then
    js.addOnJoystickMoveListener(andarAnalogico)
  end
end

-- ----------------------------------------------------------------------------------------------------------------

local function ajustar()
  local gi = modules.game_interface
  if not celular() or not gi or not gi.getMapPanel or not g_game.isOnline() then
    return
  end
  local mapa = gi.getMapPanel()
  if not mapa then
    return
  end
  -- mapa na tela toda, por baixo dos botoes. O 8.60 conhece 18x14 quadrados em volta do personagem: ate 17 de
  -- largura e 13 de altura tem chao de verdade (sem o "mar" azul). Escolhe a combinacao que menos estica.
  local larg, alt = mapa:getWidth(), mapa:getHeight()
  if larg > 0 and alt > 0 then
    local proporcao = larg / alt
    local melhorW, melhorH, melhorErro = 17, 9, math.huge
    for _, w in ipairs({15, 17}) do
      for h = 7, 13, 2 do
        local erro = math.abs(math.log((w / h) / proporcao))
        if erro < melhorErro then
          melhorW, melhorH, melhorErro = w, h, erro
        end
      end
    end
    mapa:setKeepAspectRatio(false)
    mapa:setLimitVisibleRange(true)
    pcall(function() mapa:setLimitVisibleDimension(false) end)
    mapa:setVisibleDimension({width = melhorW, height = melhorH})
    mapa:setZoom(melhorH)
  end
  mapa:setBackgroundColor('#000000')

  -- chat: no maximo 28% da altura da tela, so na primeira vez (depois respeita o que o jogador ajustar)
  if not aplicado then
    aplicado = true
    local chat = gi.getBottomPanel and gi.getBottomPanel()
    local root = g_ui.getRootWidget()
    if chat and root then
      local maximo = math.floor(root:getHeight() * 0.28)
      if chat:getHeight() > maximo and maximo >= 90 then
        chat:setHeight(maximo)
      end
    end
  end
  pcall(ligarAnalogico)
  pcall(montarPainel)
  pcall(atualizarBotoes)
  pcall(montarBarra)
end

local function ajustarDepois()
  -- o game_interface monta o modo de tela depois do onGameStart: ajusta em seguida e mais uma vez por garantia
  scheduleEvent(ajustar, 300)
  scheduleEvent(ajustar, 1500)
end

local function fimDeJogo()
  aplicado = false
  pcall(desmontarPainel)
end

local function subiuNivel()
  pcall(atualizarBotoes)
end

function init()
  if not celular() then
    return
  end
  connect(g_game, {onGameStart = ajustarDepois, onGameEnd = fimDeJogo})
  connect(g_window, {onResize = ajustarDepois})
  connect(LocalPlayer, {onLevelChange = subiuNivel})
  pcall(ligarAnalogico)
  if g_game.isOnline() then
    ajustarDepois()
  end
end

function terminate()
  if not celular() then
    return
  end
  disconnect(g_game, {onGameStart = ajustarDepois, onGameEnd = fimDeJogo})
  disconnect(g_window, {onResize = ajustarDepois})
  disconnect(LocalPlayer, {onLevelChange = subiuNivel})
  pcall(desmontarPainel)
end
