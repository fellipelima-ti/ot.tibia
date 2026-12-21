#!/usr/bin/env python3
"""
Traz os NPCs do Canary (opentibiabr) para o TFS 1.5.

Uso:
  python3 tools/importar_npcs_canary.py <pasta do canary>

O que faz:
  - copia a biblioteca de NPC do Canary (data/npclib) para data/npc/lib/canary/;
  - copia os storages do Canary (Storage.*) para data/lib/canary/storages.lua: os NPCs, as quests e os monstros
    usam os mesmos numeros do Canary, entao nada precisa ser traduzido;
  - para cada NPC (data-otservbr-global/npc/*.lua) grava data/npc/<Nome>.xml e data/npc/scripts/canary/<arquivo>.lua,
    que roda o script do Canary pela camada data/npc/lib/canary_compat.lua.
Os ids de item ja sao os mesmos do servidor (id do servidor = id do cliente), entao a loja e os scripts passam direto.
Nos .lua, o "\\z" (continuacao de texto do Lua 5.2) e tirado, porque o TFS usa Lua 5.1 (LuaJIT).
"""
import os
import re
import shutil
import sys

PULAR = set()  # NPCs que dependem de algo que ainda nao existe aqui


def sem_z(texto):
	return re.sub(r'\\z\s*', '', texto)


def copiar_lua(origem, destino):
	t = open(origem, encoding='utf-8', errors='replace').read()
	os.makedirs(os.path.dirname(destino), exist_ok=True)
	open(destino, 'w', encoding='utf-8').write(sem_z(t))


def main():
	if len(sys.argv) < 2:
		print(__doc__)
		sys.exit(1)
	canary = sys.argv[1]
	# biblioteca de NPC
	lib = os.path.join(canary, 'data/npclib')
	copiar_lua(os.path.join(lib, 'npc.lua'), 'data/npc/lib/canary/npc.lua')
	for f in ('npc_handler', 'keyword_handler', 'modules', 'custom_modules', 'bank_system'):
		copiar_lua(os.path.join(lib, 'npc_system', f + '.lua'), 'data/npc/lib/canary/%s.lua' % f)
	# funcoes que um NPC carrega com dofile
	copiar_lua(os.path.join(canary, 'data-otservbr-global/npc/alesar_functions.lua'), 'data/npc/alesar_functions.lua')
	# storages
	copiar_lua(os.path.join(canary, 'data-otservbr-global/lib/core/storages.lua'), 'data/lib/canary/storages.lua')

	base = os.path.join(canary, 'data-otservbr-global/npc')
	pasta = 'data/npc/scripts/canary'
	if os.path.isdir(pasta):
		shutil.rmtree(pasta)
	os.makedirs(pasta)
	for f in os.listdir('data/npc'):
		if f.endswith('.xml') and 'tools/importar_npcs_canary.py' in open('data/npc/' + f, encoding='utf-8', errors='replace').read():
			os.remove('data/npc/' + f)
	feitos, sem_nome = 0, []
	for f in sorted(os.listdir(base)):
		if not f.endswith('.lua'):
			continue
		t = open(os.path.join(base, f), encoding='utf-8', errors='replace').read()
		# nome que o jogador ve: internalNpcName, ou a variavel npcName, ou npcConfig.name / description, ou o do createNpcType
		m = (re.search(r'internalNpcName\s*=\s*"([^"]+)"', t) or re.search(r'local\s+npcName\s*=\s*"([^"]+)"', t)
			or re.search(r'npcConfig\.name\s*=\s*"([^"]+)"', t) or re.search(r'npcConfig\.description\s*=\s*"([^"]+)"', t)
			or re.search(r'Game\.createNpcType\(\s*"([^"]+)"', t))
		if not m:
			sem_nome.append(f)
			continue
		nome = m.group(1)  # nome que o jogador ve
		# nome do tipo (o do spawn no mapa e o do arquivo .xml): Game.createNpcType("Buddel (Helheim)") -> "Buddel"
		tipo = re.search(r'Game\.createNpcType\(\s*"([^"]+)"', t)
		if not tipo:
			tipo = re.search(r'Game\.createNpcType\(\s*npcName\s*\)', t) and m
		arquivo = tipo.group(1) if tipo else nome
		if nome.lower() in PULAR:
			continue
		lt = re.search(r'lookType\s*=\s*(\d+)', t)
		ex = re.search(r'lookTypeEx\s*=\s*(\d+)', t)
		cores = {c: int(v) for c, v in re.findall(r'look(Head|Body|Legs|Feet|Addons)\s*=\s*(\d+)', t)}
		wi = re.search(r'walkInterval\s*=\s*(\d+)', t)
		s = sem_z(t)
		s = s.replace('logger.debug(', '(function() end)(')
		corpo = ('-- NPC do Canary (opentibiabr) importado por tools/importar_npcs_canary.py\n'
			'-- roda pela camada data/npc/lib/canary_compat.lua\n'
			'if not CanaryNpc then dofile("data/npc/lib/canary_compat.lua") end\n'
			'local ambiente = CanaryNpc.ambiente()\n'
			'local corpo = function()\n' + s + '\nend\n'
			'setfenv(corpo, ambiente)\n'
			'local ok, erro = pcall(corpo)\n'
			'if not ok then print("[NPC Canary] ' + nome.replace('"', '') + ': " .. tostring(erro)) end\n'
			'CanaryNpc.ligar(ambiente)\n')
		open(os.path.join(pasta, f), 'w', encoding='utf-8').write(corpo)
		if lt and int(lt.group(1)) > 0:
			look = 'type="%d" head="%d" body="%d" legs="%d" feet="%d" addons="%d"' % (int(lt.group(1)), cores.get('Head', 0),
				cores.get('Body', 0), cores.get('Legs', 0), cores.get('Feet', 0), cores.get('Addons', 0))
		elif ex:
			look = 'typeex="%d"' % int(ex.group(1))
		else:
			look = 'type="128"'
		xml = ('<?xml version="1.0" encoding="UTF-8"?>\n<!-- NPC do Canary (tools/importar_npcs_canary.py) -->\n'
			'<npc name="%s" script="canary/%s" walkinterval="%d" floorchange="0">\n\t<health now="100" max="100" />\n\t<look %s />\n</npc>\n'
			% (nome.replace('"', '&quot;'), f, int(wi.group(1)) if wi else 2000, look))
		open('data/npc/%s.xml' % arquivo, 'w', encoding='utf-8').write(xml)
		feitos += 1
	print('%d NPCs importados (%d arquivos sem internalNpcName ficaram de fora)' % (feitos, len(sem_nome)))


if __name__ == '__main__':
	main()
