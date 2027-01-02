-- FolgaOt - relatorio de erros automatico
--
-- Pega os erros do log do OTClient (erros de Lua, "attempt to index", arquivos que faltam...) e manda em lote para
-- o site (relatar_erro.php), no maximo 1 envio por minuto e 20 erros diferentes por envio. Erros repetidos viram
-- um so, com o contador. A equipe ve tudo no site, pagina "erros". Nao manda senha, conversa nem nada do jogador:
-- so o texto do erro, a plataforma, a versao do cliente e o nome do personagem logado.
-- O log do OTClient tem um unico "ouvinte" (o terminal usa): aqui ele e repassado ao terminal, que continua igual.

local CORES = {[1] = 'pink', [2] = 'white', [3] = 'yellow', [4] = 'red', [5] = 'red'}
local pendentes = {}          -- texto -> vezes
local ordem = {}
local evento = nil
local travado = false
local enviados = 0
local ultimoEnvio = 0

local function urlDoSite()
  local u = Services and Services.folgaotAtualizacao
  if type(u) ~= 'string' or u == '' then return nil end
  return (u:gsub('atualizar_cliente%.php.*$', 'relatar_erro.php'))
end

local function interessa(nivel, msg)
  if nivel >= 4 then return true end
  -- avisos que costumam ser erro de verdade de Lua
  if nivel == 3 and (msg:find('attempt to', 1, true) or msg:find('stack traceback', 1, true) or msg:find('Lua', 1, true)) then
    return true
  end
  return false
end

local function enviar()
  evento = nil
  if #ordem == 0 then return end
  local url = urlDoSite()
  if not url or not HTTP or not HTTP.postJSON then
    pendentes, ordem = {}, {}
    return
  end
  local lote = {}
  for i = 1, math.min(20, #ordem) do
    local msg = ordem[i]
    lote[#lote + 1] = {mensagem = msg, vezes = pendentes[msg] or 1}
    pendentes[msg] = nil
  end
  local resto = {}
  for i = 21, #ordem do resto[#resto + 1] = ordem[i] end
  ordem = resto
  ultimoEnvio = g_clock.seconds()
  enviados = enviados + 1
  local jogador = g_game.isOnline() and g_game.getCharacterName() or ''
  travado = true
  pcall(HTTP.postJSON, url, {
    plataforma = tostring(g_window.getPlatformType()),
    versao = (g_resources.fileExists('/folgaot-apk.txt') and ('apk ' .. g_resources.readFileContents('/folgaot-apk.txt'):gsub('%s+', '')) or '') ..
      ' ' .. tostring(g_app.getVersion()),
    personagem = jogador,
    erros = lote,
  }, function() end)
  travado = false
  if #ordem > 0 then
    evento = scheduleEvent(enviar, 60000)
  end
end

local function anotar(nivel, msg)
  if travado or type(msg) ~= 'string' or not interessa(nivel, msg) then return end
  -- nao relata erro do proprio envio (evita laco) nem depois de muitos envios na mesma sessao
  if msg:find('relatar_erro', 1, true) or enviados >= 30 then return end
  msg = msg:sub(1, 2000)
  if pendentes[msg] then
    pendentes[msg] = pendentes[msg] + 1
  else
    if #ordem >= 100 then return end
    pendentes[msg] = 1
    ordem[#ordem + 1] = msg
  end
  if not evento then
    -- espera juntar (e nunca mais que 1 envio por minuto)
    local espera = math.max(10, 60 - (g_clock.seconds() - ultimoEnvio)) * 1000
    evento = scheduleEvent(enviar, espera)
  end
end

local function aoLogar(nivel, msg, quando)
  local term = modules.client_terminal
  if term and term.addLine then
    pcall(term.addLine, msg, CORES[nivel] or 'white')
  end
  pcall(anotar, nivel, msg)
end

local function ligar()
  g_logger.setOnLog(aoLogar)
end

function init()
  -- o terminal liga o dele ao carregar; liga o nosso depois (ele repassa ao terminal)
  scheduleEvent(ligar, 500)
  connect(g_game, {onGameStart = ligar})
end

function terminate()
  disconnect(g_game, {onGameStart = ligar})
  if evento then removeEvent(evento) end
  g_logger.setOnLog(nil)
end
