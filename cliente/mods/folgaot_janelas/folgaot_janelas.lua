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
  for i = 1, 1000 do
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

-- Quick Loot (modules/game_quickloot): listas e "Loot corpse" pelo opcode 223 (data/scripts/sistemas/quick_loot.lua).
-- As listas ficam no servidor (as mesmas do !autoloot); ate elas chegarem, o envio da lista local e ignorado para
-- nao apagar a lista do servidor com uma lista vazia do cliente.
local OPCODE_QL = 223
local qlRecebido = false

local function enviarQL(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE_QL, json.encode({action = acao, data = d or {}}))
  end
end

local function numeros(t)
  local r = {}
  for _, v in ipairs(lista(t)) do
    local n = tonumber(v)
    if n then r[#r + 1] = n end
  end
  return r
end

local function aoQuickLoot(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' or p.action ~= 'listas' then return end
  local d = p.data or {}
  local mod = modules.game_quickloot
  local QL = mod and mod.QuickLoot
  if not QL or not QL.data then return end
  QL.data.loots = QL.data.loots or {}
  QL.data.loots[1] = numeros(d.pulados)
  QL.data.loots[2] = numeros(d.aceitos)
  QL.data.filter = d.modo == 'aceitar' and 2 or 1
  -- so atualiza a janela: QL.filter reenviaria a lista e gravaria um modo que o jogador nao escolheu
  -- (para o VIP, o modo escolhido liga o autoloot)
  local ui = mod.quickLootController and mod.quickLootController.ui
  if ui and ui.filters then
    local aceitar = QL.data.filter == 2
    local nome = aceitar and 'Accepted' or 'Skipped'
    pcall(function()
      ui.filters.accepted:setChecked(aceitar)
      ui.filters.skipped:setChecked(not aceitar)
      ui.filters.add:setText(string.format('Add to %s Loot List', nome))
      ui.filters.clear:setText(string.format('Clear %s Loot List', nome))
    end)
  end
  if QL.loadFilterItems then pcall(QL.loadFilterItems) end
  qlRecebido = true
end

local function ehCorpoNoChao(thing)
  if not thing or not thing.isLyingCorpse then return false end
  local ok, corpo = pcall(function() return thing:isLyingCorpse() end)
  local pos = thing:getPosition()
  return ok and corpo and pos and pos.x ~= 0xffff
end

-- Task Board (modules/game_taskboard): Bounty, Weekly e Shop pelo opcode 224 (data/scripts/sistemas/quadro_tarefas.lua)
local OPCODE_TB = 224

local function enviarTB(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE_TB, json.encode({action = acao, data = d or {}}))
  end
end

local function aoTaskBoard(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' then return end
  local d = p.data or {}
  if p.action == 'bounty' then
    signalcall(g_game.onBountyTaskData, d.cab or {}, lista(d.monstros), lista(d.talisma))
  elseif p.action == 'semana' then
    signalcall(g_game.onWeeklyTaskData, d.cab or {}, lista(d.monstros), lista(d.itens))
  elseif p.action == 'soulseals' then
    -- a lista vem do !soulseal (data/scripts/sistemas/quadro_tarefas.lua); nome e aparencia saem dos dados do cliente
    signalcall(g_game.onSoulsealsData, lista(d.itens))
  elseif p.action == 'preferidos' then
    local racas = {}
    for _, r in ipairs(lista(d.racas)) do racas[#racas + 1] = tonumber(r) end
    signalcall(g_game.onBountyPreferredData, lista(d.slots), tonumber(d.custo) or 0, racas)
  elseif p.action == 'loja' then
    signalcall(g_game.onTaskHuntingShopData, lista(d.itens))
  elseif p.action == 'compra' then
    signalcall(g_game.onTaskHuntingShopResult, tonumber(d.id) or 0, tonumber(d.resultado) or 0)
  elseif p.action == 'abate' then
    local evento = d.tipo == 'bounty' and g_game.onBountyKillUpdate or g_game.onWeeklyKillUpdate
    signalcall(evento, tonumber(d.raceId) or 0, tonumber(d.cur) or 0, tonumber(d.total) or 0, tonumber(d.feito) or 0)
  elseif p.action == 'saldos' then
    local player = g_game.getLocalPlayer()
    if player and player.setResourceBalance and ResourceTypes then
      pcall(function()
        if ResourceTypes.TASK_HUNTING then player:setResourceBalance(ResourceTypes.TASK_HUNTING, tonumber(d.tarefa) or 0) end
        if ResourceTypes.BOUNTY_POINTS then player:setResourceBalance(ResourceTypes.BOUNTY_POINTS, tonumber(d.bounty) or 0) end
        if ResourceTypes.SOULSEALS then player:setResourceBalance(ResourceTypes.SOULSEALS, tonumber(d.selos) or 0) end
      end)
    end
  end
end

local function avisoTB(texto)
  if modules.game_textmessage and modules.game_textmessage.displayFailureMessage then
    modules.game_textmessage.displayFailureMessage(tr(texto))
  end
end

-- experiencia em 64 bits (opcode 225, data/scripts/sistemas/janelas_oficiais.lua): o cliente pede, o servidor
-- responde "ok" e so depois manda a experiencia em 64 bits; a leitura de 64 bits liga ao receber o "ok"
local OPCODE_EXP = 225

local function aoExperiencia(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if ok and type(p) == 'table' and p.action == 'ok' and GameDoubleExperience then
    g_game.enableFeature(GameDoubleExperience)
  end
end

local function desligarExperiencia64()
  if GameDoubleExperience and g_game.getClientVersion() < 1100 then
    g_game.disableFeature(GameDoubleExperience)
  end
end

local function aoSair()
  desligarExperiencia64()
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
  if GameDoubleExperience and not g_game.getFeature(GameDoubleExperience) then
    local protocolo = g_game.getProtocolGame()
    if protocolo then protocolo:sendExtendedOpcode(OPCODE_EXP, json.encode({action = 'ligar', data = {}})) end
  end
  qlRecebido = false
  scheduleEvent(function() enviarQL('listas') end, 1500)
  scheduleEvent(function() enviarTB('saldos') end, 2500)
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
  originais.requestQuickLootBlackWhiteList = g_game.requestQuickLootBlackWhiteList
  originais.sendQuickLoot = g_game.sendQuickLoot
  originais.openContainerQuickLoot = g_game.openContainerQuickLoot
  local function quickLootReal()
    return g_game.getFeature(GameThingQuickLoot)
  end
  g_game.requestQuickLootBlackWhiteList = function(filtro, tamanho, itens)
    if quickLootReal() and originais.requestQuickLootBlackWhiteList then
      return originais.requestQuickLootBlackWhiteList(filtro, tamanho, itens)
    end
    if not qlRecebido then return end
    enviarQL('filtro', {filtro = tonumber(filtro) or 0, ids = numeros(itens)})
  end
  g_game.sendQuickLoot = function(variante, thing, ...)
    if quickLootReal() and originais.sendQuickLoot then
      return originais.sendQuickLoot(variante, thing, ...)
    end
    if tonumber(variante) == 2 or not thing then
      enviarQL('perto')
    else
      local pos = thing:getPosition()
      if pos then enviarQL('lootar', {x = pos.x, y = pos.y, z = pos.z}) end
    end
  end
  g_game.openContainerQuickLoot = function(...)
    if quickLootReal() and originais.openContainerQuickLoot then
      return originais.openContainerQuickLoot(...)
    end
    if modules.game_textmessage and modules.game_textmessage.displayFailureMessage then
      modules.game_textmessage.displayFailureMessage(tr('No FolgaOt o loot vai para a LootFOC (ou a mochila); o gold, para o banco com !autoloot gold.'))
    end
  end
  -- Task Board
  local tbNomes = {'bountyTaskAction', 'bountyTalismanUpgrade', 'weeklyTaskAction', 'taskHuntingShopRequest',
    'taskHuntingShopPurchase', 'bountyPreferredAction', 'soulsealFightAction', 'sendRequestUsefulThings'}
  for _, nome in ipairs(tbNomes) do originais[nome] = g_game[nome] end
  local function tbReal() return g_game.getClientVersion() >= 1512 end
  local function ponte(nome, f)
    g_game[nome] = function(...)
      if tbReal() and originais[nome] then return originais[nome](...) end
      return f(...)
    end
  end
  ponte('bountyTaskAction', function(acao, n) enviarTB('bounty', {acao = tonumber(acao) or 4, n = tonumber(n) or 0}) end)
  ponte('bountyTalismanUpgrade', function(n) enviarTB('talisma', {n = tonumber(n) or 0}) end)
  ponte('weeklyTaskAction', function(acao, n) enviarTB('semana', {acao = tonumber(acao) or 2, n = tonumber(n) or 0}) end)
  ponte('taskHuntingShopRequest', function() enviarTB('loja') end)
  ponte('taskHuntingShopPurchase', function(id) enviarTB('comprar', {n = tonumber(id) or 0}) end)
  ponte('bountyPreferredAction', function(acao, slot, raca)
    enviarTB('preferido', {acao = tonumber(acao) or 0, slot = tonumber(slot) or 0, raca = tonumber(raca) or 0})
  end)
  ponte('soulsealFightAction', function(raca) enviarTB('soulseal', {raca = tonumber(raca) or 0}) end)
  ponte('sendRequestUsefulThings', function()
    if modules.game_shop and modules.game_shop.toggle then modules.game_shop.toggle() end
  end)
  local gi = modules.game_interface
  if gi and gi.addMenuHook then
    gi.addMenuHook('folgaot_quickloot', tr('Loot corpse'), function(menuPosition, lookThing, useThing)
      g_game.sendQuickLoot(1, useThing or lookThing)
    end, function(menuPosition, lookThing, useThing)
      return not quickLootReal() and ehCorpoNoChao(useThing or lookThing)
    end)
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
  g_game.requestQuickLootBlackWhiteList = originais.requestQuickLootBlackWhiteList
  g_game.sendQuickLoot = originais.sendQuickLoot
  g_game.openContainerQuickLoot = originais.openContainerQuickLoot
  local gi = modules.game_interface
  if gi and gi.removeMenuHook then gi.removeMenuHook('folgaot_quickloot') end
  for _, nome in ipairs({'bountyTaskAction', 'bountyTalismanUpgrade', 'weeklyTaskAction', 'taskHuntingShopRequest',
    'taskHuntingShopPurchase', 'bountyPreferredAction', 'soulsealFightAction', 'sendRequestUsefulThings'}) do
    g_game[nome] = originais[nome]
  end
  originais = {}
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
  ProtocolGame.registerExtendedJSONOpcode(OPCODE_ANALYTICS, aoAnalytics)
  ProtocolGame.registerExtendedJSONOpcode(OPCODE_QL, aoQuickLoot)
  ProtocolGame.registerExtendedJSONOpcode(OPCODE_TB, aoTaskBoard)
  ProtocolGame.registerExtendedJSONOpcode(OPCODE_EXP, aoExperiencia)
  desligarExperiencia64()
  connect(g_game, {onGameStart = aoEntrar, onGameEnd = aoSair})
  ligar()
  if g_game.isOnline() then aoEntrar() end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE_ANALYTICS)
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE_QL)
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE_TB)
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE_EXP)
  disconnect(g_game, {onGameStart = aoEntrar, onGameEnd = aoSair})
  desligar()
end
