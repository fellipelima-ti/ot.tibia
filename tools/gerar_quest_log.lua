--[[
	Gera data/XML/quests.xml (quest log do TFS 1.5) a partir do catalogo de quests do Canary.

	Uso (na pasta do servidor, com Lua 5.1):
	  lua5.1 tools/gerar_quest_log.lua <canary/data-otservbr-global/lib/core/quests/catalog>

	Os storages (Storage.Quest....) vem de data/lib/canary/storages.lua, os mesmos que os scripts das quests usam.
]]

local pasta = arg[1]
if not pasta then
	print("uso: lua5.1 tools/gerar_quest_log.lua <pasta catalog do Canary>")
	os.exit(1)
end

-- o storages.lua do Canary usa algumas funcoes/tabelas globais do servidor: o minimo para ele carregar fora do jogo
configManager = {getBoolean = function() return false end, getNumber = function() return 0 end, getString = function() return "" end}
configKeys = setmetatable({}, {__index = function(_, k) return k end})
setmetatable(_G, {__index = function(_, k) return nil end})

-- carrega um arquivo do Canary tirando o "\z" (Lua 5.2) que o Lua 5.1 nao entende
local function carregar(caminho)
	local f = io.open(caminho)
	local t = f:read("*a")
	f:close()
	t = t:gsub("\\z%s*", "")
	local chunk, erro = loadstring(t, "@" .. caminho)
	if not chunk then error(erro) end
	return chunk()
end
dofile("data/lib/canary/storages.lua")

local function esc(s)
	s = tostring(s or "")
	s = s:gsub("\\z%s*", ""):gsub("%s+", " ")
	return (s:gsub("&", "&amp;"):gsub('"', "&quot;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local arquivos = {}
local p = io.popen('ls "' .. pasta .. '"')
for f in p:lines() do
	if f:match("%.lua$") and f ~= "init.lua" then
		arquivos[#arquivos + 1] = f
	end
end
p:close()
table.sort(arquivos)

local linhas = {'<?xml version="1.0" encoding="UTF-8"?>',
	'<!-- Gerado por tools/gerar_quest_log.lua a partir do catalogo de quests do Canary -->', "<quests>"}
local n, pulou = 0, 0
for _, f in ipairs(arquivos) do
	local ok, q = pcall(carregar, pasta .. "/" .. f)
	if ok and type(q) == "table" and type(q.startStorageId) == "number" then
		linhas[#linhas + 1] = string.format('\t<quest name="%s" startstorageid="%d" startstoragevalue="%d">', esc(q.name), q.startStorageId, q.startStorageValue or 1)
		local ids = {}
		for i in pairs(q.missions or {}) do ids[#ids + 1] = i end
		table.sort(ids)
		for _, i in ipairs(ids) do
			local m = q.missions[i]
			if type(m.storageId) == "number" and type(m.startValue or 0) == "number" and type(m.endValue or 1) == "number" then
				linhas[#linhas + 1] = string.format('\t\t<mission name="%s" storageid="%d" startvalue="%d" endvalue="%d"%s>', esc(m.name), m.storageId,
					m.startValue or 0, m.endValue or 1, m.ignoreEndValue and ' ignoreendvalue="true"' or "")
				if type(m.states) == "table" then
					local es = {}
					for k in pairs(m.states) do es[#es + 1] = k end
					table.sort(es)
					for _, k in ipairs(es) do
						linhas[#linhas + 1] = string.format('\t\t\t<missionstate id="%d" description="%s" />', k, esc(m.states[k]))
					end
				elseif m.description then
					linhas[#linhas + 1] = string.format('\t\t\t<missionstate id="%d" description="%s" />', m.startValue or 0, esc(type(m.description) == "string" and m.description or ""))
				end
				linhas[#linhas + 1] = "\t\t</mission>"
			end
		end
		linhas[#linhas + 1] = "\t</quest>"
		n = n + 1
	else
		pulou = pulou + 1
		io.stderr:write("pulou " .. f .. ": " .. tostring(q) .. "\n")
	end
end
linhas[#linhas + 1] = "</quests>"
local s = io.open("data/XML/quests.xml", "w")
s:write(table.concat(linhas, "\n") .. "\n")
s:close()
print(n .. " quests gravadas em data/XML/quests.xml (" .. pulou .. " puladas)")
