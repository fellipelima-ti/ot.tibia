-- Dispara os GlobalEvent do Canary que o TFS nao tem (ver EVENTOS_GLOBAIS_CANARY em compat_canary.lua):
-- onPeriodChange(periodo, luz) quando o relogio do Tibia passa de dia/nascer/por do sol/noite.
local periodoAtual

local function executar(lista, ...)
	for _, fn in ipairs(lista) do
		local ok, erro = pcall(fn, ...)
		if not ok then
			print("[Eventos Canary] " .. tostring(erro))
		end
	end
end

function executarEventosSaveCanary()
	executar(EVENTOS_GLOBAIS_CANARY.onSave)
end

local periodo = GlobalEvent("CanaryPeriodChange")

function periodo.onThink(interval)
	local agora = periodoDoDiaCanary()
	if periodoAtual and agora ~= periodoAtual then
		local nivel, cor = getWorldLight()
		executar(EVENTOS_GLOBAIS_CANARY.onPeriodChange, agora, {level = nivel, color = cor})
	end
	periodoAtual = agora
	return true
end

periodo:interval(5000)
periodo:register()
