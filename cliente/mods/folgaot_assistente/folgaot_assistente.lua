-- FolgaOt: Assistente, o bot do FolgaOt (o unico permitido): cura, combate com rotacao de magias, suporte,
-- equipamento, cavebot (caca sozinho, com exploracao automatica) e outros, tudo numa janela (Ctrl+J).
-- As regras ficam salvas por personagem (g_settings, no "folgaot_assistente").
--
-- Rotacao de magias (aba Combate): a lista e de prioridade. Cada magia tem a sua recarga (da lista de magias do
-- cliente, ou a "recarga propria" da regra); o Assistente pula as que estao recarregando, sem mana ou acima do level
-- e lanca a primeira pronta. A recarga so comeca quando a magia sai de verdade (o servidor repete as palavras).
-- O botao "Montar rotacao" preenche a lista com as magias de ataque da vocacao (vocacao: opcode 210, mod folgaot).
local janela, botao, ciclo = nil, nil, nil
local abaAtual = 'cura'
local cfg = nil
local proximo = {magia = 0, pocao = 0, ataque = 0, suporte = 0, equip = 0, andar = 0, ocioso = 0, comer = 0, alarme = 0, runa = 0, seguir = 0}
local inicioSuporte = {}

local ABAS = {
  {id = 'cura', nome = 'Cura', titulo = 'Cura - lista de prioridade',
    tipos = {{'magia', 'Magia'}, {'pocao', 'Poção'}},
    conds = {{'hp', 'HP% <='}, {'mp', 'MP% <='}}, soSe = true},
  {id = 'combate', nome = 'Combate', titulo = 'Combate - ataca o alvo selecionado',
    tipos = {{'magia', 'Magia'}, {'runa', 'Runa no alvo'}},
    conds = {{'alvo', 'Tem alvo'}, {'monstros', 'Monstros perto >='}, {'alvohp', 'Vida do alvo% <='}}, soSe = true},
  {id = 'suporte', nome = 'Suporte', titulo = 'Suporte - magias e itens de apoio',
    tipos = {{'magia', 'Magia'}, {'item', 'Usar item'}},
    conds = {{'semhaste', 'Sem haste'}, {'semescudo', 'Sem magic shield'}, {'intervalo', 'A cada (segundos)'}, {'hp', 'HP% <='}}, soSe = true},
  {id = 'equip', nome = 'Equipamento', titulo = 'Equipamento - anel e amuleto',
    tipos = {{'anel', 'Anel'}, {'amuleto', 'Amuleto'}},
    conds = {{'sempre', 'Sempre'}, {'hp', 'HP% <='}, {'mp', 'MP% <='}}, soSe = false},
  {id = 'amigos', nome = 'Amigos', titulo = 'Amigos - curar quem está com você',
    tipos = {{'magia', 'Magia (use %s para o nome)'}, {'runa', 'Runa no amigo'}, {'pocao', 'Poção no amigo'}},
    conds = {{'amigohp', 'Vida do amigo% <='}}, soSe = true, amigo = true},
  {id = 'cavebot', nome = 'Cavebot', titulo = 'Cavebot - anda pelos pontos e ataca'},
  {id = 'outros', nome = 'Outros', titulo = 'Outros'},
}

-- nomes das pocoes e runas mais usadas (id do cliente 8.60)
local NOMES_ITENS = {
  [266] = 'Health Potion', [236] = 'Strong Health Potion', [239] = 'Great Health Potion', [7643] = 'Ultimate Health Potion',
  [268] = 'Mana Potion', [237] = 'Strong Mana Potion', [238] = 'Great Mana Potion', [7642] = 'Great Spirit Potion',
  [3160] = 'Ultimate Healing Rune', [3155] = 'Sudden Death Rune', [3191] = 'Great Fireball Rune', [3200] = 'Explosion Rune',
  [3161] = 'Avalanche Rune', [3202] = 'Thunderstorm Rune', [3175] = 'Stone Shower Rune', [3165] = 'Paralyze Rune',
  [3052] = 'Life Ring', [3048] = 'Might Ring', [3051] = 'Energy Ring', [3081] = 'Stone Skin Amulet', [3049] = 'Stealth Ring',
}

local SO_SE = {{'', '-'}, {'mp', 'MP% >='}, {'hp', 'HP% >='}}

local function abaInfo(id)
  for _, a in ipairs(ABAS) do
    if a.id == id then return a end
  end
end

local function textoDe(lista, chave)
  for _, v in ipairs(lista) do
    if v[1] == chave then return v[2] end
  end
  return chave or ''
end

-- ===== configuracao =====
local function padrao()
  return {
    geral = true,
    ligado = {cura = true, combate = false, suporte = false, equip = false, amigos = false, cavebot = false, outros = true},
    cura = {
      {tipo = 'magia', fonte = 'exura gran', cond = 'hp', valor = 45},
      {tipo = 'pocao', fonte = 239, cond = 'hp', valor = 50},
      {tipo = 'magia', fonte = 'exura', cond = 'hp', valor = 75, soSe = 'mp', soSeValor = 20},
      {tipo = 'pocao', fonte = 238, cond = 'mp', valor = 40},
    },
    combate = {},
    suporte = {{tipo = 'magia', fonte = 'utani hur', cond = 'semhaste', valor = 0}},
    equip = {},
    amigos = {},
    cavebot = {pontos = {}, atacar = true, alvos = '', distancia = 7, explorar = false, raio = 50, estilo = 'auto', longe = 4},
    outros = {ocioso = true, comer = 0, alarmePlayer = false, pausarPlayer = false, alarmeVida = 0, seguir = '', runaMagia = '', runaMana = 90, luzTotal = false},
  }
end

local function chaveSalvar()
  return 'folgaot_assistente'
end

-- o g_settings devolve as listas com chaves em texto ("1", "2"...): para o Lua elas ficam vazias (#lista == 0).
-- Volta a ser lista de verdade, na ordem.
local function comoLista(t)
  if type(t) ~= 'table' then return {} end
  local chaves = {}
  for k in pairs(t) do
    local n = tonumber(k)
    if n then chaves[#chaves + 1] = {n = n, k = k} end
  end
  table.sort(chaves, function(a, b) return a.n < b.n end)
  local lista = {}
  for _, c in ipairs(chaves) do lista[#lista + 1] = t[c.k] end
  return lista
end

local function carregar()
  local tudo = g_settings.getNode(chaveSalvar()) or {}
  local nome = g_game.getCharacterName() or 'padrao'
  cfg = tudo[nome] or padrao()
  for _, k in ipairs({'cura', 'combate', 'suporte', 'equip', 'amigos'}) do
    if cfg[k] ~= nil then cfg[k] = comoLista(cfg[k]) end
  end
  if type(cfg.cavebot) == 'table' then
    cfg.cavebot.pontos = comoLista(cfg.cavebot.pontos)
    for _, ponto in ipairs(cfg.cavebot.pontos) do
      ponto.x, ponto.y, ponto.z = tonumber(ponto.x), tonumber(ponto.y), tonumber(ponto.z)
    end
  end
  local p = padrao()
  for k, v in pairs(p) do
    if cfg[k] == nil then cfg[k] = v end
  end
  for k, v in pairs(p.ligado) do
    if cfg.ligado[k] == nil then cfg.ligado[k] = v end
  end
  for k, v in pairs(p.cavebot) do
    if cfg.cavebot[k] == nil then cfg.cavebot[k] = v end
  end
  for k, v in pairs(p.outros) do
    if cfg.outros[k] == nil then cfg.outros[k] = v end
  end
end

-- Luz total: desliga a escuridao do mapa (como se fosse sempre de dia, em qualquer cave)
local function aplicarLuz()
  local mapa = modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
  if not mapa then return end
  if cfg and cfg.outros and cfg.outros.luzTotal then
    mapa:setDrawLights(false)
  else
    local op = modules.client_options
    local ligar, minimo = true, 0
    if op and op.getOption then
      if op.getOption('enableLights') ~= nil then ligar = op.getOption('enableLights') end
      minimo = tonumber(op.getOption('ambientLight')) or 0
    end
    mapa:setMinimumAmbientLight(minimo / 100)
    mapa:setDrawLights(ligar and minimo < 100)
  end
end

local function salvar()
  if not cfg then return end
  local tudo = g_settings.getNode(chaveSalvar()) or {}
  tudo[g_game.getCharacterName() or 'padrao'] = cfg
  g_settings.setNode(chaveSalvar(), tudo)
  g_settings.save()
end

-- ===== execucao =====
local function pct(atual, maximo)
  if not maximo or maximo <= 0 then return 100 end
  return atual * 100 / maximo
end

local function condOk(regra, player)
  local hp = pct(player:getHealth(), player:getMaxHealth())
  local mp = pct(player:getMana(), player:getMaxMana())
  local v = tonumber(regra.valor) or 0
  local c = regra.cond
  local ok
  if c == 'hp' then ok = hp <= v
  elseif c == 'mp' then ok = mp <= v
  elseif c == 'sempre' then ok = true
  elseif c == 'semhaste' then ok = bit.band(player:getStates(), PlayerStates.Haste) == 0
  elseif c == 'semescudo' then ok = bit.band(player:getStates(), PlayerStates.ManaShield) == 0
  elseif c == 'intervalo' then
    local chave = tostring(regra)
    ok = (inicioSuporte[chave] or 0) <= g_clock.millis()
    if ok then inicioSuporte[chave] = g_clock.millis() + math.max(1, v) * 1000 end
  elseif c == 'amigohp' then
    local amigo = regra.criatura
    ok = amigo and amigo:getHealthPercent() <= v
  elseif c == 'alvo' then ok = g_game.isAttacking()
  elseif c == 'alvohp' then
    local alvo = g_game.getAttackingCreature()
    ok = alvo and alvo:getHealthPercent() <= v
  elseif c == 'monstros' then
    local alvo = g_game.getAttackingCreature()
    if not alvo then return false end
    local n, pos = 0, player:getPosition()
    for _, cr in ipairs(g_map.getSpectators(pos, false)) do
      if cr:isMonster() then
        local p = cr:getPosition()
        if p.z == pos.z and math.max(math.abs(p.x - pos.x), math.abs(p.y - pos.y)) <= 3 then n = n + 1 end
      end
    end
    ok = n >= v
  end
  if ok and regra.soSe and regra.soSe ~= '' then
    local sv = tonumber(regra.soSeValor) or 0
    if regra.soSe == 'mp' then ok = mp >= sv elseif regra.soSe == 'hp' then ok = hp >= sv end
  end
  return ok
end

local function usarMagia(palavras)
  g_game.talk(palavras)
end

local function acharItem(id)
  for _, c in pairs(g_game.getContainers()) do
    for _, it in ipairs(c:getItems()) do
      if it:getId() == id then return it end
    end
  end
end

local function equipar(id, slot)
  local player = g_game.getLocalPlayer()
  local atual = player:getInventoryItem(slot)
  if atual and atual:getId() == id then return false end
  local it = acharItem(id)
  if not it then return false end
  g_game.move(it, {x = 65535, y = slot, z = 0}, 1)
  return true
end

local function passoCura(player, agora)
  for _, r in ipairs(cfg.cura) do
    if condOk(r, player) then
      if r.tipo == 'magia' and agora >= proximo.magia then
        usarMagia(r.fonte); proximo.magia = agora + 1000; return
      elseif r.tipo == 'pocao' and agora >= proximo.pocao and tonumber(r.fonte) then
        g_game.useInventoryItemWith(tonumber(r.fonte), player); proximo.pocao = agora + 1000; return
      end
    end
  end
end

-- ===== rotacao de magias =====
local lancadas = {} -- palavras da magia -> quando saiu de verdade (g_clock.millis)
local tentadas = {} -- palavras -> quando o Assistente tentou (para nao repetir enquanto o servidor responde)

local function dadosMagia(palavras)
  if not Spells or not Spells.getSpellByWords then return nil end
  local ok, spell = pcall(Spells.getSpellByWords, tostring(palavras):lower())
  return ok and spell or nil
end

local function recargaDe(regra)
  local propria = tonumber(regra.cd) or 0
  if propria > 0 then return propria * 1000 end
  local spell = regra.tipo == 'magia' and dadosMagia(regra.fonte)
  return spell and tonumber(spell.exhaustion) or 2000
end

local function magiaPronta(regra, player, agora)
  if regra.tipo ~= 'magia' then return true end
  local palavras = tostring(regra.fonte):lower()
  if agora < (lancadas[palavras] or 0) + recargaDe(regra) then return false end
  if agora < (tentadas[palavras] or 0) + 1200 then return false end
  local spell = dadosMagia(palavras)
  if spell then
    if (tonumber(spell.mana) or 0) > player:getMana() then return false end
    if (tonumber(spell.level) or 0) > player:getLevel() then return false end
  end
  return true
end

-- o servidor repete as palavras de quem lanca a magia: so entao a recarga comeca
local function aoFalar(name, level, mode, text)
  local player = g_game.getLocalPlayer()
  if not player or name ~= player:getName() or not text then return end
  if mode ~= MessageModes.Say and mode ~= MessageModes.Spell and mode ~= MessageModes.MonsterSay then return end
  lancadas[text:lower():match('^%s*(.-)%s*$')] = g_clock.millis()
end

local function passoCombate(player, agora)
  if agora < proximo.ataque or not g_game.isAttacking() then return end
  local alvo = g_game.getAttackingCreature()
  for _, r in ipairs(cfg.combate) do
    -- runa que o jogador nao tem: passa para a proxima da lista sem gastar a vez
    local temRuna = r.tipo ~= 'runa' or not player.getItemsCount or player:getItemsCount(tonumber(r.fonte) or 0) > 0
    if temRuna and condOk(r, player) and magiaPronta(r, player, agora) then
      if r.tipo == 'magia' then
        usarMagia(r.fonte)
        tentadas[tostring(r.fonte):lower()] = agora
      elseif r.tipo == 'runa' and alvo and tonumber(r.fonte) then
        g_game.useInventoryItemWith(tonumber(r.fonte), alvo)
      end
      -- grupo de ataque: uma magia a cada 2 s (a proxima da lista sai assim que o grupo libera; a folga de 0,2 s evita
      -- chegar ao servidor antes do fim da trava do grupo)
      proximo.ataque = agora + 2200
      return
    end
  end
end

-- Como cada vocacao caca no Tibia atual:
--   knight e monk: vao para cima do monstro (corpo a corpo), juntam varios e usam as magias de area em volta;
--   paladin: fica longe (3-4 sqm), ataca de longe e usa a area (Divine Caldera) com 3 ou mais monstros;
--   sorcerer e druid: ficam longe, usam as magias de area grandes (exevo gran mas) com 3 ou mais monstros, a runa de
--   area do elemento (Great Fireball / Avalanche) com 2 ou mais e a Sudden Death no alvo.
-- Vocacao no servidor: 1 sorcerer, 2 druid, 3 paladin, 4 knight, 5-8 promovidos, 9 monk, 10 exalted monk.
local PERFIS = {
  [1] = {nome = 'sorcerer', estilo = 'longe', runas = {
    {id = 3191, nome = 'great fireball', level = 30, area = true},
    {id = 3155, nome = 'sudden death', level = 45}}},
  [2] = {nome = 'druid', estilo = 'longe', runas = {
    {id = 3161, nome = 'avalanche', level = 30, area = true},
    {id = 3155, nome = 'sudden death', level = 45}}},
  [3] = {nome = 'paladin', estilo = 'longe', runas = {}},
  [4] = {nome = 'knight', estilo = 'perto', runas = {}},
  [9] = {nome = 'monk', estilo = 'perto', runas = {}},
}

-- vocacao no numero do servidor. O cliente usa a numeracao do Tibia atual (knight 1, paladin 2, sorcerer 3, druid 4,
-- monk 5, +10 promovido); no 8.60 ela vem do opcode 210 (mod folgaot, que faz o getVocation devolver esse numero).
local function vocacaoServidor()
  local player = g_game.getLocalPlayer()
  local c = player and player:getVocation() or 0
  if c == 0 then
    c = tonumber(modules.folgaot and modules.folgaot.FolgaOtVocacao) or 0
  end
  local CLIENTE_SERVIDOR = {[1] = 4, [2] = 3, [3] = 1, [4] = 2, [5] = 9, [11] = 8, [12] = 7, [13] = 5, [14] = 6, [15] = 10}
  return CLIENTE_SERVIDOR[c] or 0
end

local function perfilVocacao()
  local v = vocacaoServidor()
  if v == 10 then v = 9 elseif v >= 5 and v <= 8 then v = v - 4 end
  return PERFIS[v], v
end

-- monta a rotacao com as magias de ataque da vocacao (as mais fortes, de recarga longa, primeiro)
local VOC_PROMOVIDA = {[1] = 5, [2] = 6, [3] = 7, [4] = 8, [9] = 10}
local function montarRotacao(abaId)
  abaId = abaId or 'combate'
  local player = g_game.getLocalPlayer()
  local perfil, base = perfilVocacao()
  if not perfil or not SpellInfo or not SpellInfo.Default then
    return false, 'Nao sei a sua vocacao ainda. Entre no jogo e tente de novo.'
  end
  local lista = {}
  local grupo = abaId == 'cura' and 2 or 1
  for _, spell in pairs(SpellInfo.Default) do
    local doGrupo = spell.group and spell.group[grupo]
    local daVoc = false
    for _, v in ipairs(spell.vocations or {}) do
      if v == base or v == VOC_PROMOVIDA[base] then daVoc = true end
    end
    -- cura: so as que curam a si mesmo (sem alvo e sem nome), e com recarga curta (as de 1 minuto ficam de fora)
    local servePraCura = abaId ~= 'cura' or (not spell.needTarget and (spell.exhaustion or 0) <= 6000 and spell.words:find('^exura'))
    if doGrupo and daVoc and servePraCura and spell.type == 'Instant' and (spell.level or 0) <= player:getLevel() and not spell.parameter then
      lista[#lista + 1] = spell
    end
  end
  if abaId == 'cura' then
    -- a mais forte (level mais alto) com a vida mais baixa; as outras sobem a faixa
    table.sort(lista, function(a, b) return (a.level or 0) > (b.level or 0) end)
    local regras = {}
    for i, spell in ipairs(lista) do
      if i > 3 then break end
      regras[#regras + 1] = {tipo = 'magia', fonte = spell.words, cond = 'hp', valor = ({40, 65, 85})[i]}
    end
    if #regras == 0 then
      return false, 'Nenhuma magia de cura para a sua vocacao e level.'
    end
    local nMagias = #regras
    -- as pocoes que ja estavam na lista continuam (depois das magias)
    for _, r in ipairs(cfg.cura or {}) do
      if r.tipo == 'pocao' then regras[#regras + 1] = r end
    end
    cfg.cura = regras
    return true, string.format('Cura montada com %d magias (e as pocoes que ja estavam). Ajuste a vida de cada uma.', nMagias)
  end
  table.sort(lista, function(a, b)
    if (a.exhaustion or 0) ~= (b.exhaustion or 0) then return (a.exhaustion or 0) > (b.exhaustion or 0) end
    return (a.level or 0) > (b.level or 0)
  end)
  local areas, alvos = {}, {}
  for _, spell in ipairs(lista) do
    -- magia de area em volta do jogador (sem alvo e sem alcance): so com monstros juntos (as grandes, 3 ou mais)
    local area = not spell.needTarget and (spell.range or -1) < 0
    if area then
      local grande = spell.words:find('^exevo gran mas') or spell.words:find('^exori gran$')
      areas[#areas + 1] = {tipo = 'magia', fonte = spell.words, cond = 'monstros', valor = grande and 3 or 2}
    else
      alvos[#alvos + 1] = {tipo = 'magia', fonte = spell.words, cond = 'alvo', valor = 0}
    end
  end
  -- ordem: area grande, area pequena, runa de area, magias no alvo e por ultimo a runa no alvo
  table.sort(areas, function(a, b) return a.valor > b.valor end)
  local regras = {}
  for _, r in ipairs(areas) do regras[#regras + 1] = r end
  local nRunas = 0
  for _, ru in ipairs(perfil.runas) do
    if ru.area and player:getLevel() >= ru.level then
      regras[#regras + 1] = {tipo = 'runa', fonte = ru.id, cond = 'monstros', valor = 2}
      nRunas = nRunas + 1
    end
  end
  for _, r in ipairs(alvos) do regras[#regras + 1] = r end
  for _, ru in ipairs(perfil.runas) do
    if not ru.area and player:getLevel() >= ru.level then
      regras[#regras + 1] = {tipo = 'runa', fonte = ru.id, cond = 'alvo', valor = 0}
      nRunas = nRunas + 1
    end
  end
  if #regras == 0 then
    return false, 'Nenhuma magia de ataque para a sua vocacao e level.'
  end
  cfg.combate = regras
  return true, string.format('Ataque de %s montado: %d magias e %d runas (%s). Ajuste a ordem e as condicoes como quiser.',
    perfil.nome, #regras - nRunas, nRunas, perfil.estilo == 'perto' and 'vai para cima do monstro' or 'fica longe do monstro')
end

-- jeito de ficar na luta: 'perto' segue o monstro; 'longe' fica a cb.longe sqm (paladin e magos), saindo de perto
-- quando o monstro encosta
local function estiloAtaque()
  local e = cfg.cavebot.estilo or 'auto'
  if e == 'auto' then
    local perfil = perfilVocacao()
    return perfil and perfil.estilo or 'perto'
  end
  return e
end

local ultimoChase, proximoAfastar = nil, 0
local function posicionar(player, agora)
  local alvo = g_game.getAttackingCreature()
  if not alvo then return end
  local estilo = estiloAtaque()
  local pos, pa = player:getPosition(), alvo:getPosition()
  local dist = math.max(math.abs(pa.x - pos.x), math.abs(pa.y - pos.y))
  local querido = math.max(2, math.min(6, tonumber(cfg.cavebot.longe) or 4))
  local chase = ChaseOpponent
  if estilo == 'longe' and dist <= querido + 2 then chase = DontChase end
  if ultimoChase ~= chase then
    g_game.setChaseMode(chase)
    ultimoChase = chase
  end
  if estilo ~= 'longe' or agora < proximoAfastar or player:isAutoWalking() then return end
  -- monstros perto demais: procura um piso a ate 3 sqm que fique longe de todos e ainda no alcance do alvo
  local monstros, encostado = {}, false
  for _, cr in ipairs(g_map.getSpectators(pos, false)) do
    if cr:isMonster() then
      local p = cr:getPosition()
      if p.z == pos.z then
        monstros[#monstros + 1] = p
        if math.max(math.abs(p.x - pos.x), math.abs(p.y - pos.y)) <= 1 then encostado = true end
      end
    end
  end
  if not encostado and dist >= querido - 1 then return end
  local melhor, nota = nil, -1
  for dy = -3, 3 do
    for dx = -3, 3 do
      if dx ~= 0 or dy ~= 0 then
        local q = {x = pos.x + dx, y = pos.y + dy, z = pos.z}
        local t = g_map.getTile(q)
        if t and t:isWalkable() and t:isPathable() then
          local menor = 99
          for _, m in ipairs(monstros) do
            menor = math.min(menor, math.max(math.abs(m.x - q.x), math.abs(m.y - q.y)))
          end
          local dAlvo = math.max(math.abs(pa.x - q.x), math.abs(pa.y - q.y))
          if menor >= 2 and dAlvo <= querido + 1 then
            local n = math.min(menor, querido) * 10 - math.abs(dAlvo - querido) * 3 - math.max(math.abs(dx), math.abs(dy))
            if n > nota then
              local _, res = g_map.findPath(pos, q, 30, 0)
              if res == 0 then melhor, nota = q, n end
            end
          end
        end
      end
    end
  end
  if melhor then
    player:autoWalk(melhor)
  end
  proximoAfastar = agora + 700
end

local function passoSuporte(player, agora)
  if agora < proximo.suporte then return end
  for _, r in ipairs(cfg.suporte) do
    if condOk(r, player) then
      if r.tipo == 'magia' then usarMagia(r.fonte)
      elseif tonumber(r.fonte) then g_game.useInventoryItem(tonumber(r.fonte)) end
      proximo.suporte = agora + 1000
      return
    end
  end
end

local function passoEquip(player, agora)
  if agora < proximo.equip then return end
  for _, r in ipairs(cfg.equip) do
    if condOk(r, player) and tonumber(r.fonte) then
      local slot = r.tipo == 'anel' and InventorySlotFinger or InventorySlotNeck
      if equipar(tonumber(r.fonte), slot) then
        proximo.equip = agora + 1000
        return
      end
    end
  end
end

local function nomesAlvos()
  local t = {}
  for nome in (cfg.cavebot.alvos or ''):gmatch('[^,]+') do
    t[nome:trim():lower()] = true
  end
  return t
end

-- Auto explore: sem pontos gravados, anda sozinho para os lugares da cave que ainda nao visitou (dentro do raio a
-- partir de onde foi ligado) e ataca o que achar. Lugares visitados sao esquecidos depois de 4 minutos, para ele
-- poder voltar e rodar a cave de novo. Nao sobe nem desce escadas (fica no andar onde foi ligado).
local explorar = {visitados = {}, inicio = nil, dir = {0, 0}, desde = 0, limpeza = 0}

local function chavePos(x, y, z)
  return x .. ',' .. y .. ',' .. z
end

local function marcarVisitado(pos, agora)
  for dy = -2, 2 do
    for dx = -2, 2 do
      explorar.visitados[chavePos(pos.x + dx, pos.y + dy, pos.z)] = agora
    end
  end
end

local function reiniciarExplorar()
  explorar.visitados, explorar.inicio, explorar.dir, explorar.desde = {}, nil, {0, 0}, 0
end

local function sinal(n)
  return n > 0 and 1 or (n < 0 and -1 or 0)
end

local function passoExplorar(player, agora)
  local cb = cfg.cavebot
  local pos = player:getPosition()
  if not explorar.inicio or explorar.inicio.z ~= pos.z and not player:isAutoWalking() then
    explorar.inicio = {x = pos.x, y = pos.y, z = pos.z}
  end
  marcarVisitado(pos, agora)
  if agora >= explorar.limpeza then
    for k, t in pairs(explorar.visitados) do
      if agora - t > 4 * 60 * 1000 then explorar.visitados[k] = nil end
    end
    explorar.limpeza = agora + 10000
  end
  if player:isAutoWalking() and agora < explorar.desde + 8000 then return end
  if agora < proximo.andar then return end
  local raio = tonumber(cb.raio) or 50
  local ini = explorar.inicio
  local lista = {}
  for dy = -5, 5 do
    for dx = -7, 7 do
      local d = math.max(math.abs(dx), math.abs(dy))
      local x, y = pos.x + dx, pos.y + dy
      if d >= 3 and not explorar.visitados[chavePos(x, y, pos.z)]
          and math.max(math.abs(x - ini.x), math.abs(y - ini.y)) <= raio then
        local tile = g_map.getTile({x = x, y = y, z = pos.z})
        if tile and tile:isWalkable(true) and tile:isPathable() and not (tile.isHouseTile and tile:isHouseTile()) then
          local livres = 0
          for vy = -1, 1 do
            for vx = -1, 1 do
              if not explorar.visitados[chavePos(x + vx, y + vy, pos.z)] then livres = livres + 1 end
            end
          end
          local nota = d + livres * 0.5 + math.random() * 1.5
          if sinal(dx) == explorar.dir[1] and sinal(dy) == explorar.dir[2] then nota = nota + 3 end
          lista[#lista + 1] = {x = x, y = y, z = pos.z, nota = nota, dx = sinal(dx), dy = sinal(dy)}
        end
      end
    end
  end
  table.sort(lista, function(a, b) return a.nota > b.nota end)
  for i = 1, math.min(6, #lista) do
    local c = lista[i]
    local _, res = g_map.findPath(pos, {x = c.x, y = c.y, z = c.z}, 400, 0)
    if res == 0 then
      player:autoWalk({x = c.x, y = c.y, z = c.z})
      explorar.dir = {c.dx, c.dy}
      explorar.desde = agora
      proximo.andar = agora + 800
      return
    end
  end
  -- fim da cave (tudo por perto ja foi visitado): volta pelo caminho, indo para o piso visitado ha mais tempo
  -- (ou nunca visitado) numa area maior, sem ficar parado esperando
  local volta = {}
  for dy = -7, 7 do
    for dx = -9, 9 do
      local d = math.max(math.abs(dx), math.abs(dy))
      local x, y = pos.x + dx, pos.y + dy
      if d >= 4 and math.max(math.abs(x - ini.x), math.abs(y - ini.y)) <= raio then
        local tile = g_map.getTile({x = x, y = y, z = pos.z})
        if tile and tile:isWalkable(true) and tile:isPathable() and not (tile.isHouseTile and tile:isHouseTile()) then
          local quando = explorar.visitados[chavePos(x, y, pos.z)]
          local nota = (quando and (agora - quando) or 600000) / 1000 + d + math.random() * 2
          volta[#volta + 1] = {x = x, y = y, z = pos.z, nota = nota, dx = sinal(dx), dy = sinal(dy)}
        end
      end
    end
  end
  table.sort(volta, function(a, b) return a.nota > b.nota end)
  for i = 1, math.min(8, #volta) do
    local c = volta[i]
    local _, res = g_map.findPath(pos, {x = c.x, y = c.y, z = c.z}, 400, 0)
    if res == 0 then
      player:autoWalk({x = c.x, y = c.y, z = c.z})
      explorar.dir = {c.dx, c.dy}
      explorar.desde = agora
      proximo.andar = agora + 800
      return
    end
  end
  -- nem voltando: esquece o que e mais antigo que 15 s e tenta de novo logo
  for k, t in pairs(explorar.visitados) do
    if agora - t > 15000 then explorar.visitados[k] = nil end
  end
  explorar.dir = {-explorar.dir[1], -explorar.dir[2]}
  proximo.andar = agora + 500
end

local jogadorEstranho -- definida mais abaixo (usada aqui para pausar o cavebot)
local cavebotIndice = 1
local cavebotSentido = 1      -- 1 = indo pelos pontos, -1 = voltando (rota que nao fecha um circulo)
local cavebotFalhas = 0       -- tentativas sem conseguir andar ate o ponto atual
local cavebotUltima = nil     -- onde o personagem estava na ultima tentativa de andar
local ignorados, ataqueAtual = {}, {id = 0, desde = 0, vida = 100}
local function passoCavebot(player, agora)
  local cb = cfg.cavebot
  if cfg.outros.pausarPlayer and jogadorEstranho(player) then
    if player:isAutoWalking() then player:stopAutoWalk() end
    return
  end
  -- alvo que nao da para alcancar (atras de parede, em outro lado do rio...) fica ignorado por 1 minuto
  if g_game.isAttacking() then
    local atual = g_game.getAttackingCreature()
    if atual then
      if ataqueAtual.id ~= atual:getId() then
        ataqueAtual.id, ataqueAtual.desde, ataqueAtual.vida = atual:getId(), agora, atual:getHealthPercent()
      elseif atual:getHealthPercent() < ataqueAtual.vida then
        ataqueAtual.desde, ataqueAtual.vida = agora, atual:getHealthPercent()
      elseif agora - ataqueAtual.desde > 6000 then
        ignorados[atual:getId()] = agora + 60000
        g_game.cancelAttack()
      end
    end
  end
  if cb.atacar and not g_game.isAttacking() then
    local alvos = nomesAlvos()
    local todos = next(alvos) == nil
    local pos = player:getPosition()
    local lista = {}
    for _, cr in ipairs(g_map.getSpectators(pos, false)) do
      if cr:isMonster() and (todos or alvos[cr:getName():lower()]) and (ignorados[cr:getId()] or 0) < agora then
        local p = cr:getPosition()
        local d = math.max(math.abs(p.x - pos.x), math.abs(p.y - pos.y))
        if p.z == pos.z and d <= (tonumber(cb.distancia) or 7) then lista[#lista + 1] = {cr = cr, d = d} end
      end
    end
    table.sort(lista, function(a, b) return a.d < b.d end)
    for _, c in ipairs(lista) do
      local alcanca = c.d <= 1
      if not alcanca then
        local _, res = g_map.findPath(pos, c.cr:getPosition(), 300, 18) -- 2 + 16: o proprio monstro no destino nao bloqueia o caminho
        alcanca = res == 0
      end
      if alcanca then
        g_game.attack(c.cr)
        return
      end
      ignorados[c.cr:getId()] = agora + 10000
    end
  end
  if g_game.isAttacking() then
    posicionar(player, agora)
    return
  end
  if cb.explorar then passoExplorar(player, agora) return end
  if #cb.pontos == 0 or agora < proximo.andar then return end
  local n = #cb.pontos
  if cavebotIndice > n or cavebotIndice < 1 then cavebotIndice, cavebotSentido = 1, 1 end
  local alvo = cb.pontos[cavebotIndice]
  local pos = player:getPosition()

  local function avancar()
    cavebotFalhas, cavebotUltima = 0, nil
    local prox = cavebotIndice + cavebotSentido
    if prox > n then
      -- fim da cave: se o ultimo ponto fica perto do primeiro, a rota e um circulo e recomeca; senao volta pelos pontos
      local p1, pn = cb.pontos[1], cb.pontos[n]
      if n > 2 and p1.z == pn.z and math.max(math.abs(p1.x - pn.x), math.abs(p1.y - pn.y)) <= 12 then
        prox = 1
      else
        cavebotSentido = -1
        prox = math.max(1, n - 1)
      end
    elseif prox < 1 then
      cavebotSentido = 1
      prox = math.min(n, 2)
    end
    cavebotIndice = prox
  end

  if pos.z == alvo.z and math.max(math.abs(pos.x - alvo.x), math.abs(pos.y - alvo.y)) <= 1 then
    avancar()
    return
  end
  if not player:isAutoWalking() then
    -- conta como falha se o cliente nao achou caminho ou se o personagem nao saiu do lugar desde a ultima tentativa
    local parado = cavebotUltima and cavebotUltima.x == pos.x and cavebotUltima.y == pos.y and cavebotUltima.z == pos.z
    local ok = player:autoWalk({x = alvo.x, y = alvo.y, z = alvo.z})
    if ok == false or parado then
      cavebotFalhas = cavebotFalhas + 1
    else
      cavebotFalhas = 0
    end
    cavebotUltima = {x = pos.x, y = pos.y, z = pos.z}
    -- ponto que nao da para alcancar (bloqueado, outro andar sem escada no caminho...): pula para o proximo
    if cavebotFalhas >= 4 then
      avancar()
    end
    proximo.andar = agora + 1500
  end
end

-- curar amigos: acha o amigo pelo nome na tela
local function acharCriatura(nome)
  if not nome or nome == '' then return nil end
  nome = nome:lower()
  local player = g_game.getLocalPlayer()
  for _, cr in ipairs(g_map.getSpectators(player:getPosition(), false)) do
    if cr:isPlayer() and cr:getName():lower() == nome then return cr end
  end
end

local function passoAmigos(player, agora)
  for _, r in ipairs(cfg.amigos) do
    local amigo = acharCriatura(r.amigo)
    if amigo and amigo:getId() ~= player:getId() then
      r.criatura = amigo
      local ok = condOk(r, player)
      r.criatura = nil
      if ok then
        if r.tipo == 'magia' and agora >= proximo.magia then
          usarMagia((tostring(r.fonte):gsub('%%s', amigo:getName())))
          proximo.magia = agora + 1000
          return
        elseif (r.tipo == 'runa' or r.tipo == 'pocao') and agora >= proximo.pocao and tonumber(r.fonte) then
          g_game.useInventoryItemWith(tonumber(r.fonte), amigo)
          proximo.pocao = agora + 1000
          return
        end
      end
    end
  end
end

-- jogador que nao e voce nem do seu grupo
jogadorEstranho = function(player)
  for _, cr in ipairs(g_map.getSpectators(player:getPosition(), false)) do
    if cr:isPlayer() and cr:getId() ~= player:getId() and (not cr.getShield or cr:getShield() == ShieldNone) then
      return cr
    end
  end
end

local function aviso(texto)
  pcall(function() modules.game_textmessage.displayGameMessage(texto) end)
end

local function passoOutros(player, agora)
  local o = cfg.outros
  if (o.alarmePlayer or o.pausarPlayer) and agora >= proximo.alarme then
    local estranho = jogadorEstranho(player)
    if estranho then
      if o.alarmePlayer then aviso('[Assistente] Jogador na tela: ' .. estranho:getName()) end
      proximo.alarme = agora + 5000
    end
  end
  if (tonumber(o.alarmeVida) or 0) > 0 and agora >= proximo.alarme and pct(player:getHealth(), player:getMaxHealth()) <= tonumber(o.alarmeVida) then
    aviso(string.format('[Assistente] Vida baixa: %d%%', math.floor(pct(player:getHealth(), player:getMaxHealth()))))
    proximo.alarme = agora + 3000
  end
  if o.seguir and o.seguir ~= '' and not g_game.isAttacking() and agora >= proximo.seguir then
    local alvo = acharCriatura(o.seguir)
    if alvo and g_game.getFollowingCreature() ~= alvo then g_game.follow(alvo) end
    proximo.seguir = agora + 2000
  end
  if o.runaMagia and o.runaMagia ~= '' and agora >= proximo.runa and agora >= proximo.magia
      and pct(player:getMana(), player:getMaxMana()) >= (tonumber(o.runaMana) or 90) then
    usarMagia(o.runaMagia)
    proximo.runa, proximo.magia = agora + 2000, agora + 1000
  end
  if o.ocioso and agora >= proximo.ocioso then
    g_game.turn((player:getDirection() + 1) % 4)
    proximo.ocioso = agora + 5 * 60 * 1000
  end
  if tonumber(o.comer) and tonumber(o.comer) > 0 and agora >= proximo.comer then
    g_game.useInventoryItem(tonumber(o.comer))
    proximo.comer = agora + 60 * 1000
  end
end

local function rodar()
  if not cfg or not cfg.geral or not g_game.isOnline() then return end
  local player = g_game.getLocalPlayer()
  if not player or player:getHealth() <= 0 then return end
  local agora = g_clock.millis()
  local L = cfg.ligado
  if L.cura then passoCura(player, agora) end
  if L.suporte then passoSuporte(player, agora) end
  if L.equip then passoEquip(player, agora) end
  if L.combate then passoCombate(player, agora) end
  if L.amigos then passoAmigos(player, agora) end
  if L.cavebot then passoCavebot(player, agora) end
  if L.outros then passoOutros(player, agora) end
end

-- ===== janela =====
local desenhar

local function nomeFonte(regra)
  if regra.tipo == 'magia' then
    local spell = Spells and Spells.getSpellByWords and Spells.getSpellByWords(tostring(regra.fonte))
    return spell and spell.name or tostring(regra.fonte), tostring(regra.fonte), spell
  end
  local id = tonumber(regra.fonte) or 0
  return NOMES_ITENS[id] or ('Item ' .. id), textoDe(abaInfo(abaAtual).tipos or {}, regra.tipo), nil
end

local function condTexto(aba, regra)
  local t = textoDe(aba.conds, regra.cond)
  if regra.cond == 'hp' or regra.cond == 'mp' or regra.cond == 'monstros' or regra.cond == 'alvohp' or regra.cond == 'intervalo' or regra.cond == 'amigohp' then
    t = t .. ' ' .. tostring(regra.valor)
  end
  if regra.amigo then t = regra.amigo .. ': ' .. t end
  return t
end

local function abrirEditor(indice)
  local aba = abaInfo(abaAtual)
  local lista = cfg[abaAtual]
  local regra = indice and lista[indice] or {tipo = aba.tipos[1][1], fonte = '', cond = aba.conds[1][1], valor = 50}
  local ok, ed = pcall(g_ui.createWidget, 'AssistEditor', rootWidget)
  if not ok or not ed then
    g_logger.error('Assistente: editor ' .. tostring(ed))
    return
  end
  ed:setText(indice and 'Editar regra' or 'Nova regra')
  local function campo(rotulo)
    local c = g_ui.createWidget('AssistCampo', ed.campos)
    c.rotulo:setText(rotulo)
    return c
  end
  local function combo(c, opcoes, atual)
    local cb = g_ui.createWidget('ComboBox', c)
    cb:setWidth(200)
    cb:addAnchor(AnchorLeft, 'rotulo', AnchorRight)
    cb:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    for _, o in ipairs(opcoes) do cb:addOption(o[2], o[1]) end
    cb:setCurrentOptionByData(atual, true)
    return cb
  end
  local function texto(c, atual)
    local te = g_ui.createWidget('TextEdit', c)
    te:setWidth(200)
    te:addAnchor(AnchorLeft, 'rotulo', AnchorRight)
    te:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    te:setText(tostring(atual or ''))
    return te
  end
  local cTipo = combo(campo('Tipo'), aba.tipos, regra.tipo)
  local campoFonte = campo('Magia ou id do item')
  local cFonte = texto(campoFonte, regra.fonte)
  cFonte:setWidth(160)
  -- previa do item (desenho) ao lado do id
  local previa = g_ui.createWidget('Item', campoFonte)
  previa:setSize({width = 24, height = 24})
  previa:setVirtual(true)
  previa:addAnchor(AnchorLeft, 'prev', AnchorRight)
  previa:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  previa:setMarginLeft(6)
  local function atualizarPrevia()
    local id = tonumber(cFonte:getText())
    if id and id > 0 then
      previa:setItemId(id)
      previa:setVisible(true)
    else
      previa:setVisible(false)
    end
  end
  cFonte.onTextChange = atualizarPrevia
  atualizarPrevia()
  -- grade com os desenhos das pocoes, runas e aneis mais usados: clique para escolher
  local temTipo = {}
  for _, tp in ipairs(aba.tipos) do temTipo[tp[1]] = true end
  local rotuloGrade = g_ui.createWidget('Label', ed.campos)
  rotuloGrade:setText('Ou clique num item:')
  rotuloGrade:setColor('#e0aa48')
  rotuloGrade:setMarginTop(4)
  local grade = g_ui.createWidget('AssistGrade', ed.campos)
  local ids = {}
  for id in pairs(NOMES_ITENS) do ids[#ids + 1] = id end
  local function ordem(id)
    local n = NOMES_ITENS[id]
    return (n:find('Potion') and 1 or (n:find('Rune') and 2 or 3)) * 100000 + id
  end
  table.sort(ids, function(x, y) return ordem(x) < ordem(y) end)
  for _, id in ipairs(ids) do
    local b = g_ui.createWidget('AssistItemBotao', grade)
    b:setItemId(id)
    b:setTooltip(NOMES_ITENS[id] .. ' (id ' .. id .. ')')
    b.onClick = function()
      cFonte:setText(tostring(id))
      local n = NOMES_ITENS[id]
      if n:find('Potion') and temTipo.pocao then
        cTipo:setCurrentOptionByData('pocao', true)
      elseif n:find('Rune') and temTipo.runa then
        cTipo:setCurrentOptionByData('runa', true)
      end
      atualizarPrevia()
    end
  end
  local cAmigo
  if aba.amigo then
    cAmigo = texto(campo('Nome do amigo'), regra.amigo or '')
  end
  local cCond = combo(campo('Condição'), aba.conds, regra.cond)
  local cValor = texto(campo('Valor'), regra.valor)
  local cSoSe, cSoSeValor
  if aba.soSe then
    cSoSe = combo(campo('Só se'), SO_SE, regra.soSe or '')
    cSoSeValor = texto(campo('Valor do "só se"'), regra.soSeValor or '')
  end
  local cCd
  if abaAtual == 'combate' then
    cCd = texto(campo('Recarga propria (s, 0 = da magia)'), regra.cd or 0)
  end
  local dica = g_ui.createWidget('Label', ed.campos)
  dica:setTextWrap(true)
  dica:setHeight(42)
  dica:setColor('#a89a88')
  dica:setText(aba.amigo and 'Magia: use %s no lugar do nome (ex.: exura sio "%s"). Runa ou poção: o id do item no cliente (ex.: 3160 = UH).'
    or 'Magia: escreva as palavras (ex.: exura gran). Poção, runa ou item: o id do item no cliente (olhe o item com Ctrl+Shift e veja o id).')
  ed.botoes.cancelar.onClick = function() ed:destroy() end
  ed.botoes.salvar.onClick = function()
    local nova = {
      tipo = cTipo:getCurrentOption().data,
      fonte = cFonte:getText():trim(),
      cond = cCond:getCurrentOption().data,
      valor = tonumber(cValor:getText()) or 0,
    }
    if nova.tipo ~= 'magia' then nova.fonte = tonumber(nova.fonte) or 0 end
    if cAmigo then
      nova.amigo = cAmigo:getText():trim()
      if nova.amigo == '' then
        dica:setColor('#ff7a6a')
        dica:setText('Escreva o nome do amigo.')
        return
      end
    end
    if cCd then
      nova.cd = tonumber(cCd:getText()) or 0
    end
    if cSoSe then
      nova.soSe = cSoSe:getCurrentOption().data
      nova.soSeValor = tonumber(cSoSeValor:getText()) or 0
    end
    if nova.fonte == '' or nova.fonte == 0 then
      dica:setColor('#ff7a6a')
      dica:setText('Escreva a magia ou o id do item.')
      return
    end
    if indice then lista[indice] = nova else table.insert(lista, nova) end
    salvar()
    ed:destroy()
    desenhar()
  end
  ed:raise()
  ed:focus()
end

local function desenharLista(aba)
  local lista = cfg[aba.id]
  janela.lista:destroyChildren()
  for i, r in ipairs(lista) do
    local w = g_ui.createWidget('AssistLinha', janela.lista)
    local nome, sub, spell = nomeFonte(r)
    w.nome:setText(nome)
    w.sub:setText(sub)
    if spell then
      w.item:setVisible(false)
      w.icone:setImageSource(SpelllistSettings['Default'].iconFile)
      w.icone:setImageClip(Spells.getImageClip(tonumber(spell.clientId) or 0, 'Default'))
    else
      w.icone:setVisible(false)
      if tonumber(r.fonte) then w.item:setItemId(tonumber(r.fonte)) end
    end
    w.cond:setText(condTexto(aba, r))
    w.soSe:setText(aba.soSe and r.soSe and r.soSe ~= '' and (textoDe(SO_SE, r.soSe) .. ' ' .. tostring(r.soSeValor)) or '-')
    w.prio:setText(tostring(i))
    w.subir.onClick = function()
      if i > 1 then lista[i], lista[i - 1] = lista[i - 1], lista[i]; salvar(); desenhar() end
    end
    w.descer.onClick = function()
      if i < #lista then lista[i], lista[i + 1] = lista[i + 1], lista[i]; salvar(); desenhar() end
    end
    w.editar.onClick = function() abrirEditor(i) end
    w.apagar.onClick = function() table.remove(lista, i); salvar(); desenhar() end
  end
  if #lista == 0 then
    local l = g_ui.createWidget('Label', janela.lista)
    l:setText('Nenhuma regra. Clique em "+ Adicionar".')
    l:setColor('#a89a88')
  end
end

local function linhaOpcao(texto)
  local l = g_ui.createWidget('Label', janela.opcoes)
  l:setText(texto)
  l:setTextWrap(true)
  l:setHeight(30)
  l:setColor('#c8bba8')
  return l
end

local function campoOpcao(rotulo, valor, aoMudar)
  local c = g_ui.createWidget('AssistCampo', janela.opcoes)
  c.rotulo:setText(rotulo)
  c.rotulo:setWidth(360)
  local te = g_ui.createWidget('TextEdit', c)
  te:setWidth(200)
  te:addAnchor(AnchorLeft, 'rotulo', AnchorRight)
  te:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  te:setText(tostring(valor or ''))
  te.onTextChange = function(_, t) aoMudar(t); salvar() end
  return te
end

local function checkOpcao(texto, valor, aoMudar)
  local cb = g_ui.createWidget('CheckBox', janela.opcoes)
  cb:setText(texto)
  cb:setHeight(20)
  cb:setChecked(valor and true or false)
  cb.onCheckChange = function(_, v) aoMudar(v); salvar() end
end

local function desenharCavebot()
  local cb = cfg.cavebot
  linhaOpcao(string.format('Pontos gravados: %d. Ande até cada lugar e clique em "Gravar ponto aqui". O cavebot anda de ponto em ponto e ataca os monstros perto; o loot fica com o !autoloot do servidor.', #cb.pontos))
  local linha = g_ui.createWidget('Panel', janela.opcoes)
  linha:setHeight(26)
  linha:setLayout(UIHorizontalLayout.create(linha))
  local function bt(txt, fn)
    local b = g_ui.createWidget('Button', linha)
    b:setText(txt)
    b:setWidth(150)
    b:setHeight(22)
    b:setMarginRight(6)
    b.onClick = fn
  end
  bt('Gravar ponto aqui', function()
    local p = g_game.getLocalPlayer():getPosition()
    table.insert(cb.pontos, {x = p.x, y = p.y, z = p.z})
    salvar(); desenhar()
  end)
  bt('Apagar último ponto', function() table.remove(cb.pontos); salvar(); desenhar() end)
  bt('Apagar todos', function() cb.pontos = {}; cavebotIndice, cavebotSentido = 1, 1; salvar(); desenhar() end)
  checkOpcao('Atacar monstros perto', cb.atacar, function(v) cb.atacar = v end)
  -- jeito de atacar: automatico pela vocacao, ou escolhido
  local linha2 = g_ui.createWidget('Panel', janela.opcoes)
  linha2:setHeight(26)
  linha2:setLayout(UIHorizontalLayout.create(linha2))
  local ESTILOS = {auto = 'pela voca\231\227o', perto = 'perto (corpo a corpo)', longe = 'longe (paladin e magos)'}
  local proxEstilo = {auto = 'perto', perto = 'longe', longe = 'auto'}
  local perfil = perfilVocacao()
  local bEstilo = g_ui.createWidget('Button', linha2)
  bEstilo:setWidth(300)
  bEstilo:setHeight(22)
  bEstilo:setMarginRight(6)
  local function textoEstilo()
    local e = cb.estilo or 'auto'
    local extra = e == 'auto' and perfil and (': ' .. perfil.nome .. ' ' .. (perfil.estilo == 'perto' and 'vai para cima' or 'fica longe')) or ''
    bEstilo:setText('Jeito de atacar: ' .. ESTILOS[e] .. extra)
  end
  textoEstilo()
  bEstilo.onClick = function()
    cb.estilo = proxEstilo[cb.estilo or 'auto'] or 'auto'
    salvar(); textoEstilo()
  end
  local bMontar = g_ui.createWidget('Button', linha2)
  bMontar:setText('Montar ataque da voca\231\227o')
  bMontar:setWidth(190)
  bMontar:setHeight(22)
  bMontar.onClick = function()
    local ok, msg = montarRotacao('combate')
    if ok then
      cb.estilo = 'auto'
      cfg.ligado.combate = true
      salvar()
    end
    pcall(function() janela.rodape.status:setText(msg) end)
    if ok then desenhar() end
  end
  campoOpcao('Dist\226ncia para ficar longe do monstro (sqm, paladin e magos)', cb.longe, function(t) cb.longe = tonumber(t) or 4 end)
  checkOpcao('Auto explore: anda sozinho pela cave (sem pontos), mata o que achar e roda a cave de novo', cb.explorar,
    function(v) cb.explorar = v; reiniciarExplorar() end)
  campoOpcao('Raio do auto explore (sqm a partir de onde ligou)', cb.raio, function(t) cb.raio = tonumber(t) or 50; reiniciarExplorar() end)
  campoOpcao('Só estes monstros (separe por vírgula; vazio = todos)', cb.alvos, function(t) cb.alvos = t end)
  campoOpcao('Distância máxima para atacar', cb.distancia, function(t) cb.distancia = tonumber(t) or 7 end)
  for i, p in ipairs(cb.pontos) do
    if i > 8 then linhaOpcao('...') break end
    linhaOpcao(string.format('%d) %d, %d, %d', i, p.x, p.y, p.z)):setHeight(16)
  end
end

local function desenharOutros()
  local o = cfg.outros
  checkOpcao('Clima: neve nas terras geladas e chuva de vez em quando (só ao ar livre)', g_settings.getBoolean('folgaot_clima', true),
    function(v) g_settings.set('folgaot_clima', v) end)
  checkOpcao('Efeitos das montarias (fogo, gelo, sombra, luz...)', g_settings.getBoolean('folgaot_efeito_montaria', true),
    function(v) g_settings.set('folgaot_efeito_montaria', v) end)
  checkOpcao('Brilho dourado em volta de quem tem VIP', g_settings.getBoolean('folgaot_brilho_vip', false),
    function(v) g_settings.set('folgaot_brilho_vip', v) end)
  checkOpcao('Luz total: o mapa todo fica claro, sem escuridão (caves, noite e subsolo)', o.luzTotal, function(v) o.luzTotal = v; aplicarLuz() end)
  checkOpcao('Anti-ocioso (vira o personagem a cada 5 minutos para não ser desconectado)', o.ocioso, function(v) o.ocioso = v end)
  campoOpcao('Comer a cada minuto (id da comida; 0 = não)', o.comer, function(t) o.comer = tonumber(t) or 0 end)
  checkOpcao('Alarme: avisa quando aparece jogador na tela (que não é do seu grupo)', o.alarmePlayer, function(v) o.alarmePlayer = v end)
  checkOpcao('Pausar o cavebot enquanto tiver jogador estranho na tela', o.pausarPlayer, function(v) o.pausarPlayer = v end)
  campoOpcao('Alarme de vida baixa (HP%; 0 = não)', o.alarmeVida, function(t) o.alarmeVida = tonumber(t) or 0 end)
  campoOpcao('Seguir este jogador (nome; vazio = não)', o.seguir, function(t) o.seguir = t:trim() end)
  campoOpcao('Fazer runa: magia (ex.: adori vita vis; vazio = não)', o.runaMagia, function(t) o.runaMagia = t:trim() end)
  campoOpcao('Fazer runa com mana a partir de (MP%)', o.runaMana, function(t) o.runaMana = tonumber(t) or 90 end)
  linhaOpcao('O Assistente usa as mesmas ações que você faria no teclado: magias, poções, runas e equipamentos que estiverem na mochila.')
end

desenhar = function()
  if not janela or not cfg then return end
  local aba = abaInfo(abaAtual)
  for _, a in ipairs(ABAS) do
    local b = janela.abas:getChildById('aba_' .. a.id)
    if b then
      b:setColor(a.id == abaAtual and '#ffd98a' or (cfg.ligado[a.id] and '#7fd67f' or '#a89a88'))
      b:setOn(a.id == abaAtual)
    end
  end
  janela.titulo:setText(aba.titulo)
  local ligado = cfg.ligado[aba.id]
  janela.ligado:setText(ligado and 'Ligado' or 'Desligado')
  janela.ligado:setColor(ligado and '#7fd67f' or '#ff7a6a')
  local temLista = aba.tipos ~= nil
  janela.adicionar:setVisible(temLista)
  janela.rotacao:setVisible(aba.id == 'combate' or aba.id == 'cura')
  janela.rotacao:setText(aba.id == 'cura' and tr('Montar cura') or tr('Montar rotacao'))
  janela.cabecalho:setVisible(temLista)
  janela.lista:setVisible(temLista)
  janela.listaBarra:setVisible(temLista)
  janela.opcoes:setVisible(not temLista)
  janela.cabecalho.hSoSe:setVisible(aba.soSe and true or false)
  if temLista then
    desenharLista(aba)
  else
    janela.opcoes:destroyChildren()
    if aba.id == 'cavebot' then desenharCavebot() else desenharOutros() end
  end
  janela.rodape.geral:setText(cfg.geral and 'Assistente: ON' or 'Assistente: OFF')
  janela.rodape.geral:setColor(cfg.geral and '#7fd67f' or '#ff7a6a')
  janela.rodape.status:setText(cfg.geral and 'Rodando as abas em verde.' or 'Tudo parado. Clique em ON para ligar.')
end

function fechar()
  if janela then
    janela:destroy()
    janela = nil
  end
  if botao then botao:setOn(false) end
end

local function abrir()
  if janela then fechar() return end
  if not cfg then carregar() end
  janela = g_ui.displayUI('folgaot_assistente')
  for _, a in ipairs(ABAS) do
    local b = g_ui.createWidget('AssistAba', janela.abas)
    b:setId('aba_' .. a.id)
    b:setText(a.nome)
    b.onClick = function() abaAtual = a.id; desenhar() end
  end
  janela.ligado.onClick = function()
    cfg.ligado[abaAtual] = not cfg.ligado[abaAtual]; if abaAtual == 'cavebot' then reiniciarExplorar() end; salvar(); desenhar()
  end
  janela.adicionar.onClick = function() abrirEditor(nil) end
  janela.rotacao.onClick = function()
    local ok, msg = montarRotacao(abaAtual)
    if ok then salvar() end
    desenhar()
    janela.rodape.status:setText(msg)
    janela.rodape.status:setColor(ok and '#7fd67f' or '#ff7a6a')
  end
  janela.rodape.geral.onClick = function() cfg.geral = not cfg.geral; salvar(); desenhar() end
  janela:show()
  janela:raise()
  janela:focus()
  if botao then botao:setOn(true) end
  desenhar()
end
alternar = abrir

local function aoEntrar()
  carregar()
  aplicarLuz()
  scheduleEvent(aplicarLuz, 1500) -- de novo depois que o modulo de opcoes termina de aplicar as dele
  cavebotIndice, cavebotSentido, cavebotFalhas, cavebotUltima = 1, 1, 0, nil
  reiniciarExplorar()
end

local function aoSair()
  fechar()
  cfg = nil
end

function init()
  connect(g_game, {onGameStart = aoEntrar, onGameEnd = aoSair, onTalk = aoFalar})
  if modules.game_mainpanel and modules.game_mainpanel.addToggleButton then
    botao = modules.game_mainpanel.addToggleButton('assistenteButton', tr('Assistente'), '/images/options/button_spells', abrir, false, 99995)
  end
  ciclo = cycleEvent(rodar, 150)
  if g_game.isOnline() then aoEntrar() end
  g_keyboard.bindKeyDown('Ctrl+J', abrir)
end

function terminate()
  disconnect(g_game, {onGameStart = aoEntrar, onGameEnd = aoSair, onTalk = aoFalar})
  if ciclo then removeEvent(ciclo) ciclo = nil end
  g_keyboard.unbindKeyDown('Ctrl+J')
  fechar()
  if botao then botao:destroy() botao = nil end
end
