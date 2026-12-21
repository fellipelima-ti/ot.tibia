#!/usr/bin/env python3
"""
FolgaOt - gera a tabela de precos do Mercador de Loot (data/lib/folgaot/precos_loot.lua).

Uso (na pasta do servidor):  python3 tools/gerar_precos_loot.py
Preco de cada item = o maior valor que algum NPC do Canary paga por ele ("sell = ..." em data/npc/scripts/canary).
So entram itens que algum monstro dropa (data/scripts/monsters) e que nenhum NPC vende por menos (senao daria
para comprar barato e vender caro).
"""
import glob
import re

SAIDA = 'data/lib/folgaot/precos_loot.lua'
MOEDAS = {3031, 3035, 3043}  # gold, platinum e crystal coin


def main():
	vende, compra = {}, {}
	for f in glob.glob('data/npc/scripts/canary/*.lua'):
		t = open(f, encoding='latin-1').read()
		for m in re.finditer(r'\{[^{}]*clientId\s*=\s*(\d+)[^{}]*\}', t):
			bloco, i = m.group(0), int(m.group(1))
			s = re.search(r'\bsell\s*=\s*(\d+)', bloco)
			b = re.search(r'\bbuy\s*=\s*(\d+)', bloco)
			if s and int(s.group(1)) > 0:
				vende[i] = max(vende.get(i, 0), int(s.group(1)))
			if b and int(b.group(1)) > 0:
				compra[i] = min(compra.get(i, 10 ** 12), int(b.group(1)))

	nomes = {}
	for f in glob.glob('data/items/items.xml'):
		for m in re.finditer(r'<item id="(\d+)"(?: fromid="\d+" toid="\d+")? name="([^"]*)"', open(f, encoding='latin-1').read()):
			nomes.setdefault(m.group(2).lower(), int(m.group(1)))
	dropa = set()
	for f in glob.glob('data/scripts/monsters/**/*.lua', recursive=True):
		t = open(f, encoding='latin-1').read()
		for m in re.finditer(r'\{\s*id\s*=\s*(\d+)', t):
			dropa.add(int(m.group(1)))
		for m in re.finditer(r'\{\s*name\s*=\s*"([^"]+)"', t):
			if m.group(1).lower() in nomes:
				dropa.add(nomes[m.group(1).lower()])

	precos = {i: v for i, v in vende.items() if i in dropa and i not in MOEDAS and compra.get(i, 10 ** 12) > v}
	with open(SAIDA, 'w', encoding='utf-8') as o:
		o.write('-- FolgaOt: precos do Mercador de Loot (gerado por tools/gerar_precos_loot.py; nao edite a mao)\n')
		o.write('-- [id do item] = gold que o mercador paga por unidade\n')
		o.write('FOLGAOT_PRECOS_LOOT = {\n')
		for i in sorted(precos):
			o.write('\t[%d] = %d,\n' % (i, precos[i]))
		o.write('}\n')
	print('%d itens com preco (de %d que algum NPC compra)' % (len(precos), len(vende)))


if __name__ == '__main__':
	main()
