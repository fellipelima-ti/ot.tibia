--[[
	KV do Canary (chave -> valor) em Lua, guardado no banco (tabela kv_ot).

	Os scripts novos do Canary guardam o progresso assim, no lugar das storages:
	  player:kv():scoped("soul-war"):set("taints", 3)
	  player:kv():get("alguma-coisa")
	  kv.scoped("evento"):get("ultimo")       (global)
	Valores aceitos: numero, texto, verdadeiro/falso e tabelas com esses valores.
	Cada valor fica numa linha do banco (chave completa, ex.: "player:12:soul-war.taints") e tambem num cache em memoria.
]]

if KV_OT then
	return
end
KV_OT = {cache = {}}

local function serializar(v)
	local t = type(v)
	if t == "number" or t == "boolean" then
		return tostring(v)
	elseif t == "string" then
		return string.format("%q", v)
	elseif t == "table" then
		local partes = {}
		for k, x in pairs(v) do
			partes[#partes + 1] = "[" .. serializar(k) .. "]=" .. serializar(x)
		end
		return "{" .. table.concat(partes, ",") .. "}"
	end
	return "nil"
end

local function desserializar(s)
	if not s or s == "" then
		return nil
	end
	local f = loadstring("return " .. s)
	if not f then
		return nil
	end
	setfenv(f, {})
	local ok, v = pcall(f)
	return ok and v or nil
end

local tabelaOk = false
local function tabela()
	if not tabelaOk and db then
		db.query("CREATE TABLE IF NOT EXISTS `kv_ot` (`chave` varchar(255) NOT NULL, `valor` text NOT NULL, PRIMARY KEY (`chave`)) ENGINE=InnoDB DEFAULT CHARSET=utf8")
		tabelaOk = true
	end
end

local function ler(chave)
	local c = KV_OT.cache[chave]
	if c ~= nil then
		return c ~= false and c.v or nil
	end
	tabela()
	local v = nil
	local r = db and db.storeQuery("SELECT `valor` FROM `kv_ot` WHERE `chave` = " .. db.escapeString(chave))
	if r then
		v = desserializar(result.getString(r, "valor"))
		result.free(r)
	end
	KV_OT.cache[chave] = v == nil and false or {v = v}
	return v
end

local function gravar(chave, v)
	tabela()
	if v == nil then
		KV_OT.cache[chave] = false
		if db then db.query("DELETE FROM `kv_ot` WHERE `chave` = " .. db.escapeString(chave)) end
		return true
	end
	KV_OT.cache[chave] = {v = v}
	if db then
		db.query("REPLACE INTO `kv_ot` (`chave`, `valor`) VALUES (" .. db.escapeString(chave) .. ", " .. db.escapeString(serializar(v)) .. ")")
	end
	return true
end

local Escopo = {}
Escopo.__index = Escopo

local function novo(prefixo)
	return setmetatable({prefixo = prefixo}, Escopo)
end

function Escopo:scoped(nome)
	if type(self) ~= "table" then -- chamado com ponto: kv.scoped("x")
		nome, self = self, kv
	end
	return novo(self.prefixo .. "." .. tostring(nome))
end

function Escopo:get(chave)
	return ler(self.prefixo .. "." .. tostring(chave))
end

function Escopo:set(chave, valor)
	return gravar(self.prefixo .. "." .. tostring(chave), valor)
end

function Escopo:remove(chave)
	return gravar(self.prefixo .. "." .. tostring(chave), nil)
end

function Escopo:keys()
	tabela()
	local lista = {}
	local base = self.prefixo .. "."
	local r = db and db.storeQuery("SELECT `chave` FROM `kv_ot` WHERE `chave` LIKE " .. db.escapeString(base .. "%"))
	if r then
		repeat
			lista[#lista + 1] = result.getString(r, "chave"):sub(#base + 1)
		until not result.next(r)
		result.free(r)
	end
	return lista
end

-- todos os valores do escopo de uma vez (uma consulta so; as janelas do cliente leem centenas de chaves)
function Escopo:tudo()
	tabela()
	local lista = {}
	local base = self.prefixo .. "."
	local r = db and db.storeQuery("SELECT `chave`, `valor` FROM `kv_ot` WHERE `chave` LIKE " .. db.escapeString(base:gsub("[%%_]", "\\%0") .. "%"))
	if r then
		repeat
			local chave = result.getString(r, "chave")
			local c = KV_OT.cache[chave]
			local v
			if c ~= nil then
				v = c ~= false and c.v or nil
			else
				v = desserializar(result.getString(r, "valor"))
				KV_OT.cache[chave] = v == nil and false or {v = v}
			end
			if v ~= nil then
				local resto = chave:sub(#base + 1)
				if not resto:find(".", 1, true) then
					lista[resto] = v
				end
			end
		until not result.next(r)
		result.free(r)
	end
	return lista
end

-- global: kv.scoped("x"), kv:get(...), KV.scoped(...)
kv = novo("global")
KV = KV or kv

-- por jogador
if Player then
	function Player.kv(self)
		return novo("player:" .. self:getGuid())
	end
end
