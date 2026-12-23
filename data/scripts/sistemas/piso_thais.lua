--[[
	FolgaOt - piso proprio das ruas de Thais
	Ao ligar o servidor, troca o calcamento de pedra (cobbled pavement, 870) das ruas de Thais pelo piso do FolgaOt
	(item 479, que o mapa nao usa em nenhum outro lugar). O desenho novo vem no cliente FolgaOt
	(cliente/folgaot_sprites/piso_thais_1..16.png, grade 4x4, aplicado pelo montar-cliente.sh com tools/ajustar_appearances.py).
	O arquivo do mapa nao muda: para voltar ao piso antigo, basta apagar este script.
]]

local PISO_THAIS = {
	de = 870,           -- cobbled pavement
	para = 479,         -- piso do FolgaOt
	area = {de = Position(32300, 32160, 7), ate = Position(32440, 32300, 7)},
}

local evento = GlobalEvent("FolgaOtPisoThais")
function evento.onStartup()
	local trocados = 0
	local a = PISO_THAIS.area
	for z = a.de.z, a.ate.z do
		for y = a.de.y, a.ate.y do
			for x = a.de.x, a.ate.x do
				local tile = Tile(Position(x, y, z))
				local chao = tile and tile:getGround()
				if chao and chao:getId() == PISO_THAIS.de then
					chao:transform(PISO_THAIS.para)
					trocados = trocados + 1
				end
			end
		end
	end
	print(string.format(">> Piso de Thais: %d pisos trocados.", trocados))
	return true
end
evento:register()
