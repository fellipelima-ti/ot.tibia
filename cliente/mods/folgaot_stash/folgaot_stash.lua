--[[
	FolgaOt - ponte do Supply Stash
	A janela oficial do OTClient (modules/game_stash) usa mensagens do Tibia atual que o protocolo 8.60 nao tem.
	Aqui g_game.stashWithdraw e g_game.stashStowItem viram o opcode 219 (servidor: data/scripts/sistemas/supply_stash.lua)
	e a lista que o servidor manda volta pela mesma via do protocolo novo (g_game.onSupplyStashEnter).
	Clique direito num item empilhavel: "Guardar no Supply Stash" e "Guardar todos deste tipo". Botao Supply Stash no
	painel abre a janela (em zona de protecao).
]]

local OPCODE = 219
ativo = true

local originais = {}
local botao

local function enviar(acao, d)
  local protocolo = g_game.getProtocolGame()
  if protocolo then
    protocolo:sendExtendedOpcode(OPCODE, json.encode({action = acao, data = d or {}}))
  end
end

local function aoReceber(protocol, opcode, buffer)
  local ok, p = pcall(function() return type(buffer) == 'table' and buffer or json.decode(buffer) end)
  if not ok or type(p) ~= 'table' or p.action ~= 'lista' then return end
  local itens = {}
  for _, e in pairs((p.data or {}).itens or {}) do
    local id, qtd = tonumber(e[1] or e['1']), tonumber(e[2] or e['2'])
    if id and qtd then itens[#itens + 1] = {id, qtd} end
  end
  table.sort(itens, function(a, b) return a[1] < b[1] end)
  signalcall(g_game.onSupplyStashEnter, itens)
end

local function posicao(item)
  local p = item:getPosition()
  return {x = p.x, y = p.y, z = p.z}
end

local function podeGuardar(menuPosition, lookThing, useThing, creatureThing)
  local item = useThing or lookThing
  return item and item.isItem and item:isItem() and item:isStackable() and item:isPickupable()
end

function abrir()
  enviar('abrir')
end

local function ligar()
  if originais.stashWithdraw ~= nil then return end
  originais.stashWithdraw = g_game.stashWithdraw or false
  originais.stashStowItem = g_game.stashStowItem or false
  g_game.stashWithdraw = function(itemId, qtd, ...)
    if g_game.getClientVersion() >= 1180 and originais.stashWithdraw then
      return originais.stashWithdraw(itemId, qtd, ...)
    end
    enviar('retirar', {id = itemId, qtd = qtd})
  end
  g_game.stashStowItem = function(pos, itemId, qtd, stack, tipo)
    if g_game.getClientVersion() >= 1180 and originais.stashStowItem then
      return originais.stashStowItem(pos, itemId, qtd, stack, tipo)
    end
    enviar('guardar', {pos = {x = pos.x, y = pos.y, z = pos.z}, id = itemId, qtd = qtd, stack = stack, tipo = tipo or 0})
  end
  local gi = modules.game_interface
  if gi and gi.addMenuHook then
    gi.addMenuHook('folgaot_stash', tr('Guardar no Supply Stash'), function(menuPosition, lookThing, useThing)
      local item = useThing or lookThing
      if gi.stashItem then gi.stashItem(item) else
        g_game.stashStowItem(item:getPosition(), item:getId(), item:getCount(), item:getStackPos(), 0)
      end
    end, podeGuardar)
    gi.addMenuHook('folgaot_stash', tr('Guardar todos deste tipo no Supply Stash'), function(menuPosition, lookThing, useThing)
      local item = useThing or lookThing
      g_game.stashStowItem(item:getPosition(), item:getId(), 0, item:getStackPos(), 2)
    end, podeGuardar)
  end
end

local function desligar()
  if originais.stashWithdraw ~= nil then g_game.stashWithdraw = originais.stashWithdraw or nil end
  if originais.stashStowItem ~= nil then g_game.stashStowItem = originais.stashStowItem or nil end
  originais = {}
  local gi = modules.game_interface
  if gi and gi.removeMenuHook then gi.removeMenuHook('folgaot_stash') end
end

function init()
  ProtocolGame.registerExtendedJSONOpcode(OPCODE, aoReceber)
  ligar()
  if modules.game_mainpanel and modules.game_mainpanel.addToggleButton then
    botao = modules.game_mainpanel.addToggleButton('folgaotStashButton', tr('Supply Stash'), '/images/options/button_empty', abrir, false, 99990)
  end
end

function terminate()
  ProtocolGame.unregisterExtendedJSONOpcode(OPCODE)
  desligar()
  if botao then botao:destroy() botao = nil end
end
