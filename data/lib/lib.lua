-- Core API functions implemented in Lua
dofile('data/lib/core/core.lua')

-- json (janelas do cliente, opcodes estendidos)
dofile('data/lib/json.lua')

-- Compatibility library for our old Lua API
dofile('data/lib/compat/compat.lua')

-- Debugging helper function for Lua developers
dofile('data/lib/debugging/dump.lua')
dofile('data/lib/debugging/lua_version.lua')

-- Canary: storages (Storage.*) e nomes que os scripts do Canary usam
dofile('data/lib/canary/storages.lua')
dofile('data/lib/canary/compat_canary.lua')
dofile('data/lib/canary/carregar.lua')
dofile('data/lib/canary/startup/carregar.lua')
dofile('data/lib/canary/zonas_eventos.lua')
