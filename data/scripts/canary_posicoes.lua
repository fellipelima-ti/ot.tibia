-- Poe os action ids das acoes ligadas a uma posicao (Action:position do Canary, ver data/lib/canary/compat_canary.lua)
local inicio = GlobalEvent("CanaryAcoesPorPosicao")
function inicio.onStartup()
	local ok, sem, ocupado = 0, 0, 0
	for _, a in ipairs(ACOES_POR_POSICAO or {}) do
		local tile = Tile(a.pos)
		local item = tile and (a.item and tile:getItemById(a.item) or tile:getTopVisibleThing())
		if item and item.isItem and item:isItem() then
			local atual = item:getActionId()
			if atual == 0 or atual == a.aid then
				item:setActionId(a.aid)
				ok = ok + 1
			else
				ocupado = ocupado + 1
			end
		else
			sem = sem + 1
		end
	end
	print(string.format(">> Acoes por posicao (Canary): %d ligadas, %d posicoes sem o item, %d itens que ja tinham action id", ok, sem, ocupado))
	return true
end
inicio:register()
