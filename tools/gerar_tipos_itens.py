#!/usr/bin/env python3
"""
FolgaOt - listas de itens por tipo do items.xml do Canary que o TFS 1.5 nao guarda: escadas de mao (type "ladder",
Game.getLadderIds) e bonecos de treino (type "dummy" com a "rate", Game.getDummies). Grava data/lib/canary/tipos_itens.lua.
Uso: python3 tools/gerar_tipos_itens.py <canary/data/items/items.xml>
"""
import sys
import xml.etree.ElementTree as ET

arvore = ET.parse(sys.argv[1])
escadas, bonecos = [], {}
for item in arvore.getroot().iter('item'):
	ids = []
	if item.get('id'):
		ids = [int(item.get('id'))]
	elif item.get('fromid') and item.get('toid'):
		ids = list(range(int(item.get('fromid')), int(item.get('toid')) + 1))
	for at in item.findall('attribute'):
		if at.get('key') == 'type' and at.get('value') == 'ladder':
			escadas += ids
		if at.get('key') == 'type' and at.get('value') == 'dummy':
			taxa = 100
			for sub in at.findall('attribute'):
				if sub.get('key') == 'rate':
					taxa = int(sub.get('value'))
			for i in ids:
				bonecos[i] = taxa
with open('data/lib/canary/tipos_itens.lua', 'w') as f:
	f.write('-- Gerado por tools/gerar_tipos_itens.py a partir do items.xml do Canary\n')
	f.write('ESCADAS_OT = {%s}\n' % ', '.join(str(i) for i in sorted(escadas)))
	f.write('BONECOS_OT = {%s}\n' % ', '.join('[%d] = %d' % (i, t) for i, t in sorted(bonecos.items())))
print('%d escadas, %d bonecos' % (len(escadas), len(bonecos)))
