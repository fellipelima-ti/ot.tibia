--[[
	Dispara os eventos das zonas do Canary (ZoneEvent: afterEnter, afterLeave) a cada meio segundo: compara quem esta
	em cada zona agora com quem estava antes. As zonas e os eventos ficam em data/lib/canary/compat_canary.lua.
	Os bosses e encontros do Canary (Feaster of Souls, Primal Ordeal, Soul War, Soul Pit...) comecam e terminam assim.
]]

local antes = {} -- nome da zona -> {id da criatura = true}

local function chamar(f, zona, criatura)
	local ok, erro = pcall(f, zona, criatura)
	if not ok then
		print("[zonas] " .. zona:getName() .. ": " .. tostring(erro))
	end
end

local relogio = GlobalEvent("SistemaZonasEventos")
function relogio.onThink(interval)
	-- agrupa os eventos por zona: cada zona e conferida uma vez so
	local porZona = {}
	for _, ev in ipairs(ZONAS_EVENTOS or {}) do
		local nome = ev.zone:getName()
		porZona[nome] = porZona[nome] or {zona = ev.zone, eventos = {}}
		table.insert(porZona[nome].eventos, ev)
	end
	for nome, z in pairs(porZona) do
		local agora = {}
		for _, cr in ipairs(z.zona:getCreatures()) do
			agora[cr:getId()] = true
		end
		local velhos = antes[nome] or {}
		for id in pairs(agora) do
			if not velhos[id] then
				local cr = Creature(id)
				for _, ev in ipairs(z.eventos) do
					if cr and ev.afterEnter then chamar(ev.afterEnter, z.zona, cr) end
				end
			end
		end
		for id in pairs(velhos) do
			if not agora[id] then
				local cr = Creature(id)
				for _, ev in ipairs(z.eventos) do
					if cr and ev.afterLeave then chamar(ev.afterLeave, z.zona, cr) end
				end
			end
		end
		antes[nome] = agora
	end
	return true
end
relogio:interval(500)
relogio:register()
