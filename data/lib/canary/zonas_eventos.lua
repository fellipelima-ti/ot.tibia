-- Depois das libs do Canary: os ZoneEvent (data/lib/canary/libs/systems/zones.lua) ficam guardados em ZONAS_EVENTOS
-- (data/lib/canary/compat_canary.lua) em vez de virarem EventCallbacks do Canary, que o TFS 1.5 nao tem.
-- Quem dispara entrar/sair e data/scripts/sistemas/zonas.lua.
if ZoneEvent and registrarEventoZona then
	function ZoneEvent:register()
		return registrarEventoZona(self)
	end
end
