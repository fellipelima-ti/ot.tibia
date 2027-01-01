-- FolgaOt - visual com profundidade
--
-- Shaders proprios no mapa (todos com vinheta leve, um pouco mais de cor e contraste), escolhidos pelo chao em volta:
--   deserto: ar tremendo de calor e tom quente | gelo: neve caindo e tom frio | pantano: neblina leve
--   caverna (andar abaixo do terreo): vinheta mais fechada | resto da superficie: padrao e, de vez em quando, chuva
-- Contorno vermelho pulsando no monstro que esta sendo atacado.
-- Ctrl+Shift+V liga/desliga (fica salvo). Tudo no cliente: nao muda nada no servidor.

local PASTA = '/mods/folgaot_visual/shaders/'
local IMAGENS = '/modules/game_shaders/images/'
local SHADERS = {
  padrao = {frag = 'padrao.frag'},
  caverna = {frag = 'caverna.frag'},
  calor = {frag = 'calor.frag'},
  neve = {frag = 'neve.frag', tex1 = IMAGENS .. 'snow'},
  neblina = {frag = 'neblina.frag', tex1 = IMAGENS .. 'clouds'},
  chuva = {frag = 'chuva.frag'},
}
local ALVO = 'FolgaOt - alvo'

-- pisos de cada regiao (ids do items.xml: sand / snow, ice / swamp, mud, swamp grass)
local PISOS = {
  deserto = {{104, 104}, {231, 231}, {614, 614}, {959, 966}, {979, 991}, {1703, 1715}, {4585, 4596}, {4749, 4772}, {5730, 5730}, {7738, 7738}, {8770, 8770}, {9174, 9174}, {9524, 9531}, {9720, 9732}, {10160, 10171}, {10228, 10243}, {10248, 10271}, {11925, 11925}, {11942, 11942}, {12262, 12274}, {12516, 12516}, {18400, 18405}, {19099, 19099}, {19401, 19404}, {20325, 20327}, {24437, 24437}, {28654, 28654}, {32382, 32410}},
  gelo = {{799, 800}, {6580, 6626}, {6683, 6686}, {6695, 6718}, {6757, 6760}, {6763, 6767}, {6838, 6838}, {6869, 6881}, {6925, 6952}, {7060, 7061}, {7107, 7107}, {7110, 7120}, {7145, 7157}, {7740, 7740}, {21965, 21965}, {30215, 30215}, {30218, 30218}, {30273, 30273}},
  pantano = {{4680, 4744}, {4874, 4879}, {6352, 6352}, {8716, 8716}, {9686, 9686}, {10605, 10605}, {12935, 12936}, {14238, 14238}, {16300, 16310}, {17601, 17616}, {17950, 17950}},
}
local REGIAO_DO_PISO = {}
for regiao, faixas in pairs(PISOS) do
  for _, f in ipairs(faixas) do
    for id = f[1], f[2] do
      REGIAO_DO_PISO[id] = regiao
    end
  end
end
local SHADER_DA_REGIAO = {deserto = 'calor', gelo = 'neve', pantano = 'neblina'}

local ligado = true
local registrados = false
local atual = nil
local evento = nil
local alvoAtual = nil
local chuvaAte, proximaChuva = 0, 0

local function nome(chave)
  return 'FolgaOt - ' .. chave
end

local function registrar()
  if registrados or not g_shaders then
    return registrados
  end
  local ok = pcall(function()
    for chave, s in pairs(SHADERS) do
      g_shaders.createFragmentShader(nome(chave), PASTA .. s.frag, false)
      if s.tex1 then
        g_shaders.addMultiTexture(nome(chave), s.tex1)
      end
      g_shaders.setupMapShader(nome(chave))
    end
    g_shaders.createFragmentShader(ALVO, PASTA .. 'alvo.frag', true)
    g_shaders.setupOutfitShader(ALVO)
  end)
  registrados = ok
  if not ok then
    g_logger.warning('[FolgaOt] visual: nao consegui carregar os shaders')
  end
  return ok
end

local function mapa()
  local gi = modules.game_interface
  return gi and gi.getMapPanel and gi.getMapPanel()
end

local function usar(chave)
  local m = mapa()
  if not m or chave == atual then
    return
  end
  atual = chave
  if chave then
    m:setShader(nome(chave), 800, 800)
  else
    m:setShader('Default', 0, 0)
  end
end

-- regiao pelo chao num quadrado de 7x7 em volta do jogador (precisa de pelo menos 30% dos pisos)
local function regiaoAqui(pos)
  local contagem, total = {}, 0
  for dx = -3, 3 do
    for dy = -3, 3 do
      local tile = g_map.getTile({x = pos.x + dx, y = pos.y + dy, z = pos.z})
      local chao = tile and tile:getGround()
      if chao then
        total = total + 1
        local r = REGIAO_DO_PISO[chao:getId()]
        if r then
          contagem[r] = (contagem[r] or 0) + 1
        end
      end
    end
  end
  local melhor, n = nil, 0
  for r, c in pairs(contagem) do
    if c > n then
      melhor, n = r, c
    end
  end
  if melhor and total > 0 and n / total >= 0.3 then
    return melhor
  end
  return nil
end

local function chovendo()
  -- chuva so neste cliente: a cada ~12 min, 30% de chance de chover por 3 a 5 min
  local agora = g_clock.seconds()
  if agora >= proximaChuva then
    proximaChuva = agora + 720
    if math.random() < 0.3 then
      chuvaAte = agora + math.random(180, 300)
    end
  end
  return agora < chuvaAte
end

local function atualizar()
  evento = nil
  if not ligado or not g_game.isOnline() then
    return
  end
  local jogador = g_game.getLocalPlayer()
  local pos = jogador and jogador:getPosition()
  if pos then
    local chave
    if pos.z > 7 then
      chave = 'caverna'
    else
      local r = regiaoAqui(pos)
      chave = SHADER_DA_REGIAO[r] or (chovendo() and 'chuva' or 'padrao')
    end
    usar(chave)
  end
  evento = scheduleEvent(atualizar, 1000)
end

local function limparAlvo()
  if alvoAtual then
    pcall(function() alvoAtual:setShader('') end)
    alvoAtual = nil
  end
end

local function mudouAlvo(criatura)
  limparAlvo()
  if ligado and registrados and criatura and not criatura:isPlayer() then
    criatura:setShader(ALVO)
    alvoAtual = criatura
  end
end

local function comecar()
  if not ligado or not registrar() then
    return
  end
  atual = nil
  if evento then
    removeEvent(evento)
  end
  evento = scheduleEvent(atualizar, 500)
end

local function parar()
  if evento then
    removeEvent(evento)
    evento = nil
  end
  limparAlvo()
  usar(nil)
end

local function alternar()
  ligado = not ligado
  g_settings.set('folgaotVisual', ligado)
  if ligado then
    comecar()
  else
    parar()
  end
  if modules.game_textmessage and modules.game_textmessage.displayStatusMessage then
    modules.game_textmessage.displayStatusMessage(ligado and 'Visual do FolgaOt ligado (Ctrl+Shift+V)' or
      'Visual do FolgaOt desligado (Ctrl+Shift+V)')
  end
end

local function fimDeJogo()
  parar()
end

function init()
  ligado = g_settings.getBoolean('folgaotVisual', true)
  math.randomseed(os.time())
  proximaChuva = g_clock.seconds() + math.random(120, 600)
  connect(g_game, {onGameStart = comecar, onGameEnd = fimDeJogo, onAttackingCreatureChange = mudouAlvo})
  g_keyboard.bindKeyDown('Ctrl+Shift+V', alternar)
  if g_game.isOnline() then
    comecar()
  end
end

function terminate()
  disconnect(g_game, {onGameStart = comecar, onGameEnd = fimDeJogo, onAttackingCreatureChange = mudouAlvo})
  g_keyboard.unbindKeyDown('Ctrl+Shift+V', alternar)
  parar()
end

-- outros mods podem perguntar/forcar
function visualLigado()
  return ligado
end
