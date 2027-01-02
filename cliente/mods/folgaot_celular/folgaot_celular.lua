-- FolgaOt - tela do jogo no celular
--
-- 1) Mapa: no celular o OTClient estica o mapa na tela toda. O servidor 8.60 manda so 18 colunas de mapa e, numa tela
--    larga, o que sobra nas laterais e pintado de "mar" (azul). Aqui o mapa fica na proporcao classica 15x11,
--    centralizado e na altura toda; as sobras viram faixas pretas, onde ficam o joystick e o inventario.
-- 2) Barra de cima limpa: so zoom, opcoes, loja, assistente e sair; o resto aparece no botao "Mais".
-- 3) Chat recolhivel: botao de chat na faixa da esquerda abre/fecha a janela do chat.
-- 5) Analogico: o do OTClient chama g_game.walk a cada 20 ms (50 pacotes/s) e o servidor derruba quem passa de 25/s
--    ("disconnected for exceeding packet per second limit"). Aqui so manda o proximo passo quando o anterior acabou.
-- 4) Atalhos de toque: pocao de vida, pocao de mana e magia de ataque em botoes grandes.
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

local function criarBotaoItem(pai, id)
  local b = g_ui.createWidget('UIItem', pai)
  b:setId(id)
  b:setSize({width = 62, height = 62})
  b:setVirtual(true)
  b:setBackgroundColor('#000000aa')
  b:setBorderWidth(2)
  b:setBorderColor('#c9a24a')
  b:setPhantom(false)
  return b
end

local function mostrarChat(mostrar)
  local gi = modules.game_interface
  local chat = gi and gi.getBottomPanel and gi.getBottomPanel()
  if not chat then return end
  chat:setVisible(mostrar)
  g_settings.set('folgaotChatCelular', mostrar)
  if botoes.chat then
    botoes.chat:setOpacity(mostrar and 1.0 or 0.55)
  end
end

local function montarPainel()
  if painel then return end
  local gi = modules.game_interface
  local raiz = gi and gi.getRootPanel and gi.getRootPanel()
  if not raiz then return end

  painel = g_ui.createWidget('UIWidget', raiz)
  painel:setId('folgaotAtalhosCelular')
  painel:setPhantom(true)
  painel:setFocusable(false)
  painel:setSize({width = 214, height = 140})
  painel:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  painel:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  local joystick = modules.game_joystick and modules.game_joystick.getPanel and modules.game_joystick.getPanel()
  painel:setMarginLeft(10)
  painel:setMarginBottom((joystick and joystick:getHeight() or 220) + 12)

  -- linha de cima: chat; linha de baixo: vida, mana, ataque
  botoes.chat = g_ui.createWidget('UIWidget', painel)
  botoes.chat:setSize({width = 52, height = 52})
  botoes.chat:setImageSource('/images/game/mobile/chat')
  botoes.chat:setBackgroundColor('#000000aa')
  botoes.chat:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  botoes.chat:addAnchor(AnchorTop, 'parent', AnchorTop)
  botoes.chat:setPhantom(false)
  botoes.chat.onClick = function()
    local gi2 = modules.game_interface
    local chat = gi2 and gi2.getBottomPanel and gi2.getBottomPanel()
    mostrarChat(not (chat and chat:isVisible()))
  end

  botoes.vida = criarBotaoItem(painel, 'folgaotVida')
  botoes.vida:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  botoes.vida:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  botoes.vida:setTooltip('Pocao de vida (segure para trocar)')
  tocar(botoes.vida, usarPocao, 'vida')

  botoes.mana = criarBotaoItem(painel, 'folgaotMana')
  botoes.mana:addAnchor(AnchorLeft, 'folgaotVida', AnchorRight)
  botoes.mana:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  botoes.mana:setMarginLeft(8)
  botoes.mana:setTooltip('Pocao de mana (segure para trocar)')
  tocar(botoes.mana, usarPocao, 'mana')

  botoes.ataque = g_ui.createWidget('UIWidget', painel)
  botoes.ataque:setId('folgaotAtaque')
  botoes.ataque:setSize({width = 62, height = 62})
  botoes.ataque:setImageSource('/images/game/mobile/attack')
  botoes.ataque:setBackgroundColor('#5a0d0daa')
  botoes.ataque:setBorderWidth(2)
  botoes.ataque:setBorderColor('#c9a24a')
  botoes.ataque:addAnchor(AnchorLeft, 'folgaotMana', AnchorRight)
  botoes.ataque:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  botoes.ataque:setMarginLeft(8)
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
  botoes.ataqueTexto:setMarginBottom(2)

  atualizarBotoes()
  mostrarChat(g_settings.getBoolean('folgaotChatCelular', true))
end

local function desmontarPainel()
  if painel then
    painel:destroy()
    painel = nil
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
  mapa:setKeepAspectRatio(true)
  mapa:setVisibleDimension({width = 15, height = 11})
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
