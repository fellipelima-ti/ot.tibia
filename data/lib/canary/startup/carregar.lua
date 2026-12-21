-- Tabelas de startup do Canary (data-otservbr-global/startup): baus de quest, portas, alavancas, teleports,
-- placas e livros do mapa. O map_attributes_loader.lua aplica tudo no onStartup.
local arquivos = {"functions", "chest", "corpse", "create_item", "door_key", "door_level", "door_quest", "item",
	"item_daily_reward", "item_unmovable", "lever", "teleport", "teleport_item", "tile", "tile_pick", "writeable",
	"storage_keys_update"}
for _, nome in ipairs(arquivos) do
	local f, erro = loadfile("data/lib/canary/startup/" .. nome .. ".lua")
	if f then
		local ok, e = pcall(f)
		if not ok then erro = e end
	end
	if erro then
		print("[Canary startup] " .. nome .. ".lua: " .. tostring(erro))
	end
end
