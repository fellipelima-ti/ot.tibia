-- OT Tibia: janela do santuario de imbuement (servidor: data/scripts/sistemas/imbuements.lua e janela_imbuement.lua, opcode 204)
local OPCODE = 204
local janela = nil
local dados = nil
local catalogo = {}  -- tipo -> {nome, niveis = {{texto, gold, mats = {{nome, qtd}}}}}
local maxPorItem = 2
local slotSel = nil
local escolha = nil -- {tipo, nivel}

local function enviar(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = d or {}}))
  end
end

local function avisar()
  enviar('ola')
end

local function formatar(n)
  local s = tostring(math.floor(tonumber(n) or 0))
  local r
  repeat
    s, r = s:gsub('^(%d+)(%d%d%d)', '%1.%2')
  until r == 0
  return s
end

function fechar()
  if janela then
    janela:destroy()
    janela = nil
  end
end

-- item do estado: {slot, nomeSlot, clientId, nome, tem = {{tipo, texto, resta}}, pode = {tipo}}
local function itemSel()
  if not dados then return nil end
  for _, it in ipairs(dados.itens or {}) do
    if it[1] == slotSel then return it end
  end
  return nil
end

-- nivel com custo e se o jogador tem tudo
local function nivel(tipo, n)
  local c = catalogo[tipo]
  if not c then return nil end
  local niv = c.niveis[n]
  local mats, ok = {}, (dados.gold or 0) >= niv[2]
  for _, m in ipairs(niv[3]) do
    local tem = (dados.mats or {})[m[1]] or 0
    if tem < m[2] then ok = false end
    mats[#mats + 1] = {nome = m[1], qtd = m[2], tem = tem}
  end
  return {texto = niv[1], gold = niv[2], mats = mats, ok = ok}
end

local function mostrarDetalhe(niv)
  if not janela then return end
  local p = {}
  for _, m in ipairs(niv.mats) do
    p[#p + 1] = string.format('%d %s (voce tem %d)', m.qtd, m.nome, m.tem)
  end
  janela.detalhe:setText(niv.texto .. '\nCusto: ' .. formatar(niv.gold) .. ' gold + ' .. table.concat(p, ', ') ..
    (niv.ok and '' or '\nFaltam materiais ou gold.'))
  janela.detalhe:setColor(niv.ok and '#c8bba8' or '#ff9a8a')
  janela.imbuir:setEnabled(niv.ok)
end

local function desenharItem()
  if not janela then return end
  local it = itemSel()
  janela.atuais:destroyChildren()
  janela.opcoes:destroyChildren()
  escolha = nil
  janela.imbuir:setEnabled(false)
  janela.detalhe:setText('Clique num nivel para ver o custo.')
  if not it then
    janela.tituloAtuais:setText('Equipe um item (arma, escudo, capacete, armadura, calca ou bota).')
    return
  end
  janela.tituloAtuais:setText(string.format('%s (%s): %d de %d imbuements', it[4], it[2], #it[5], maxPorItem))
  for _, t in ipairs(it[5]) do
    local w = g_ui.createWidget('ImbueAtual', janela.atuais)
    w.texto:setText(t[2] .. ' - resta ' .. t[3])
    w.remover.onClick = function()
      enviar('remover', {slot = it[1], tipo = t[1]})
    end
  end
  for _, tipo in ipairs(it[6]) do
    local c = catalogo[tipo]
    if c then
      local w = g_ui.createWidget('ImbueLinha', janela.opcoes)
      w.nome:setText(c.nome)
      for n = 1, 3 do
        local b = w['n' .. n]
        local niv = nivel(tipo, n)
        b:setColor(niv.ok and '#ffffff' or '#888888')
        b.onClick = function()
          escolha = {tipo = tipo, nivel = n}
          mostrarDetalhe(nivel(tipo, n))
        end
      end
    end
  end
end

local function desenhar()
  if not janela or not dados then return end
  janela.itens:destroyChildren()
  local primeiro = nil
  for _, it in ipairs(dados.itens or {}) do
    local b = g_ui.createWidget('ImbueItemBotao', janela.itens)
    b.item:setItemId(it[3])
    b.slot:setText(it[2])
    b:setTooltip(it[4])
    b.onClick = function()
      slotSel = it[1]
      desenharItem()
    end
    primeiro = primeiro or it[1]
  end
  if not itemSel() then
    slotSel = primeiro
  end
  desenharItem()
end

function imbuir()
  local it = itemSel()
  if it and escolha then
    enviar('imbuir', {slot = it[1], tipo = escolha.tipo, nivel = escolha.nivel})
  end
end

local function onOpcode(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' then return end
  local d = p.data or {}
  if p.action == 'catalogo' then
    catalogo = {}
    maxPorItem = d.max or 2
    for _, t in ipairs(d.tipos or {}) do
      catalogo[t[1]] = {nome = t[2], niveis = t[3]}
    end
    return
  end
  if p.action == 'abrir' then
    if not janela then
      janela = g_ui.displayUI('ottibia_imbuement')
    end
    janela:show()
    janela:raise()
    janela:focus()
    janela.status:setText('')
    dados = d
    desenhar()
  elseif not janela then
    return
  elseif p.action == 'estado' then
    dados = d
    desenhar()
  elseif p.action == 'msg' then
    janela.status:setText(d.texto or '')
    janela.status:setColor(d.erro and '#ff7a6a' or '#7fd67f')
  end
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, onOpcode)
  connect(g_game, { onGameStart = avisar, onGameEnd = fechar })
  if g_game.isOnline() then
    avisar()
  end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  disconnect(g_game, { onGameStart = avisar, onGameEnd = fechar })
  fechar()
end
