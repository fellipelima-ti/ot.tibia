-- Metodos de magia do Canary que o TFS 1.5 nao tem.
-- Sons (castSound/impactSound) nao existem no protocolo 8.60; o tipo de magia do Monk e o "pz lock" ficam sem efeito.
for _, metodo in ipairs({"castSound", "impactSound", "monkSpellType", "setPzLocked", "allowOnSelf"}) do
	if not Spell[metodo] then
		Spell[metodo] = function(self)
			return true
		end
	end
end
