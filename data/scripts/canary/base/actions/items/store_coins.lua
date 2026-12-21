local storeCoin = Action()

function storeCoin.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local count = item:getCount()
	player:addTransferableCoins(count)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Voce adicionou " .. count .. " FolgaCoins a sua conta. Saldo: " .. player:getTransferableCoins() .. " FOC.")
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	item:remove()

	logger.warn("[StoreCoinScript - ITEM_STORE_COIN] The player {} used the item to store Tibia Coins.", player:getName())
	return true
end

storeCoin:id(ITEM_STORE_COIN)
storeCoin:register()
