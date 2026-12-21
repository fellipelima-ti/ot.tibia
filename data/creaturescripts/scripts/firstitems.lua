-- ids do Tibia atual (convertidos dos ids do 8.60)
local firstItems = {2920, 3270}

function onLogin(player)
	if player:getLastLoginSaved() == 0 then
		for i = 1, #firstItems do
			player:addItem(firstItems[i], 1)
		end
		player:addItem(player:getSex() == 0 and 3562 or 3561, 1)
		player:addItem(ITEM_BAG, 1):addItem(3585, 1)
	end
	return true
end
