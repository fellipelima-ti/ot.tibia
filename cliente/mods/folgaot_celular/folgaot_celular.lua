-- FolgaOt - tela do jogo no celular
--
-- No celular o OTClient estica o mapa na tela toda. O servidor 8.60 manda so 18 colunas de mapa e, numa tela larga,
-- o que sobra nas laterais e pintado de "mar" (azul). Aqui o mapa fica na proporcao classica 15x11, centralizado e na
-- altura toda; as sobras viram faixas pretas, onde ficam o joystick e o inventario. O chat comeca mais baixo para nao
-- cobrir metade do mapa (o jogador ainda pode puxar a borda para aumentar).

local aplicado = false

local function celular()
    return g_platform and g_platform.isMobile and g_platform.isMobile()
end

local function ajustar()
    local gi = modules.game_interface
    if not celular() or not gi or not gi.getMapPanel or not g_game.isOnline() then
        return
    end
    local mapa = gi.getMapPanel()
    if not mapa then
        return
    end
    mapa:setKeepAspectRatio(true)
    mapa:setVisibleDimension({width = 15, height = 11})
    mapa:setBackgroundColor('#000000')

    -- chat: no maximo 28% da altura da tela, so na primeira vez (depois respeita o que o jogador ajustar)
    if not aplicado then
        aplicado = true
        local chat = gi.getBottomPanel and gi.getBottomPanel()
        local root = g_ui.getRootWidget()
        if chat and root then
            local maximo = math.floor(root:getHeight() * 0.28)
            if chat:getHeight() > maximo and maximo >= 90 then
                chat:setHeight(maximo)
            end
        end
    end
end

local function ajustarDepois()
    -- o game_interface monta o modo de tela depois do onGameStart: ajusta em seguida e mais uma vez por garantia
    scheduleEvent(ajustar, 300)
    scheduleEvent(ajustar, 1500)
end

local function fimDeJogo()
    aplicado = false
end

function init()
    if not celular() then
        return
    end
    connect(g_game, {onGameStart = ajustarDepois, onGameEnd = fimDeJogo})
    connect(g_window, {onResize = ajustarDepois})
    if g_game.isOnline() then
        ajustarDepois()
    end
end

function terminate()
    if not celular() then
        return
    end
    disconnect(g_game, {onGameStart = ajustarDepois, onGameEnd = fimDeJogo})
    disconnect(g_window, {onResize = ajustarDepois})
end
