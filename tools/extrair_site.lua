--[[
	FolgaOt - extrai os monstros e as magias dos scripts do Canary para o site (paginas Monstros e Magias).
	Roda os arquivos num ambiente falso: tudo que o script pede e "aceito", e o que interessa e guardado quando o
	script chama mType:register(monster) ou spell:register().

	Uso (na pasta do servidor):  lua5.1 tools/extrair_site.lua <saida.json>
	(lista os arquivos com find: data/scripts/monsters e data/scripts/spells/jogador)
]]

local saida = arg[1] or "site_dados.json"

-- ------------------------------------------------------------------ JSON
local function escapar(s)
	return '"' .. tostring(s):gsub('[%c"\\]', function(c)
		local t = {['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '', ['\t'] = ' '}
		return t[c] or string.format('\\u%04x', c:byte())
	end) .. '"'
end
local function json(v)
	local t = type(v)
	if t == "table" then
		if #v > 0 or next(v) == nil then
			local p = {}
			for _, x in ipairs(v) do p[#p + 1] = json(x) end
			return "[" .. table.concat(p, ",") .. "]"
		end
		local p, chaves = {}, {}
		for k in pairs(v) do chaves[#chaves + 1] = tostring(k) end
		table.sort(chaves)
		for _, k in ipairs(chaves) do
			local x = v[k]
			if x == nil then x = v[tonumber(k)] end
			p[#p + 1] = escapar(k) .. ":" .. json(x)
		end
		return "{" .. table.concat(p, ",") .. "}"
	elseif t == "string" then
		return escapar(v)
	elseif t == "number" then
		return (v == math.floor(v)) and string.format("%d", v) or string.format("%.4f", v)
	elseif t == "boolean" then
		return tostring(v)
	end
	return "null"
end

-- ------------------------------------------------------------------ ambiente falso
-- objeto que aceita qualquer coisa: chamar, indexar, comparar, concatenar
local Qualquer
Qualquer = setmetatable({}, {
	__index = function() return Qualquer end,
	__call = function() return Qualquer end,
	__newindex = function() end,
	__concat = function() return "" end,
	__unm = function() return 0 end, __add = function() return 0 end, __sub = function() return 0 end,
	__mul = function() return 0 end, __div = function() return 0 end, __lt = function() return false end,
	__le = function() return false end, __len = function() return 0 end,
})

local COMBATE = {
	COMBAT_PHYSICALDAMAGE = "fisico", COMBAT_ENERGYDAMAGE = "energia", COMBAT_EARTHDAMAGE = "terra",
	COMBAT_FIREDAMAGE = "fogo", COMBAT_LIFEDRAIN = "roubo de vida", COMBAT_MANADRAIN = "roubo de mana",
	COMBAT_DROWNDAMAGE = "afogamento", COMBAT_ICEDAMAGE = "gelo", COMBAT_HOLYDAMAGE = "sagrado",
	COMBAT_DEATHDAMAGE = "morte", COMBAT_HEALING = "cura", COMBAT_UNDEFINEDDAMAGE = "outro",
	COMBAT_AGONYDAMAGE = "agonia", COMBAT_NEUTRALDAMAGE = "neutro",
}

local monstros, magias = {}, {}
local atual = nil

local function novoAmbiente()
	local env = {}
	for k, v in pairs(_G) do env[k] = v end
	for k, v in pairs(COMBATE) do env[k] = v end
	env.Game = setmetatable({
		createMonsterType = function(nome)
			local mt = {}
			function mt:register(m)
				if type(m) == "table" then
					m.__nome = nome
					m.__arquivo = atual
					monstros[#monstros + 1] = m
				end
				return true
			end
			return setmetatable(mt, {__index = function() return Qualquer end})
		end,
	}, {__index = function() return Qualquer end})
	env.Spell = function(tipo)
		local s = {__tipo = tipo, __arquivo = atual}
		local obj = {}
		local CAMPOS = {name = true, words = true, level = true, magicLevel = true, mana = true, manaPercent = true,
			soul = true, isPremium = true, cooldown = true, groupCooldown = true, group = true, vocation = true,
			runeId = true, charges = true, needTarget = true, isAggressive = true, range = true, id = true,
			runeLevel = true, runeMagicLevel = true, isSelfTarget = true}
		setmetatable(obj, {__index = function(_, k)
			if k == "register" then
				return function()
					magias[#magias + 1] = s
					return true
				end
			end
			return function(_, ...)
				if CAMPOS[k] then
					local args = {...}
					if k == "vocation" then
						s.vocation = s.vocation or {}
						for _, v in ipairs(args) do table.insert(s.vocation, v) end
					elseif k == "group" then
						s.group = args[1]
					else
						s[k] = args[1]
					end
				end
				return true
			end
		end, __newindex = function() end})
		return obj
	end
	env.Combat = function() return Qualquer end
	env.Condition = function() return Qualquer end
	env.MonsterSpell = function() return Qualquer end
	env.CreatureEvent = function() return Qualquer end
	env.Action = function() return Qualquer end
	env.MoveEvent = function() return Qualquer end
	env.GlobalEvent = function() return Qualquer end
	env.TalkAction = function() return Qualquer end
	env.Position = function() return Qualquer end
	env.addEvent = function() return 0 end
	env.dofile = function() end
	env.require = function() return Qualquer end
	env.print = function() end
	return setmetatable(env, {__index = function() return Qualquer end})
end

local function rodar(arquivo)
	local h = io.open(arquivo, "rb")
	if not h then return end
	local texto = h:read("*a")
	h:close()
	-- "\z" (pula a quebra de linha numa string) e do Lua 5.2/LuaJIT; o lua5.1 nao entende
	texto = texto:gsub("\\z%s*", "")
	local f = loadstring(texto, "@" .. arquivo)
	if not f then return end
	atual = arquivo
	setfenv(f, novoAmbiente())
	pcall(f)
end

local function listar(pasta)
	local p = io.popen('find "' .. pasta .. '" -name "*.lua" | sort')
	local l = {}
	for linha in p:lines() do l[#l + 1] = linha end
	p:close()
	return l
end

for _, a in ipairs(listar("data/scripts/monsters")) do rodar(a) end
for _, a in ipairs(listar("data/scripts/spells/jogador")) do rodar(a) end

-- ------------------------------------------------------------------ resumo para o site
local function n(v) return type(v) == "number" and v or nil end

local listaMonstros = {}
for _, m in ipairs(monstros) do
	local o = type(m.outfit) == "table" and m.outfit or {}
	local b = type(m.Bestiary) == "table" and m.Bestiary or {}
	local elementos = {}
	for _, e in ipairs(type(m.elements) == "table" and m.elements or {}) do
		if type(e) == "table" and type(e.type) == "string" and n(e.percent) and e.percent ~= 0 then
			elementos[#elementos + 1] = {e.type, e.percent}
		end
	end
	local loot = {}
	for _, l in ipairs(type(m.loot) == "table" and m.loot or {}) do
		if type(l) == "table" and (l.name or l.id) and n(l.chance) then
			loot[#loot + 1] = {l.name or "", n(l.id) or 0, l.chance, n(l.maxCount) or 1}
		end
	end
	local boss = (type(m.bosstiary) == "table") or (type(m.flags) == "table" and m.flags.rewardBoss == true)
	local caminho = tostring(m.__arquivo or "")
	local pasta = caminho:match("data/scripts/monsters/([^/]+)/") or ""
	listaMonstros[#listaMonstros + 1] = {
		nome = m.__nome, exp = n(m.experience) or 0, vida = n(m.maxHealth) or n(m.health) or 0, vel = n(m.speed) or 0,
		look = {n(o.lookType) or 0, n(o.lookHead) or 0, n(o.lookBody) or 0, n(o.lookLegs) or 0, n(o.lookFeet) or 0,
			n(o.lookAddons) or 0, n(o.lookTypeEx) or 0},
		classe = type(b.class) == "string" and b.class or "", estrelas = n(b.Stars) or 0, locais = type(b.Locations) == "string" and b.Locations or "",
		mortes = n(b.toKill) or 0, boss = boss, pasta = pasta, elementos = elementos, loot = loot,
		armadura = type(m.defenses) == "table" and n(m.defenses.armor) or 0,
	}
end

local listaMagias = {}
for _, s in ipairs(magias) do
	if s.name and (s.words or n(s.runeId)) then
		listaMagias[#listaMagias + 1] = {
			nome = s.name, palavras = s.words or "", tipo = s.__tipo, level = n(s.level) or n(s.runeLevel) or 0,
			ml = n(s.magicLevel) or n(s.runeMagicLevel) or 0, mana = n(s.mana) or 0, alma = n(s.soul) or 0,
			premium = s.isPremium == true, recarga = n(s.cooldown) or 0, grupo = type(s.group) == "string" and s.group or "",
			vocacoes = s.vocation or {}, runa = n(s.runeId) or 0,
		}
	end
end

local f = io.open(saida, "w")
f:write(json({monstros = listaMonstros, magias = listaMagias}))
f:close()
print(string.format("%d monstros e %d magias em %s", #listaMonstros, #listaMagias, saida))
