#!/usr/bin/env python3
"""
Traz as bibliotecas Lua do Canary (funcoes que os scripts de quests, acoes e sistemas usam) para data/lib/canary/.

Uso:
  python3 tools/importar_libs_canary.py <pasta do canary>

  - data/libs (Canary) -> data/lib/canary/libs (functions, core, tables, systems);
  - data-otservbr-global/lib -> data/lib/canary/otservbr (constantes, libs das quests, tabelas);
  - gera data/lib/canary/carregar.lua, que carrega tudo na ordem do Canary.
O carregador so ACRESCENTA: uma funcao que o TFS 1.5 ja tem (Player.addItem, Game.createItem...) continua a do TFS,
para o motor nao quebrar; o que o TFS nao tem vem do Canary. Cada arquivo carrega protegido (pcall): um erro num
arquivo aparece no log e nao impede os outros.
Nos .lua, o "\\z" (Lua 5.2) e tirado e require(...) vira dofile, porque o TFS usa Lua 5.1 (LuaJIT).
"""
import os
import re
import shutil
import sys

DESTINO = 'data/lib/canary'


def ajustar(texto):
	texto = re.sub(r'\\z\s*', '', texto)
	# require(DATA_DIRECTORY .. ".lib.core.quests") / require("...") -> sem efeito (o quest log do Canary nao e usado aqui)
	texto = re.sub(r'^\s*require\(.*\)\s*$', '-- (require do Canary removido: tools/importar_libs_canary.py)', texto, flags=re.M)
	# dofile(DATA_DIRECTORY .. "/lib/quests/x.lua") -> a copia em data/lib/canary/otservbr
	texto = texto.replace('DATA_DIRECTORY .. "/lib/', '"data/lib/canary/otservbr/')
	return texto


def copiar(origem, destino):
	os.makedirs(os.path.dirname(destino), exist_ok=True)
	open(destino, 'w', encoding='utf-8').write(ajustar(open(origem, encoding='utf-8', errors='replace').read()))


def ordem_load(caminho):
	"""Arquivos citados num load.lua do Canary, na ordem."""
	return re.findall(r'dofile\([^"]*"/[^"]*?([A-Za-z0-9_]+\.lua)"\)', open(caminho, encoding='utf-8').read())


def main():
	if len(sys.argv) < 2:
		print(__doc__)
		sys.exit(1)
	canary = sys.argv[1]
	libs = os.path.join(canary, 'data/libs')
	ob = os.path.join(canary, 'data-otservbr-global/lib')
	for pasta in ('libs', 'otservbr'):
		if os.path.isdir(os.path.join(DESTINO, pasta)):
			shutil.rmtree(os.path.join(DESTINO, pasta))
	lista = []

	def add(origem, rel):
		copiar(origem, os.path.join(DESTINO, rel))
		lista.append(rel)

	for f in ordem_load(os.path.join(libs, 'functions/load.lua')):
		add(os.path.join(libs, 'functions', f), 'libs/functions/' + f)
	add(os.path.join(libs, 'core/global_storage.lua'), 'libs/core/global_storage.lua')
	for f in ordem_load(os.path.join(libs, 'tables/load.lua')):
		add(os.path.join(libs, 'tables', f), 'libs/tables/' + f)
	for f in ordem_load(os.path.join(libs, 'systems/load.lua')):
		add(os.path.join(libs, 'systems', f), 'libs/systems/' + f)
	add(os.path.join(ob, 'core/constants.lua'), 'otservbr/core/constants.lua')
	for f in ordem_load(os.path.join(ob, 'others/load.lua')):
		add(os.path.join(ob, 'others', f), 'otservbr/others/' + f)
	add(os.path.join(ob, 'quests/quest.lua'), 'otservbr/quests/quest.lua')
	for f in sorted(os.listdir(os.path.join(ob, 'quests'))):
		if f.endswith('.lua') and f != 'quest.lua':
			add(os.path.join(ob, 'quests', f), 'otservbr/quests/' + f)
	add(os.path.join(ob, 'tables/teleport_item_destinations.lua'), 'otservbr/tables/teleport_item_destinations.lua')
	for f in ordem_load(os.path.join(ob, 'functions/load.lua')):
		add(os.path.join(ob, 'functions', f), 'otservbr/functions/' + f)

	linhas = ['-- Gerado por tools/importar_libs_canary.py: carrega as bibliotecas do Canary sem trocar o que o TFS ja tem.',
		'CORE_DIRECTORY = CORE_DIRECTORY or "data/lib/canary"',
		'',
		'local CLASSES = {"Game", "Player", "Creature", "Monster", "Npc", "Item", "Container", "Teleport", "Position",',
		'\t"Tile", "Party", "Guild", "Vocation", "Town", "House", "ItemType", "MonsterType", "Combat", "Condition", "Spell",',
		'\t"Action", "MoveEvent", "TalkAction", "CreatureEvent", "GlobalEvent", "Weapon", "Group", "Loot", "MonsterSpell",',
		'\t"string", "table", "math", "os"}',
		'',
		'local function carregar(arquivo)',
		'\tlocal antes = {}',
		'\t-- constantes globais do TFS (numeros e textos registrados pelo motor): o Canary nao pode trocar o valor',
		'\tlocal globais = {}',
		'\tfor k, v in pairs(_G) do',
		'\t\tif type(v) == "number" or type(v) == "string" or type(v) == "function" then globais[k] = v end',
		'\tend',
		'\tfor _, nome in ipairs(CLASSES) do',
		'\t\tlocal t = rawget(_G, nome)',
		'\t\tif type(t) == "table" then',
		'\t\t\tantes[nome] = {}',
		'\t\t\tfor k, v in pairs(t) do antes[nome][k] = v end',
		'\t\tend',
		'\tend',
		'\tlocal f, erro = loadfile(arquivo)',
		'\tlocal ok = f ~= nil',
		'\tif f then ok, erro = pcall(f) end',
		'\tif not ok then print("[Canary lib] " .. arquivo .. ": " .. tostring(erro)) end',
		'\tfor k, v in pairs(globais) do',
		'\t\tif rawget(_G, k) ~= v then rawset(_G, k, v) end',
		'\tend',
		'\t-- o que o TFS ja tinha volta a ser o do TFS',
		'\tfor nome, copia in pairs(antes) do',
		'\t\tlocal t = rawget(_G, nome)',
		'\t\tif type(t) == "table" then',
		'\t\t\tfor k, v in pairs(copia) do',
		'\t\t\t\tif rawget(t, k) ~= v then rawset(t, k, v) end',
		'\t\t\tend',
		'\t\tend',
		'\tend',
		'end',
		'']
	for rel in lista:
		linhas.append('carregar("%s/%s")' % (DESTINO, rel))
	open(os.path.join(DESTINO, 'carregar.lua'), 'w', encoding='utf-8').write('\n'.join(linhas) + '\n')
	print('%d arquivos de biblioteca do Canary em %s (carregar.lua gerado)' % (len(lista), DESTINO))


if __name__ == '__main__':
	main()
