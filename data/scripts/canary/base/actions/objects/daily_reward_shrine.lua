-- Santuario de recompensa diaria (Store/mapa): abre o Diario do FolgaOt (data/scripts/sistemas/recompensa_diaria.lua)
local dailyRewardShrine = Action()

function dailyRewardShrine.onUse(player, item, fromPosition, itemEx, toPosition)
	if JANELAS_OT and JANELAS_OT[217] and player:isUsingOtClient() then
		enviarJanela(player, 217, "abrir", {})
		JANELAS_OT[217](player, "ver", {})
	elseif COMANDOS_OT and COMANDOS_OT.diario then
		COMANDOS_OT.diario(player, "!diario", "")
	end
	return true
end

dailyRewardShrine:id(25720, 25721, 25722, 25723, 25802, 25803)
dailyRewardShrine:register()
