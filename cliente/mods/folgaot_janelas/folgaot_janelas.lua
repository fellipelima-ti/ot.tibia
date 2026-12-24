--[[
	FolgaOt - ponte das janelas oficiais de Bencaos (modules/game_blessing) e Highscores (modules/game_highscore)
	As janelas do OTClient pedem os dados com mensagens do Tibia atual que o protocolo 8.60 nao tem. Aqui
	g_game.requestBless e g_game.requestHighscore viram o opcode 221, e a resposta do servidor
	(data/scripts/sistemas/janelas_oficiais.lua) volta para as janelas pelos mesmos eventos do protocolo novo.
	Tambem mostra o botao de bencaos do inventario (o modulo do inventario so mostra a partir da versao 10.00).
]]

local OPCODE = 221
ativo = true

local originais = {}
local bitsAntes = 0

local function enviar(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = d or {}}))
  end
end

local function lista(t)
  local r = {}
  for i = 1, 64 do
    local v = t and (t[i] or t[tostring(i)])
    if v == nil then break end
    r[i] = v
  end
  return r
end

local function bencaos(d)
  local blesses = {}
  for i, tem in ipairs(lista(d.bencaos)) do
    blesses[i] = {blessBitwise = 2 ^ i, playerBlessCount = tonumber(tem) or 0, store = 0}
  end
  local logs = {}
  for _, h in ipairs(lista(d.historico)) do
    logs[#logs + 1] = {timestamp = tonumber(h.t) or 0, colorMessage = 0, historyMessage = tostring(h.msg or '')}
  end
  local reducao = tonumber(d.reducao) or 0
  signalcall(g_game.onUpdateBlessDialog, {
    totalBless = #blesses, blesses = blesses, premium = 1, promotion = tonumber(d.promovido) or 0,
    pvpMinXpLoss = reducao, pvpMaxXpLoss = reducao, pveExpLoss = reducao,
    equipPvpLoss = tonumber(d.mochila) or 0, equipPveLoss = tonumber(d.itens) or 0, skull = 0, aol = 0, logs = logs,
  })
end

local function botao(d)
  local player = g_game.getLocalPlayer()
  local mod = modules.game_blessing
  if not player or not mod or not mod.onBlessingsChange then return end
  local bits = tonumber(d.bits) or 0
  pcall(mod.onBlessingsChange, player, bits, bitsAntes, tonumber(d.visual) or 1)
  bitsAntes = bits
end

local function ranking(d)
  local linhas = {}
  for _, l in ipairs(lista(d.linhas)) do
    -- {rank, nome, titulo, vocacao, mundo, level, ehJogador, pontos}
    linhas[#linhas + 1] = {tonumber(l[1]) or 0, tostring(l[2] or ''), '', tonumber(l[3]) or 0, d.servidor or 'FolgaOt',
      tonumber(l[4]) or 0, 1, tonumber(l[5]) or 0}
  end
  local vocacoes, categorias = {}, {}
  for _, v in ipairs(lista(d.vocacoes)) do vocacoes[#vocacoes + 1] = {tonumber(v[1]), tostring(v[2])} end
  for _, c in ipairs(lista(d.categorias)) do categorias[#categorias + 1] = {tonumber(c[1]), tostring(c[2])} end
  local servidor = d.servidor or 'FolgaOt'
  signalcall(g_game.onProcessHighscores, servidor, servidor, 1, 'FolgaOt', vocacoes, categorias,
    tonumber(d.pagina) or 1, tonumber(d.paginas) or 1, linhas, tonumber(d.hora) or os.time())
end

local function aoReceber(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' then return end
  local d = p.data or {}
  if p.action == 'bencaos' then
    bencaos(d)
  elseif p.action == 'botao' then
    botao(d)
  elseif p.action == 'ranking' then
    ranking(d)
  end
end

-- Analytics (modules/game_analyser): um lote por segundo de data/scripts/sistemas/tracker_hunt.lua (opcode 222)
local OPCODE_ANALYTICS = 222

local function criarItem(id, quantidade)
  local ok, item = pcall(Item.create, tonumber(id) or 0, tonumber(quantidade) or 1)
  if ok and item then
    pcall(function() item:setCount(tonumber(quantidade) or 1) end)
    return item
  end
end

local function aoAnalytics(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' or p.action ~= 'lote' then return end
  local d = p.data or {}
  for _, e in ipairs(lista(d.imp)) do
    -- {tipo (0 cura, 1 causado, 2 recebido), valor, elemento, atacante}
    signalcall(g_game.onImpactTracker, tonumber(e[1]) or 0, tonumber(e[2]) or 0, tonumber(e[3]) or 0, tostring(e[4] or ''))
  end
  for _, l in ipairs(lista(d.loot)) do
    local item = criarItem(l[1], l[2])
    if item then signalcall(g_game.onLootStats, item, tostring(l[3] or '')) end
  end
  for _, k in ipairs(lista(d.kill)) do
    local o = k.o or {}
    local outfit = {type = tonumber(o[1]) or 0, head = tonumber(o[2]) or 0, body = tonumber(o[3]) or 0,
      legs = tonumber(o[4]) or 0, feet = tonumber(o[5]) or 0, addons = tonumber(o[6]) or 0}
    local itens = {}
    for _, i in ipairs(lista(k.i)) do
      local item = criarItem(i[1], i[2])
      if item then itens[#itens + 1] = item end
    end
    signalcall(g_game.onKillTracker, tostring(k.n or ''), outfit, itens)
  end
  for _, s in ipairs(lista(d.sup)) do
    for _ = 1, math.min(200, tonumber(s[2]) or 1) do
      signalcall(g_game.onSupplyTracker, tonumber(s[1]) or 0)
    end
  end
end

local function mostrarBotaoBencaos()
  local inv = modules.game_inventory
  if not inv then return end
  local ui = inv.inventoryController and inv.inventoryController.ui
  if ui then
    for _, painel in ipairs({ui.offPanel, ui.onPanel}) do
      if painel and painel.blessings then painel.blessings:show() end
    end
  elseif inv.getButtonBlessings then
    local ok, b = pcall(inv.getButtonBlessings)
    if ok and b then b:show() end
  end
end

local function aoEntrar()
  bitsAntes = 0
  scheduleEvent(mostrarBotaoBencaos, 500)
  scheduleEvent(function()
    mostrarBotaoBencaos()
    enviar('botao')
  end, 3000)
end

local function ligar()
  if originais.ligado then return end
  originais.ligado = true
  originais.requestBless = g_game.requestBless
  originais.requestHighscore = g_game.requestHighscore
  g_game.requestBless = function(...)
    if g_game.getClientVersion() >= 1000 and originais.requestBless then
      return originais.requestBless(...)
    end
    enviar('bencaos')
  end
  g_game.requestHighscore = function(acao, categoria, vocacao, mundo, tipoMundo, battlEye, pagina, porPagina)
    if g_game.getClientVersion() >= 1310 and originais.requestHighscore then
      return originais.requestHighscore(acao, categoria, vocacao, mundo, tipoMundo, battlEye, pagina, porPagina)
    end
    vocacao = tonumber(vocacao) or 0
    enviar('ranking', {minha = tonumber(acao) or 0, categoria = tonumber(categoria) or 0,
      vocacao = (vocacao >= 1 and vocacao <= 15) and vocacao or 0, pagina = tonumber(pagina) or 1})
  end
end

local function desligar()
  if not originais.ligado then return end
  g_game.requestBless = originais.requestBless
  g_game.requestHighscore = originais.requestHighscore
  originais = {}
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
  ProtocolGame.registerExtendedJSONOpcode(OPCODE_ANALYTICS, aoAnalytics)
  connect(g_game, {onGameStart = aoEntrar})
  ligar()
  if g_game.isOnline() then aoEntrar() end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE_ANALYTICS)
  disconnect(g_game, {onGameStart = aoEntrar})
  desligar()
end
