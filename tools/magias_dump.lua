--[[
	FolgaOt - usado por tools/gerar_magias.py (nao roda no servidor).
	Carrega os scripts de magia num ambiente falso (sem o servidor) e anota, de cada magia registrada,
	nome, palavras, level, mana, vocacoes... e o efeito/projetil/area do combate dela.
	Uso: lua5.1 tools/magias_dump.lua <constantes.lua> <arquivo de magia>...
	Saida: uma linha "chave=valor|chave=valor..." por magia (ou por arquivo, para os scripts do spells.xml).
]]

local constantes = arg[1]

local function novoProxy(nome)
	local p = {}
	setmetatable(p, {
		__index = function(_, k) return novoProxy(nome .. "." .. tostring(k)) end,
		__call = function() return novoProxy(nome .. "()") end,
		__concat = function(a, b) return tostring(a) .. tostring(b) end,
		__tostring = function() return nome end,
		__unm = function() return 0 end, __add = function() return 0 end, __sub = function() return 0 end,
		__mul = function() return 0 end, __div = function() return 0 end,
	})
	return p
end

local function ambiente()
	local env = {}
	local combates, magias = {}, {}

	local function novoCombat()
		local c = {}
		c.dados = {}
		function c:setParameter(k, v)
			if k == "EFEITO" then self.dados.efeito = v
			elseif k == "PROJETIL" then self.dados.projetil = v
			elseif k == "TIPO" then self.dados.dano = v
			end
		end
		function c:setArea(a) if type(a) == "table" and a.area then self.dados.area = a.area end end
		setmetatable(c, {__index = function() return function() end end})
		combates[#combates + 1] = c
		return c
	end

	local function novaMagia(tipo)
		local s = {dados = {tipo = tipo, vocacoes = {}}}
		local mt = {}
		local campos = {name = "nome", words = "palavras", level = "level", mana = "mana", magicLevel = "ml", soul = "alma",
			cooldown = "cooldown", group = "grupo", isPremium = "premium", needTarget = "alvo", isSelfTarget = "proprio",
			range = "alcance", needDirection = "direcao", runeId = "runa", runeLevel = "level", runeMagicLevel = "ml",
			charges = "cargas", needCasterTargetOrDirection = "alvoOuDirecao", id = "id"}
		mt.__index = function(t, k)
			if campos[k] then
				return function(self, v) self.dados[campos[k]] = v end
			elseif k == "vocation" then
				return function(self, ...)
					for _, v in ipairs({...}) do
						self.dados.vocacoes[#self.dados.vocacoes + 1] = (tostring(v):gsub(";.*", ""))
					end
				end
			elseif k == "register" then
				return function(self)
					-- o efeito e o do ultimo combate com efeito criado antes de registrar
					for i = #combates, 1, -1 do
						local d = combates[i].dados
						if d.efeito or d.projetil then
							for kk, vv in pairs(d) do
								if self.dados[kk] == nil then self.dados[kk] = vv end
							end
							break
						end
					end
					combates = {}
					magias[#magias + 1] = self.dados
				end
			end
			return function() end
		end
		return setmetatable(s, mt)
	end

	env.Combat = novoCombat
	env.Spell = function(t) return novaMagia(tostring(t):lower() == "rune" and "rune" or "instant") end
	env.createCombatArea = function(a) return {area = a} end
	env.SPELL_INSTANT, env.SPELL_RUNE = "INSTANT", "RUNE"
	env.COMBAT_PARAM_EFFECT, env.COMBAT_PARAM_DISTANCEEFFECT, env.COMBAT_PARAM_TYPE = "EFEITO", "PROJETIL", "TIPO"
	for _, n in ipairs({"ipairs", "pairs", "unpack", "table", "math", "string", "type", "tostring", "tonumber", "select", "next", "print", "setmetatable", "getmetatable", "rawget", "rawset", "pcall", "error", "assert"}) do
		env[n] = _G[n]
	end
	env._G = env
	setmetatable(env, {__index = function(_, k) return novoProxy(k) end})
	local f = assert(loadfile(constantes))
	setfenv(f, env)
	f()
	local lib = loadfile("data/spells/lib/spells.lua")
	if lib then
		setfenv(lib, env)
		pcall(lib)
	end
	return env, function() return magias, combates end
end

local function serializar(v)
	local mt = type(v) == "table" and getmetatable(v)
	if mt and mt.__tostring then
		return serializar(tostring(v))
	elseif type(v) == "table" then
		local partes = {}
		for i, x in ipairs(v) do partes[i] = serializar(x) end
		return "[" .. table.concat(partes, ",") .. "]"
	elseif type(v) == "string" then
		return string.format("%q", v)
	elseif type(v) == "boolean" or type(v) == "number" then
		return tostring(v)
	end
	return "null"
end

local function saida(arquivo, d)
	local partes = {'"arquivo":' .. serializar(arquivo)}
	for k, v in pairs(d) do
		partes[#partes + 1] = serializar(k) .. ":" .. serializar(v)
	end
	print("{" .. table.concat(partes, ",") .. "}")
end

for i = 2, #arg do
	local arquivo = arg[i]
	local env, resultado = ambiente()
	local f, err = loadfile(arquivo)
	if f then
		setfenv(f, env)
		local ok, e = pcall(f)
		if not ok then io.stderr:write(arquivo .. ": " .. tostring(e) .. "\n") end
		local magias, combates = resultado()
		if #magias > 0 then
			for _, m in ipairs(magias) do saida(arquivo, m) end
		else
			-- script do spells.xml: so o efeito do combate
			local d = {}
			for j = #combates, 1, -1 do
				local c = combates[j].dados
				if c.efeito or c.projetil then d = c break end
			end
			saida(arquivo, d)
		end
	else
		io.stderr:write(tostring(err) .. "\n")
	end
end
