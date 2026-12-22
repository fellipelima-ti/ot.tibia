--[[
	FolgaOt - gemas da Roda do Destino (Gem Atelier e Fragment Workshop da janela oficial do cliente)
	Gemas (itens): lesser/normal/greater de cada vocacao (guardian = knight, marksman = paladin, sage = sorcerer,
	mystic = druid, spiritualist = monk). Caem dos monstros (lesser de monstros com 1.000+ de experiencia, a normal de
	6.000+) e dos bosses com recompensa (na mochila da recompensa).
	Atelier (como no Canary): revelar (a gema + 125 mil / 1 kk / 6 kk de gold) sorteia o dominio e os modificadores
	(1 basico na lesser, 2 na normal, 2 + 1 supremo na greater); trocar de dominio (125/250/500 mil); travar;
	destruir (da fragmentos: lesser 1-5, normal 2-10 menores; greater 1-5 maiores). Uma gema por dominio fica equipada
	(botao Apply da roda). Os modificadores so valem com os vessels do dominio cheios: 1 vessel = 1o basico,
	2 = 2o basico, 3 = supremo.
	Workshop: cada modificador sobe ate o grau 3 com fragmentos e gold (menores: 5/15/30 + 2/5/30 kk; maiores: 5/15/30
	+ 5/12/75 kk); grau 1/2/3 = efeito x1,1 / x1,2 / x1,5.
	Efeitos (tabela gerada do Canary: data/lib/folgaot/roda_gemas.lua, tools/gerar_gemas_roda.py): resistencias,
	vida, mana, capacidade, multiplicador de mitigacao, esquiva, roubo de vida e mana, dano critico, pontos de revelacao
	(Revelation Mastery) e bonus de magias (dano e critico; recarga e cura ainda nao).
	Dados no KV do personagem (scoped "roda"): "gemas", "ativas", "graus", "fragmentos".
]]

dofile("data/lib/folgaot/roda_gemas.lua")

local GEMAS_ITEM = { -- [vocacao da roda] = {lesser, normal, greater}
	{44602, 44603, 44604}, {44605, 44606, 44607}, {44608, 44609, 44610}, {44611, 44612, 44613}, {49371, 49372, 49373},
}
local NOME_VOC = {"knight", "paladin", "sorcerer", "druid", "monk"}
local PRECO_REVELAR = {125000, 1000000, 6000000}
local PRECO_TROCAR = {125000, 250000, 500000}
local CUSTO_GRAU = {
	[0] = {{2000000, 5}, {5000000, 15}, {30000000, 30}},   -- fragmentos menores (modificadores basicos)
	[1] = {{5000000, 5}, {12000000, 15}, {75000000, 30}},  -- fragmentos maiores (supremos)
}
local MULT_GRAU = {[0] = 1, 1.1, 1.2, 1.5}
local MAX_GEMAS = 225

local function kv(player)
	return player:kv():scoped("roda")
end

local function lerJson(player, chave, padrao)
	local t = kv(player):get(chave)
	if type(t) ~= "string" or t == "" then
		return padrao
	end
	local ok, v = pcall(json.decode, t)
	return (ok and type(v) == "table") and v or padrao
end

local function gravarJson(player, chave, v)
	kv(player):set(chave, json.encode(v))
end

local function gemas(player) return lerJson(player, "gemas", {}) end
local function ativas(player) return lerJson(player, "ativas", {}) end          -- ["1".."4"] = numero da gema
local function graus(player) return lerJson(player, "graus", {b = {}, s = {}}) end
local function fragmentos(player) return lerJson(player, "fragmentos", {l = 0, g = 0}) end

local function dinheiro(player)
	return player:getMoney() + player:getBankBalance()
end

local function cobrar(player, valor)
	if dinheiro(player) < valor then
		return false
	end
	local mao = math.min(player:getMoney(), valor)
	if mao > 0 and not player:removeMoney(mao) then
		return false
	end
	if valor - mao > 0 then
		player:setBankBalance(player:getBankBalance() - (valor - mao))
	end
	return true
end

local function vocacaoRoda(player)
	local voc = player:getVocation()
	local base = voc:getDemotion() and voc:getDemotion():getId() or voc:getId()
	return ({[4] = 1, [3] = 2, [1] = 3, [2] = 4, [9] = 5})[base] or 0
end

-- vessels cheios de cada dominio (pontos da roda)
local function vesselsCheios(pts, fatias)
	local n = {0, 0, 0, 0}
	for i, f in ipairs(fatias) do
		if f[3] == "vessel" and (pts[i] or 0) >= f[1] then
			n[f[4]] = n[f[4]] + 1
		end
	end
	return n
end

-- soma os efeitos das gemas equipadas; usado por RODA_OT.aplicar (sistemas/roda_destino.lua)
function RODA_OT.efeitosGemas(player, voc, pts, fatias)
	local e = {vida = 0, mana = 0, cap = 0, mitigMult = 0, res = {}, esquiva = 0, rv = 0, rm = 0, critico = 0,
		revelacao = {0, 0, 0, 0}, magias = {}}
	if voc == 0 then
		return e
	end
	local lista, eq, gr = gemas(player), ativas(player), graus(player)
	local porNumero = {}
	for _, g in ipairs(lista) do porNumero[g.n] = g end
	local vessels = vesselsCheios(pts, fatias)

	local function somar(efeitos, grau)
		local mult = MULT_GRAU[grau or 0] or 1
		for _, ef in ipairs(efeitos) do
			local tipo, a, b, escala = ef[1], ef[2], ef[3], ef[4]
			local m = escala and mult or 1
			if tipo == "res" then
				e.res[a] = (e.res[a] or 0) + b * m / 100
			elseif tipo == "stat" then
				local v = b
				if type(b) == "string" then
					local tab = ({health = RODA_GEMAS.vida, mana = RODA_GEMAS.mana, capacity = RODA_GEMAS.capacidade})[b]
					v = 0
					for mod, valores in pairs(tab or {}) do
						if ef.mod == mod then v = valores[voc] or 0 end
					end
				end
				v = v * m
				if a == "HEALTH" then e.vida = e.vida + v
				elseif a == "MANA" then e.mana = e.mana + v
				elseif a == "CAPACITY" then e.cap = e.cap + v
				elseif a == "MITIGATION" then e.mitigMult = e.mitigMult + v / 100
				elseif a == "DODGE" then e.esquiva = e.esquiva + v / 100
				elseif a == "LIFE_LEECH" then e.rv = e.rv + v / 100
				elseif a == "MANA_LEECH" then e.rm = e.rm + v / 100
				elseif a == "CRITICAL_DAMAGE" then e.critico = e.critico + v / 100
				end
			elseif tipo == "revelacao" then
				e.revelacao[a] = e.revelacao[a] + b * m
			elseif tipo == "magia" then
				local t = e.magias[a] or {dano = 0, critico = 0}
				t.dano = t.dano + (b["increase.damage"] or 0) * m
				t.critico = t.critico + (b["increase.criticalDamage"] or 0) * m
				e.magias[a] = t
			end
		end
	end

	for d = 1, 4 do
		local g = porNumero[tonumber(eq[tostring(d)]) or -1]
		if g and g.d + 1 == d then
			local mods = {}
			if vessels[d] >= 1 then mods[#mods + 1] = {"b", g.b1} end
			if vessels[d] >= 2 and g.q >= 1 and g.b2 then mods[#mods + 1] = {"b", g.b2} end
			if vessels[d] >= 3 and g.q >= 2 and g.s then mods[#mods + 1] = {"s", g.s} end
			for _, m in ipairs(mods) do
				local dados = m[1] == "b" and RODA_GEMAS.basico[m[2]] or RODA_GEMAS.supremo[m[2]]
				if dados then
					-- os valores de vida/mana/capacidade por vocacao dependem do modificador
					local efs = {}
					for _, ef in ipairs(dados.efeitos) do
						local c = {ef[1], ef[2], ef[3], ef[4], mod = m[2]}
						efs[#efs + 1] = c
					end
					somar(efs, (m[1] == "b" and gr.b or gr.s)[tostring(m[2])])
				end
			end
		end
	end
	return e
end

-- dados para a janela (onDestinyWheel): gemas reveladas, equipadas e graus
function RODA_OT.estadoGemas(player)
	local lista, eq, gr = gemas(player), ativas(player), graus(player)
	local atelier, posDe = {}, {}
	for i, g in ipairs(lista) do
		posDe[g.n] = i
		atelier[#atelier + 1] = {gemID = i, locked = g.l and 1 or 0, gemDomain = g.d, gemType = g.q,
			lesserBonus = g.b1, regularBonus = g.b2 or 0, supremeBonus = g.s or 0}
	end
	local equipadas = {}
	for d = 1, 4 do
		equipadas[d] = posDe[tonumber(eq[tostring(d)]) or -1] or -1
	end
	local voc = vocacaoRoda(player)
	local itens = GEMAS_ITEM[voc] or {0, 0, 0}
	local f = fragmentos(player)
	return {atelier = atelier, equipadas = equipadas, basicos = gr.b, supremos = gr.s,
		recursos = {gemas = {player:getItemCount(itens[1]), player:getItemCount(itens[2]), player:getItemCount(itens[3])},
			fragmentos = {f.l or 0, f.g or 0}, banco = player:getBankBalance(), mao = player:getMoney()}}
end

-- equipa as gemas escolhidas na janela (posicoes 1..N na lista; 0 = nenhuma)
function RODA_OT.equiparGemas(player, escolha)
	local lista = gemas(player)
	local eq = {}
	for d = 1, 4 do
		local pos = tonumber(escolha and escolha[d]) or 0
		local g = lista[pos]
		if g and g.d + 1 == d then
			eq[tostring(d)] = g.n
		end
	end
	gravarJson(player, "ativas", eq)
end

local function sortear(lista)
	return lista[math.random(#lista)]
end

local acoes = {}

-- revelar: param = qualidade (0 lesser, 1 normal, 2 greater)
acoes[1] = function(player, q)
	q = math.floor(tonumber(q) or -1)
	local voc = vocacaoRoda(player)
	local itemId = GEMAS_ITEM[voc] and GEMAS_ITEM[voc][q + 1]
	if not itemId then
		return "Gema invalida."
	end
	local lista = gemas(player)
	if #lista >= MAX_GEMAS then
		return "Voce ja tem o maximo de gemas reveladas (" .. MAX_GEMAS .. ")."
	end
	if player:getItemCount(itemId) < 1 then
		return "Voce nao tem essa gema (" .. ItemType(itemId):getName() .. ")."
	end
	if dinheiro(player) < PRECO_REVELAR[q + 1] then
		return string.format("Revelar custa %d gold (mao + banco).", PRECO_REVELAR[q + 1])
	end
	if not player:removeItem(itemId, 1) or not cobrar(player, PRECO_REVELAR[q + 1]) then
		return "Nao foi possivel revelar agora."
	end
	local nova = {n = (tonumber(kv(player):get("gemaSeq")) or 0) + 1, l = false, d = math.random(0, 3), q = q}
	kv(player):set("gemaSeq", nova.n)
	nova.b1 = sortear(RODA_GEMAS.espaco1)
	if q >= 1 then
		repeat nova.b2 = sortear(RODA_GEMAS.espaco2) until nova.b2 ~= nova.b1
	end
	if q >= 2 then
		local supremos = {}
		for id, s in pairs(RODA_GEMAS.supremo) do
			if s.vocacao == "general" or s.vocacao:find(NOME_VOC[voc]) then supremos[#supremos + 1] = id end
		end
		if #supremos > 0 then nova.s = sortear(supremos) end
	end
	lista[#lista + 1] = nova
	gravarJson(player, "gemas", lista)
	local dados = RODA_GEMAS.basico[nova.b1]
	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Roda do Destino] Gema revelada: %s, dominio %s, %s%s%s.",
		ItemType(itemId):getName(), ({"verde", "vermelho", "azul", "roxo"})[nova.d + 1], dados and dados.nome or "?",
		nova.b2 and (", " .. RODA_GEMAS.basico[nova.b2].nome) or "", nova.s and (", " .. RODA_GEMAS.supremo[nova.s].nome) or ""))
end

-- destruir: param = posicao da gema
acoes[0] = function(player, pos)
	local lista = gemas(player)
	local g = lista[tonumber(pos) or 0]
	if not g then return "Gema invalida." end
	if g.l then return "Essa gema esta travada." end
	local f = fragmentos(player)
	local ganho
	if g.q == 0 then ganho = math.random(1, 5); f.l = (f.l or 0) + ganho
	elseif g.q == 1 then ganho = math.random(2, 10); f.l = (f.l or 0) + ganho
	else ganho = math.random(1, 5); f.g = (f.g or 0) + ganho end
	gravarJson(player, "fragmentos", f)
	table.remove(lista, tonumber(pos))
	gravarJson(player, "gemas", lista)
	local eq = ativas(player)
	for d, n in pairs(eq) do
		if n == g.n then eq[d] = nil end
	end
	gravarJson(player, "ativas", eq)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Roda do Destino] Gema destruida: +%d fragmento(s) %s.", ganho, g.q == 2 and "maiores" or "menores"))
end

-- trocar de dominio: param = posicao
acoes[2] = function(player, pos)
	local lista = gemas(player)
	local g = lista[tonumber(pos) or 0]
	if not g then return "Gema invalida." end
	if g.l then return "Essa gema esta travada." end
	if not cobrar(player, PRECO_TROCAR[g.q + 1]) then
		return string.format("Trocar o dominio custa %d gold.", PRECO_TROCAR[g.q + 1])
	end
	g.d = (g.d + 1) % 4
	local eq = ativas(player)
	for d, n in pairs(eq) do
		if n == g.n then eq[d] = nil end
	end
	gravarJson(player, "ativas", eq)
	gravarJson(player, "gemas", lista)
end

-- travar/destravar: param = posicao
acoes[3] = function(player, pos)
	local lista = gemas(player)
	local g = lista[tonumber(pos) or 0]
	if not g then return "Gema invalida." end
	g.l = not g.l
	gravarJson(player, "gemas", lista)
end

-- melhorar o grau de um modificador: param = fragmento (0 menor, 1 maior), pos = modificador
acoes[4] = function(player, tipo, mod)
	tipo = tonumber(tipo) == 1 and 1 or 0
	mod = tonumber(mod) or -1
	local existe = tipo == 0 and RODA_GEMAS.basico[mod] or RODA_GEMAS.supremo[mod]
	if not existe then return "Modificador invalido." end
	local gr = graus(player)
	local tab = tipo == 0 and gr.b or gr.s
	local atual = tonumber(tab[tostring(mod)]) or 0
	local custo = CUSTO_GRAU[tipo][atual + 1]
	if not custo then return "Esse modificador ja esta no grau maximo." end
	local f = fragmentos(player)
	local chave = tipo == 0 and "l" or "g"
	if (f[chave] or 0) < custo[2] then
		return string.format("Precisa de %d fragmentos %s.", custo[2], tipo == 0 and "menores" or "maiores")
	end
	if not cobrar(player, custo[1]) then
		return string.format("Melhorar custa %d gold.", custo[1])
	end
	f[chave] = f[chave] - custo[2]
	gravarJson(player, "fragmentos", f)
	tab[tostring(mod)] = atual + 1
	gravarJson(player, "graus", gr)
	player:sendTextMessage(MESSAGE_INFO_DESCR, string.format("[Roda do Destino] %s agora no grau %d.", existe.nome, atual + 1))
end

function RODA_OT.acaoGema(player, acao, param, pos)
	local f = acoes[tonumber(acao) or -1]
	if not f then
		return
	end
	local tile = Tile(player:getPosition())
	if not (tile and tile:hasFlag(TILESTATE_PROTECTIONZONE)) then
		player:sendCancelMessage("O Gem Atelier so funciona em zona de protecao.")
		return
	end
	local erro
	if tonumber(acao) == 4 then
		erro = f(player, param, pos)
	else
		-- a janela manda a posicao 1..N da gema (gemID); revelar manda a qualidade
		erro = f(player, param)
	end
	if erro then
		player:sendCancelMessage(erro)
	end
	RODA_OT.aplicar(player)
end

-- gemas caindo dos monstros (no corpo, da vocacao de quem ganhou o loot)
local function gemaPara(player)
	local voc = player and vocacaoRoda(player) or 0
	return GEMAS_ITEM[voc > 0 and voc or math.random(1, 5)]
end

local queda = EventCallback
queda.onDropLoot = function(monster, corpse)
	if FOLGAOT_BOSSES_RECOMPENSA and FOLGAOT_BOSSES_RECOMPENSA[monster:getName():lower()] then
		return -- bosses com recompensa: a gema vai na recompensa (RODA_OT.gemaBoss)
	end
	local exp = monster:getType():experience()
	if exp < 1000 then
		return
	end
	local player = Player(corpse:getCorpseOwner())
	local itens = gemaPara(player)
	local r = math.random(100000)
	if exp >= 6000 and r <= 150 then
		corpse:addItem(itens[2], 1)
	elseif r <= 400 then
		corpse:addItem(itens[1], 1)
	end
end
queda:register()

-- recompensa dos bosses: chance de gema na mochila de cada jogador (sistemas/recompensa_boss.lua)
function RODA_OT.gemaBoss(player)
	local itens = gemaPara(player)
	local r = math.random(1000)
	if r <= 30 then return itens[3] end
	if r <= 130 then return itens[2] end
	if r <= 380 then return itens[1] end
	return nil
end
