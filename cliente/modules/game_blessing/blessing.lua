BlessingController = Controller:new()

-- FolgaOt: o servidor e 8.60; a janela funciona pela ponte do mod folgaot_janelas (opcode 221)
local function folgaot()
    return modules.folgaot_janelas and modules.folgaot_janelas.ativo
end

local BLESSINGS_LIST = {
    { flag = Blessings.Adventurer,         name = "Adventurer's Blessing" },
    { flag = Blessings.TwistOfFate,        name = "Twist of Fate"         },
    { flag = Blessings.WisdomOfSolitude,   name = "Wisdom of Solitude"    },
    { flag = Blessings.SparkOfPhoenix,     name = "Spark of the Phoenix"  },
    { flag = Blessings.FireOfSuns,         name = "Fire of the Suns"      },
    { flag = Blessings.SpiritualShielding, name = "Spiritual Shielding"   },
    { flag = Blessings.EmbraceOfTibia,     name = "Embrace of Tibia"      },
    { flag = Blessings.HeartOfMountain,    name = "Heart of the Mountain" },
    { flag = Blessings.BloodOfMountain,    name = "Blood of the Mountain" },
}

local GLOWSTATE ={
    Disabled = 1,
    Normal = 2,
    Green = 3
}

local VISUAL_STATE_IMAGES = {
    [GLOWSTATE.Disabled] = '/images/inventory/button_blessings_grey',
    [GLOWSTATE.Normal] = '/images/inventory/button_blessings_gold',
    [GLOWSTATE.Green] = '/images/inventory/button_blessings_green',
}

function BlessingController:onInit()
    BlessingController:registerEvents(LocalPlayer, {
        onBlessingsChange = onBlessingsChange
    })
end

function BlessingController:onTerminate()
    -- BlessingController:findWidget("#blessingsWindow"):destroy()
end

function BlessingController:onGameStart()
    if g_game.getClientVersion() >= 1000 or folgaot() then
        BlessingController:registerEvents(g_game, {
            onUpdateBlessDialog = onUpdateBlessDialog
        })
    else
        BlessingController:scheduleEvent(function()
            g_modules.getModule("game_blessing"):unload()
        end, 100, "unloadModule")
    end
end

function BlessingController:onGameEnd()
    hide()
end

function BlessingController:close()
    hide()
end

function BlessingController:showHistory()
    local ui = BlessingController.ui
    if ui.historyPanel:isVisible() then
        BlessingController.historyButtonText = "History"
        setBlessingView()
    else
        BlessingController.historyButtonText = "Back"
        setHistoryView()
    end
end

function setHistoryView()
    local ui = BlessingController.ui
    ui.blessingsRecordPanel:hide()
    ui.promotionPanel:hide()
    ui.deathPenaltyPanel:hide()
    ui.historyPanel:show()
end

function setBlessingView()
    local ui = BlessingController.ui
    ui.blessingsRecordPanel:show()
    ui.promotionPanel:show()
    ui.deathPenaltyPanel:show()
    ui.historyPanel:hide()
end

function show()
    BlessingController.historyButtonText = "History"
    g_ui.importStyle("style.otui")
    BlessingController:loadHtml('blessing.html')
    g_game.requestBless()
    BlessingController.ui:show()
    BlessingController.ui:raise()
    BlessingController.ui:focus()
    setBlessingView()
end

function hide()
    if BlessingController.ui then
        BlessingController:unloadHtml()
    end
end

function toggle()
    if BlessingController.ui and BlessingController.ui:isVisible() then
        hide()
    else
        show()
    end
end

function onUpdateBlessDialog(data)
    local ui = BlessingController.ui
    ui.blessingsRecordPanel:destroyChildren()
    for i, entry in ipairs(data.blesses) do
        local label = g_ui.createWidget("blessingTEST", ui.blessingsRecordPanel)
        local totalCount = entry.playerBlessCount + entry.store
        label.text:setText(entry.playerBlessCount .. " (" .. entry.store .. ")")
        label.enabled:setImageSource(totalCount >= 1 and ("images/" .. i .. "_on") or ("images/" .. i))
    end
    local promotionText = (data.promotion ~= 0) and
                              "Seu personagem e promovido: a perda de experiencia ja cai {30%, #f75f5f}." or
                              "Seu personagem ainda nao e promovido: a promocao reduz a perda de experiencia em {30%, #f75f5f}."
    ui.promotionPanel.promotionStatusLabel:setColoredText(promotionText)
    ui.deathPenaltyPanel.fightRulesLabel:setColoredText(
        "- Na proxima morte em PvP voce perde {" .. data.pvpMinXpLoss .. "%, #f75f5f} a menos de experiencia e skills\n(o Twist of Fate guarda as outras bencaos).")
    ui.deathPenaltyPanel.expLossLabel:setColoredText("- Na proxima morte para monstros voce perde {" .. data.pveExpLoss ..
                                                         "%, #f75f5f} a menos de experiencia e skills.")
    ui.deathPenaltyPanel.containerLossLabel:setColoredText("- Chance de perder a mochila na proxima morte: {" .. data.equipPvpLoss ..
                                                               "%, #f75f5f}.")
    ui.deathPenaltyPanel.equipmentLossLabel:setColoredText("- Chance de perder cada item equipado na proxima morte: {" .. data.equipPveLoss ..
                                                               "%, #f75f5f}.")
    ui.historyPanel.historyScrollArea:destroyChildren()
    local headerRow = g_ui.createWidget("historyData", ui.historyPanel.historyScrollArea)
    headerRow:setBackgroundColor("#363636")
    headerRow:setBorderColor("#00000077")
    headerRow:setBorderWidth(1)
    headerRow.rank:setText("Data")
    headerRow.name:setText("Evento")
    headerRow.rank:setColor("#c0c0c0")
    headerRow.name:setColor("#c0c0c0")
    for index, entry in ipairs(data.logs) do
        local row = g_ui.createWidget("historyData", ui.historyPanel.historyScrollArea)
        local date = os.date("%Y-%m-%d, %H:%M:%S", entry.timestamp)
        row:setBackgroundColor(index % 2 == 0 and "#ffffff12" or "#00000012")
        row.rank:setText(date)
        row.name:setText(entry.historyMessage)
    end
end

function BlessingController:onClickSendStore()
    if folgaot() then
        -- FolgaOt: as bencaos sao vendidas na Store do FolgaOt (modules/game_shop)
        if modules.game_shop and modules.game_shop.toggle then modules.game_shop.toggle() end
        return
    end
    modules.game_store.toggle()
    g_game.sendRequestStorePremiumBoost()
end

function onBlessingsChange(player, blessings, oldBlessings, blessVisualState)
    local hasAdventurerBlessing = Bit.hasBit(blessings, Blessings.Adventurer)
    if hasAdventurerBlessing ~= Bit.hasBit(oldBlessings, Blessings.Adventurer) then
        modules.game_inventory.toggleAdventurerStyle(hasAdventurerBlessing)
    end
    local blessedButton = modules.game_inventory.getButtonBlessings()
    if not blessedButton then
        return
    end
    if blessings == Blessings.None then
        blessedButton:setTooltip('You are currently not protected by any blessing.')
    else
        local lines = {'You are protected by the following blessings:'}
        for _, blessing in ipairs(BLESSINGS_LIST) do
            if Bit.hasBit(blessings, blessing.flag) then
                lines[#lines + 1] = '- ' .. blessing.name
            end
        end
        blessedButton:setTooltip(table.concat(lines, '\n'))
    end
    local image = VISUAL_STATE_IMAGES[blessVisualState]
    if image then
        blessedButton:setImageSource(image)
    end
end
