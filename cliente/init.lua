-- this is the first file executed when the application starts
-- we have to load the first modules form here

-- updater
Services = {
    --updater = "http://localhost/api/updater.php", --./updater
    --folgaotAtualizacao = "", -- FolgaOt: atualizacao automatica (o publicar-cliente.sh poe o endereco do site)
    --status = "http://localhost/login.php", --./client_entergame | ./client_topmenu
    --websites = "http://localhost/?subtopic=accountmanagement", --./client_entergame "Forgot password and/or email"
    --createAccount = "http://localhost/clientcreateaccount.php", --./client_entergame -- createAccount.lua
    --getCoinsUrl = "http://localhost/?subtopic=shop&step=terms", --./game_market
    clientAssets = {
        enabled = false, -- FolgaOt: os graficos do Tibia 15.25 vem do cliente/montar-cliente.sh (data/things/1525)
        repository = "dudantas/tibia-client",
        installSounds = true,
        strictManifestSha256 = true,
        allowRawFallbackHashMismatch = false,
        allowMissingPackedRawFallback = true,
        preferArchive = true,
        fallbackToArchiveOnManifestFailure = false,
        installArchiveExtras = true,
        archiveExtraPrefixes = { "bin" },
        installPackagedFiles = true
    }, -- ./client_assets
}

--- Enables or disables the entire server configuration block.
-- Set to `false` to disable all configuration below.
local ENABLE_SERVERS = true

---
-- @module Servers_init
-- Configuration table for all servers used by the system.
--
-- This entire block is conditionally enabled based on ENABLE_SERVERS.
-- When ENABLE_SERVERS == false, everything is ignored/disabled.
--

---
-- Server configuration system for multi-server or multi-world clients.
--
-- This structure allows a single client build to connect to multiple servers
-- without requiring duplicate client folders.
--
-- A server that hosts several worlds, or that provides a separate test environment,
-- can simply define additional entries inside this configuration table.
--
-- Instead of maintaining multiple client installations (one per world/server),
-- the client can switch between servers by selecting the desired configuration entry.
-- This simplifies testing, avoids redundant directories, and centralizes connection settings.
--
-- The ENABLE_SERVERS flag allows the entire configuration block to be enabled or disabled
-- without deleting or commenting out individual entries.
--

Servers_init = {}

if ENABLE_SERVERS then

    ---
    -- List of servers and their configuration parameters.
    -- Each entry defines port, protocol, and authentication options.
    -- @table Servers_init
    --
    Servers_init = {
        -- FolgaOt: o cliente/montar-cliente.sh troca 127.0.0.1 pelo IP do servidor
        ["127.0.0.1"] = {
            port = 7171,
            protocol = 860,
            httpLogin = false
        }
    }
end

g_app.setName("FolgaOt");
g_app.setCompactName("otclient");
g_app.setOrganizationName("otcr");

g_app.hasUpdater = function()
    return (Services.updater and Services.updater ~= "" and g_modules.getModule("updater"))
end

-- setup logger
g_logger.setLogFile(g_resources.getWorkDir() .. g_app.getCompactName() .. '.log')
g_logger.info("Operating system: " .. g_platform.getOSName())

-- print first terminal message
g_logger.info(g_app.getName() .. ' ' .. g_app.getVersion() .. ' rev ' .. g_app.getBuildRevision() .. ' (' ..
    g_app.getBuildCommit() .. ') built on ' .. g_app.getBuildDate() .. ' for arch ' ..
    g_app.getBuildArch())

-- setup lua debugger
if os.getenv("LOCAL_LUA_DEBUGGER_VSCODE") == "1" then
    require("lldebugger").start()
    g_logger.debug("Started LUA debugger.")
else
    g_logger.debug("LUA debugger not started (not launched with VSCode local-lua).")
end

-- add data directory to the search path
if not g_resources.addSearchPath(g_resources.getWorkDir() .. 'data', true) then
    g_logger.fatal('Unable to add data directory to the search path.')
end

-- add modules directory to the search path
if not g_resources.addSearchPath(g_resources.getWorkDir() .. 'modules', true) then
    g_logger.fatal('Unable to add modules directory to the search path.')
end

g_html.addGlobalStyle('/data/styles/html.css')
g_html.addGlobalStyle('/data/styles/custom.css')

-- try to add mods path too
g_resources.addSearchPath(g_resources.getWorkDir() .. 'mods', true)

-- setup directory for saving configurations
g_resources.setupUserWriteDir(('%s/'):format(g_app.getCompactName()))

-- search all packages
g_resources.searchAndAddPackages('/', '.otpkg', true)

-- load settings
g_configs.loadSettings('/config.otml')

-- FolgaOt: portugues como idioma padrao (sem a tela de escolher idioma na primeira vez)
do
    local cfg = g_configs.getSettings()
    if cfg and (cfg:getValue('locale') == nil or cfg:getValue('locale') == '') then
        cfg:setValue('locale', 'pt')
    end
end

g_modules.discoverModules()

-- libraries modules 0-99
g_modules.autoLoadModules(99)
g_modules.ensureModuleLoaded('corelib')
g_modules.ensureModuleLoaded('gamelib')
g_modules.ensureModuleLoaded('modulelib')
g_modules.ensureModuleLoaded("startup")

g_modules.autoLoadModules(999)
g_modules.ensureModuleLoaded('game_shaders') -- pre load

local function loadModules()
    -- client modules 100-499
    g_modules.autoLoadModules(499)
    g_modules.ensureModuleLoaded('client')

    -- game modules 500-999
    g_modules.autoLoadModules(999)
    g_modules.ensureModuleLoaded('game_interface')

    -- mods 1000-9999
    g_modules.autoLoadModules(9999)
    g_modules.ensureModuleLoaded('client_mods')

    local script = '/' .. g_app.getCompactName() .. 'rc.lua'

    if g_resources.fileExists(script) then
        dofile(script)
    end

    -- uncomment the line below so that modules are reloaded when modified. (Note: Use only mod dev)
    -- g_modules.enableAutoReload()
end

-- FolgaOt: abertura com o logo e atualizacao automatica.
-- Os modulos carregam aqui mesmo, antes do cliente comecar a desenhar (carregar depois, com o desenho rodando,
-- corrompe a interface deste OTClient). A abertura nasce por cima de tudo ja no primeiro quadro e some devagar
-- (o efeito muda o alfa das cores; setOpacity em sequencia tambem corrompe o desenho).
-- Atualizacao (Services.folgaotAtualizacao, posto pelo publicar-cliente.sh): enquanto o logo aparece o cliente pergunta
-- ao site quais arquivos mudaram; se houver, o logo fica com o progresso, baixa so esses arquivos e o cliente reinicia
-- sozinho (os arquivos novos carregam no comeco). Se o site nao responder, o cliente abre normalmente.
loadModules()

local abertura, aberturaLogo, aberturaTexto, aberturaEmblema
local aberturaInicio = g_clock.millis()
local aberturaAtualizando = false
local aberturaPodeSumir = false

local function aberturaAlfa(alfa)
    if not abertura then
        return
    end
    abertura:setBackgroundColor(string.format('#0b0204%02x', math.floor(alfa * 255)))
    aberturaLogo:setImageColor(string.format('#ffffff%02x', math.floor(alfa * 255)))
    if aberturaEmblema then
        aberturaEmblema:setImageColor(string.format('#ffffff%02x', math.floor(alfa * 255)))
    end
    aberturaTexto:setColor(string.format('#e8d7b0%02x', math.floor(alfa * 255)))
end

local function aberturaSumir()
    if not abertura or aberturaAtualizando then
        return
    end
    local passo = 0
    local function sumir()
        passo = passo + 1
        if not abertura or aberturaAtualizando then
            aberturaAlfa(1)
            return
        end
        if passo >= 15 then
            abertura:destroy()
            abertura, aberturaLogo, aberturaTexto, aberturaEmblema = nil, nil, nil, nil
            return
        end
        aberturaAlfa(1 - passo / 15)
        scheduleEvent(sumir, 40)
    end
    sumir()
end

pcall(function()
    local root = g_ui.getRootWidget()
    abertura = g_ui.createWidget('UIWidget', root)
    abertura:fill('parent')
    aberturaLogo = g_ui.createWidget('UIWidget', abertura)
    -- tamanhos pela tela: no celular (tela deitada e baixa) o logo e o emblema tem que caber na altura
    local larguraTela, alturaTela = root:getWidth(), root:getHeight()
    if larguraTela <= 0 or alturaTela <= 0 then
        local tam = g_window.getSize()
        larguraTela, alturaTela = tam.width, tam.height
    end
    local largura = math.min(900, math.floor(larguraTela * 0.7), math.floor(alturaTela * 0.32 * 900 / 303))
    local emblema = math.max(32, math.min(96, math.floor(alturaTela * 0.14)))
    aberturaLogo:setSize({width = largura, height = math.floor(largura * 303 / 900)})
    aberturaLogo:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    aberturaLogo:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    aberturaLogo:setImageSource('/images/folgaot_logo')
    aberturaTexto = g_ui.createWidget('UILabel', abertura)
    aberturaTexto:setTextAlign(AlignCenter)
    aberturaTexto:setHeight(20)
    aberturaTexto:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    aberturaTexto:addAnchor(AnchorRight, 'parent', AnchorRight)
    aberturaTexto:addAnchor(AnchorTop, 'prev', AnchorBottom)
    aberturaTexto:setMarginTop(16)
    aberturaTexto:setText('Carregando...')
    -- emblema do FolgaOt girando enquanto o cliente abre
    aberturaEmblema = g_ui.createWidget('UIWidget', abertura)
    aberturaEmblema:setSize({width = emblema, height = emblema})
    aberturaEmblema:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    aberturaEmblema:addAnchor(AnchorTop, 'prev', AnchorBottom)
    aberturaEmblema:setMarginTop(math.min(18, math.floor(alturaTela * 0.03)))
    aberturaEmblema:setImageSource('/images/folgaot_emblema')
    local angulo = 0
    local function girar()
        if aberturaEmblema then
            angulo = (angulo + 6) % 360
            aberturaEmblema:setRotation(angulo)
            scheduleEvent(girar, 30)
        end
    end
    girar()
    aberturaAlfa(1)
    abertura:raise()
    -- janelas que aparecem depois (login) sobem sozinhas: o logo volta para cima enquanto estiver na tela
    local function manterEmCima()
        if abertura then
            abertura:raise()
            scheduleEvent(manterEmCima, 50)
        end
    end
    manterEmCima()
end)

local function atualizacaoTexto(t)
    if aberturaTexto then
        aberturaTexto:setText(t)
    end
end

local function atualizacaoFim()
    aberturaAtualizando = false
    if aberturaPodeSumir then
        aberturaSumir()
    end
end

folgaotBaixando = false

local function atualizacaoErro(msg)
    g_logger.warning('[FolgaOt] atualizacao automatica: ' .. tostring(msg))
    atualizacaoFim()
end

-- celular (Android): o app em si (APK) nao se atualiza por aqui; o site diz a versao mais nova do APK e, se a deste
-- celular for outra, aparece um aviso com o link (copiado: o Android nao abre link a partir do jogo)
function folgaotCelular()
    return g_app.getOs() == 'android' or tostring(g_window.getPlatformType()):find('ANDROID') ~= nil
end

local function avisarAppNovo(apk)
    if not folgaotCelular() or type(apk) ~= 'table' or type(apk.version) ~= 'string' or apk.version == '' then
        return
    end
    local minha = g_resources.fileExists('/folgaot-apk.txt') and g_resources.readFileContents('/folgaot-apk.txt'):gsub('%s+', '') or ''
    if minha == apk.version then
        return
    end
    local link = type(apk.page) == 'string' and apk.page or (type(apk.url) == 'string' and apk.url or '')
    local function mostrar()
        if aberturaAtualizando or abertura then
            return scheduleEvent(mostrar, 1000)
        end
        pcall(function() g_window.setClipboardText(link) end)
        pcall(displayInfoBox, 'Nova versao do FolgaOt',
            'Saiu uma versao nova do app FolgaOt para celular.\n\nBaixe em: ' .. link ..
            '\n(o link ja foi copiado: cole no navegador)\n\nDesinstale este app antes de instalar o novo.')
    end
    scheduleEvent(mostrar, 2000)
end

local function atualizar(dados)
    if type(dados) == 'table' then
        pcall(avisarAppNovo, dados.apk)
    end
    if type(dados) ~= 'table' or type(dados.files) ~= 'table' or type(dados.url) ~= 'string' then
        return atualizacaoErro(type(dados) == 'table' and dados.error or 'resposta invalida')
    end
    local lista = {}
    for arquivo in pairs(dados.files) do
        lista[#lista + 1] = arquivo
    end
    local locais = #lista > 0 and g_resources.filesChecksums(lista) or {}
    local baixar, nomes = {}, {}
    for arquivo, crc in pairs(dados.files) do
        if locais[arquivo] ~= crc then
            baixar[#baixar + 1] = {arquivo, crc}
            nomes[#nomes + 1] = arquivo
        end
    end
    local binario
    if type(dados.binary) == 'table' and type(dados.binary.file) == 'string' and type(dados.binary.checksum) == 'string' then
        local meu = g_resources.selfChecksum()
        if meu ~= '' and meu ~= dados.binary.checksum then
            binario = dados.binary.file
            baixar[#baixar + 1] = {binario, dados.binary.checksum}
        end
    end
    if #baixar == 0 then
        return atualizacaoFim()
    end
    aberturaAtualizando = true
    aberturaAlfa(1)
    if abertura then
        abertura:raise()
    end
    folgaotBaixando = true
    local base = dados.url:gsub('/+$', '')
    local function baixarArquivo(i, tentativas)
        local item = baixar[i]
        if not item then
            if folgaotCelular() then
                -- no celular o app nao se reinicia sozinho (o Android nao deixa): grava e pede para abrir de novo
                atualizacaoTexto('Atualizacao instalada! O FolgaOt vai fechar: abra de novo para jogar.')
                scheduleEvent(function()
                    if #nomes > 0 then
                        g_resources.updateFiles(nomes)
                    end
                    scheduleEvent(function() g_app.exit() end, 5000)
                end, 300)
                return
            end
            atualizacaoTexto('Atualizacao baixada. Reiniciando o cliente...')
            scheduleEvent(function()
                if #nomes > 0 then
                    g_resources.updateFiles(nomes)
                end
                if binario then
                    g_resources.updateExecutable(binario)
                end
                g_app.restart()
            end, 300)
            return
        end
        atualizacaoTexto(string.format('Atualizando o cliente: arquivo %d de %d', i, #baixar))
        HTTP.download(base .. '/' .. item[1]:gsub('^/+', ''), item[1], function(arquivo, crc, err)
            if not err and crc ~= item[2] then
                err = 'crc diferente em ' .. item[1]
            end
            if err then
                if tentativas >= 3 then
                    atualizacaoTexto('')
                    return atualizacaoErro(err)
                end
                return scheduleEvent(function() baixarArquivo(i, tentativas + 1) end, 500)
            end
            baixarArquivo(i + 1, 0)
        end)
    end
    baixarArquivo(1, 0)
end

if Services.folgaotAtualizacao and Services.folgaotAtualizacao ~= '' and HTTP and g_http then
    -- o OTClient espera so 2 s para conectar (HTTP.timeout): pouco para internet lenta
    HTTP.timeout = math.max(tonumber(HTTP.timeout) or 2, 15)
    aberturaAtualizando = true
    local respondeu = false
    pcall(function()
        HTTP.postJSON(Services.folgaotAtualizacao, {
            version = g_app.getBuildRevision(),
            build = g_app.getVersion(),
            os = g_app.getOs(),
            platform = g_window.getPlatformType()
        }, function(dados, err)
            if respondeu then
                return
            end
            respondeu = true
            if err then
                return atualizacaoErro(err)
            end
            -- qualquer erro aqui nao pode prender o logo na tela: registra e abre o cliente
            local ok, erro = pcall(atualizar, dados)
            if not ok then
                atualizacaoErro(erro)
            end
        end)
    end)
    -- trava de seguranca: se em 2 minutos nao comecou a baixar nada, abre o cliente assim mesmo
    scheduleEvent(function()
        if aberturaAtualizando and not folgaotBaixando then
            atualizacaoErro('a verificacao da atualizacao nao terminou')
        end
    end, 120000)
    -- o site nao respondeu em 50 s (o logo fica 58 s): abre o cliente assim mesmo
    scheduleEvent(function()
        if not respondeu then
            respondeu = true
            atualizacaoErro('o site nao respondeu')
        end
    end, 50000)
end

-- o logo fica girando ABERTURA_MS (58 s) e so some depois disso, com os graficos carregados
local ABERTURA_MS = 58000
local function aberturaConferir()
    local tempo = g_clock.millis() - aberturaInicio
    local carregado = modules.game_things and modules.game_things.isLoaded and modules.game_things.isLoaded()
    if (tempo >= ABERTURA_MS and carregado) or tempo >= ABERTURA_MS + 15000 then
        aberturaPodeSumir = true
        aberturaSumir()
        return
    end
    scheduleEvent(aberturaConferir, 200)
end
scheduleEvent(aberturaConferir, 200)
