#!/usr/bin/env python3
"""
FolgaOt - gera data/lib/folgaot/magias_level.lua (magias e runas de cada level, por vocacao) a partir de
site/magias/dados.js (tools/gerar_magias.py). Usado pelo aviso de level (data/scripts/sistemas/aviso_level.lua).
Uso (na pasta do servidor):  python3 tools/gerar_magias_level.py
"""
import json

ENTRADA = 'site/magias/dados.js'
SAIDA = 'data/lib/folgaot/magias_level.lua'


def lua(s):
	return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


def main():
	t = open(ENTRADA, encoding='utf-8').read()
	dados = json.loads(t[t.index('['):t.rindex(']') + 1])
	linhas = []
	for m in sorted(dados, key=lambda m: (m['l'], m['n'].lower())):
		if m['l'] <= 1:
			continue
		nome = ' '.join(w[:1].upper() + w[1:] for w in m['n'].split(' '))
		vocs = ', '.join(lua(v) for v in m['v'] if v != 'none')
		if not vocs:
			continue
		linhas.append('\t{level = %d, nome = %s, palavras = %s, runa = %s, vocacoes = {%s}},' % (
			m['l'], lua(nome), lua(m.get('p') or ''), 'true' if m['c'] == 'runa' else 'false', vocs))
	with open(SAIDA, 'w', encoding='utf-8') as o:
		o.write('-- FolgaOt: magias e runas por level (gerado por tools/gerar_magias_level.py; nao edite a mao)\n')
		o.write('FOLGAOT_MAGIAS_LEVEL = {\n' + '\n'.join(linhas) + '\n}\n')
	print('%d magias' % len(linhas))


if __name__ == '__main__':
	main()
