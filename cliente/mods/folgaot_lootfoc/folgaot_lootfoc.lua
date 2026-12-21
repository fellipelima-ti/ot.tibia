--[[
	FolgaOt - LootFOC presa no personagem
	O servidor guarda a LootFOC num lugar proprio do inventario (slot 11, o "purse" do cliente; no servidor,
	CONST_SLOT_LOOTFOC). Ela nao sai do personagem: nao da para mover, trocar nem perder ao morrer.
	Este mod poe o icone dela no inventario, embaixo do botao de PvP, so para quem comprou. Clique para abrir.
]]

local SLOT_LOOTFOC = InventorySlotPurse or 11
local botao

local function itemLootFoc()
	local player = g_game.getLocalPlayer()
	return player and player:getInventoryItem(SLOT_LOOTFOC)
end

local function abrir()
	local item = itemLootFoc()
	if item then
		g_game.open(item)
	end
end

local function atualizar()
	if not botao then
		return
	end
	local item = g_game.isOnline() and itemLootFoc() or nil
	botao.item:setItem(item)
	botao:setVisible(item ~= nil)
end

local function criar()
	if botao then
		return true
	end
	local inv = modules.game_inventory
	local controle = (inv and inv.inventoryController) or rawget(_G, 'inventoryController')
	local ui = controle and controle.ui
	local painel = ui and ui.onPanel
	if not painel or not painel.pvp then
		return false
	end
	botao = g_ui.createWidget('UIButton', painel)
	botao:setId('lootfocButton')
	botao:setSize({width = 34, height = 34})
	botao:setImageSource('/images/ui/item')
	botao:addAnchor(AnchorTop, 'pvp', AnchorBottom)
	botao:addAnchor(AnchorHorizontalCenter, 'pvp', AnchorHorizontalCenter)
	botao:setMarginTop(5)
	botao:setTooltip('LootFOC: sua bolsa que nao pesa (fica presa no personagem).\nClique para abrir.')
	botao.onClick = abrir

	local item = g_ui.createWidget('UIItem', botao)
	item:setId('item')
	item:setSize({width = 32, height = 32})
	item:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
	item:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
	item:setVirtual(true)
	item:setPhantom(true)
	botao.item = item
	botao:hide()
	return true
end

local function aoMudarInventario(player, slot, item, oldItem)
	if slot == SLOT_LOOTFOC then
		atualizar()
	end
end

local function aoEntrar()
	if not criar() then
		scheduleEvent(function() criar() atualizar() end, 500)
	end
	atualizar()
end

function init()
	connect(LocalPlayer, {onInventoryChange = aoMudarInventario})
	connect(g_game, {onGameStart = aoEntrar, onGameEnd = atualizar})
	if g_game.isOnline() then
		aoEntrar()
	end
end

function terminate()
	disconnect(LocalPlayer, {onInventoryChange = aoMudarInventario})
	disconnect(g_game, {onGameStart = aoEntrar, onGameEnd = atualizar})
	if botao then
		botao:destroy()
		botao = nil
	end
end
