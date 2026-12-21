#!/usr/bin/env python3
"""
Junta os spawns de monstros e de NPCs do Canary num arquivo de spawns do TFS 1.5.

Canary: otservbr-monster.xml (<monsters><monster centerx..><monster name .../></monster>) e
        otservbr-npc.xml (<npcs><npc centerx..><npc name .../></npc>).
TFS 1.5: <spawns><spawn centerx centery centerz radius><monster .../><npc .../></spawn></spawns>
As posicoes dentro do spawn ja sao relativas ao centro nos dois formatos, entao passam direto.
No fim aplica tools/spawns_ajustes.txt (tools/ajustar_spawns.py).

Uso:
  python3 tools/converter_spawns.py <canary/data-otservbr-global/world> [data/world/otservbr-spawn.xml]
"""
import os
import sys
import xml.etree.ElementTree as ET
from xml.sax.saxutils import quoteattr

CENTRO = ('centerx', 'centery', 'centerz', 'radius')
FILHO = ('name', 'x', 'y', 'z', 'spawntime', 'direction')


def blocos(caminho, tag):
	if not os.path.exists(caminho):
		return []
	return ET.parse(caminho).getroot().findall(tag)


def main():
	if len(sys.argv) < 2:
		print(__doc__)
		sys.exit(1)
	pasta = sys.argv[1]
	saida = sys.argv[2] if len(sys.argv) > 2 else 'data/world/otservbr-spawn.xml'
	linhas = ['<?xml version="1.0"?>', '<!-- Gerado por tools/converter_spawns.py a partir dos spawns do Canary -->', '<spawns>']
	cont = {'monster': 0, 'npc': 0}
	for arq, tag in (('otservbr-monster.xml', 'monster'), ('otservbr-npc.xml', 'npc')):
		for b in blocos(os.path.join(pasta, arq), tag):
			filhos = b.findall(tag)
			if not filhos:
				continue
			cab = ' '.join('%s="%s"' % (k, b.get(k)) for k in CENTRO if b.get(k) is not None)
			linhas.append('\t<spawn %s>' % cab)
			for f in filhos:
				attrs = ' '.join('%s=%s' % (k, quoteattr(f.get(k))) for k in FILHO if f.get(k) is not None)
				linhas.append('\t\t<%s %s />' % (tag, attrs))
				cont[tag] += 1
			linhas.append('\t</spawn>')
	linhas.append('</spawns>')
	open(saida, 'w', encoding='utf-8').write('\n'.join(linhas) + '\n')
	print('%d monstros e %d NPCs em %s' % (cont['monster'], cont['npc'], saida))
	# ajustes de spawns que nao funcionam no mapa (tools/spawns_ajustes.txt)
	import ajustar_spawns
	sys.argv = [sys.argv[0], saida]
	ajustar_spawns.main()


if __name__ == '__main__':
	main()
