#!/usr/bin/env python3
"""
Gera data/lib/canary/forja_dados.lua: a classificacao de cada item para a Forja (Exaltation Forge).
A classificacao (1 a 4) vem do appearances.dat do Tibia atual (campo upgradeclassification) e diz ate que tier o item
pode chegar: classe 1 -> tier 1, classe 2 -> tier 2, classe 3 -> tier 3, classe 4 -> tier 10.

Uso:
  python3 tools/gerar_forja.py <appearances-*.dat>
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gerar_items_otb as g  # noqa: E402

CLASSIFICACAO = 48  # AppearanceFlags.upgradeclassification


def main():
	if len(sys.argv) < 2:
		print(__doc__)
		sys.exit(1)
	itens = {}
	for ident, flags, _ in g.ler_objetos(sys.argv[1]):
		if CLASSIFICACAO in flags:
			c = g.sub(flags[CLASSIFICACAO]).get(1, 0)
			if c:
				itens[ident] = c
	with open('data/lib/canary/forja_dados.lua', 'w', encoding='utf-8') as f:
		f.write('-- Gerado por tools/gerar_forja.py a partir do appearances.dat (classificacao de cada item para a Forja)\n')
		f.write('FORJA_CLASSIFICACAO = {\n')
		for i in sorted(itens):
			f.write('\t[%d] = %d,\n' % (i, itens[i]))
		f.write('}\n')
	print('%d itens com classificacao' % len(itens))


if __name__ == '__main__':
	main()
