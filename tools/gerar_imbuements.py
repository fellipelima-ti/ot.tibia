#!/usr/bin/env python3
"""
Gera data/lib/canary/imbuements_dados.lua a partir do Canary:
  - data/XML/imbuements.xml: niveis (Basic, Intricate, Powerful: preco, chance, duracao), categorias e cada imbuement
    (efeito, materiais, rolo);
  - data/items/items.xml: quantos espacos de imbuement cada item tem e quais categorias aceita.
O sistema que usa esses dados fica em data/scripts/sistemas/imbuements.lua.

Uso:
  python3 tools/gerar_imbuements.py <pasta do canary>
"""
import os
import sys
import xml.etree.ElementTree as ET

# nome da categoria no items.xml (imbuementslot) -> id da categoria no imbuements.xml
CATEGORIAS = {
	'elemental damage': 0, 'life leech': 1, 'mana leech': 2, 'critical hit': 3, 'elemental protection death': 4,
	'elemental protection earth': 5, 'elemental protection fire': 6, 'elemental protection ice': 7,
	'elemental protection energy': 8, 'elemental protection holy': 9, 'increase speed': 10, 'skillboost axe': 11,
	'skillboost sword': 12, 'skillboost club': 13, 'skillboost shielding': 14, 'skillboost distance': 15,
	'skillboost magic level': 16, 'increase capacity': 17, 'skillboost fist': 18, 'paralysis deflection': 19,
}


def lua(v):
	if isinstance(v, bool):
		return 'true' if v else 'false'
	if isinstance(v, (int, float)):
		return str(v)
	if isinstance(v, str):
		return '"%s"' % v.replace('\\', '\\\\').replace('"', '\\"')
	if isinstance(v, dict):
		return '{' + ', '.join('[%s] = %s' % (lua(k), lua(x)) for k, x in v.items()) + '}'
	if isinstance(v, list):
		return '{' + ', '.join(lua(x) for x in v) + '}'
	raise TypeError(v)


def numero(s):
	try:
		return int(s)
	except (TypeError, ValueError):
		return s


def main():
	if len(sys.argv) < 2:
		print(__doc__)
		sys.exit(1)
	canary = sys.argv[1]
	raiz = ET.parse(os.path.join(canary, 'data/XML/imbuements.xml')).getroot()
	bases = {}
	for b in raiz.findall('base'):
		bases[int(b.get('id'))] = {'nome': b.get('name'), 'preco': int(b.get('price')), 'protecao': int(b.get('protectionPrice')),
			'chance': int(b.get('percent')), 'duracao': int(b.get('duration')), 'remover': int(b.get('removecost'))}
	categorias = {int(c.get('id')): c.get('name') for c in raiz.findall('category')}
	tipos = []
	for im in raiz.findall('imbuement'):
		t = {'nome': im.get('name'), 'base': int(im.get('base')), 'categoria': int(im.get('category')), 'itens': [], 'efeito': {}}
		for a in im.findall('attribute'):
			k = a.get('key')
			if k == 'description':
				t['descricao'] = a.get('value')
			elif k == 'item':
				t['itens'].append([int(a.get('value')), int(a.get('count'))])
			elif k == 'effect':
				t['efeito'] = {x: numero(y) for x, y in a.attrib.items() if x != 'key'}
		tipos.append(t)
	itens = {}
	for it in ET.parse(os.path.join(canary, 'data/items/items.xml')).getroot().iter('item'):
		for a in it.findall('attribute'):
			if a.get('key') == 'imbuementslot':
				permite = sorted({CATEGORIAS[b.get('key')] for b in a.findall('attribute') if b.get('key') in CATEGORIAS})
				ids = [int(it.get('id'))] if it.get('id') else list(range(int(it.get('fromid')), int(it.get('toid')) + 1))
				for i in ids:
					itens[i] = {'espacos': int(a.get('value')), 'permite': permite}
	with open('data/lib/canary/imbuements_dados.lua', 'w', encoding='utf-8') as f:
		f.write('-- Gerado por tools/gerar_imbuements.py a partir do Canary (imbuements.xml e items.xml)\n')
		f.write('IMBUEMENTS_OT = {\n')
		f.write('\tbases = %s,\n' % lua(bases))
		f.write('\tcategorias = %s,\n' % lua(categorias))
		f.write('\ttipos = {\n')
		for t in tipos:
			f.write('\t\t%s,\n' % lua(t))
		f.write('\t},\n')
		f.write('\titens = {\n')
		for i in sorted(itens):
			f.write('\t\t[%d] = %s,\n' % (i, lua(itens[i])))
		f.write('\t},\n}\n')
	print('%d imbuements, %d itens com espaco de imbuement' % (len(tipos), len(itens)))


if __name__ == '__main__':
	main()
