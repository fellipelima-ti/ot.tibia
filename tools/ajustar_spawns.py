#!/usr/bin/env python3
"""
Aplica tools/spawns_ajustes.txt no arquivo de spawns do TFS (posicoes absolutas = centro + x/y do monstro)
e sobe para 10s o spawntime menor que o minimo do TFS.

Uso:
  python3 tools/ajustar_spawns.py [data/world/otservbr-spawn.xml] [tools/spawns_ajustes.txt]
"""
import os
import re
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))


def carregar(caminho):
	ajustes = {}
	for linha in open(caminho, encoding='utf-8'):
		linha = linha.strip()
		if not linha or linha.startswith('#'):
			continue
		chave, acao = linha.split('|')
		x, y, z, nome = chave.split(' ', 3)
		ajustes[(int(x), int(y), int(z), nome.lower())] = acao.split()
	return ajustes


def main():
	arq = sys.argv[1] if len(sys.argv) > 1 else 'data/world/otservbr-spawn.xml'
	ajustes = carregar(sys.argv[2] if len(sys.argv) > 2 else os.path.join(AQUI, 'spawns_ajustes.txt'))
	saida, bloco, centro = [], [], None
	movidos = removidos = 0
	for linha in open(arq, encoding='utf-8').read().split('\n'):
		m = re.match(r'\t<spawn centerx="(\d+)" centery="(\d+)" centerz="(\d+)"', linha)
		if m:
			centro = tuple(int(v) for v in m.groups())
			bloco = [linha]
			continue
		if centro is None:
			saida.append(linha)
			continue
		if linha == '\t</spawn>':
			if len(bloco) > 1:
				saida.extend(bloco)
				saida.append(linha)
			centro = None
			continue
		m = re.match(r'(\t\t<monster name="([^"]+)" x=")(-?\d+)(" y=")(-?\d+)(" z=")(\d+)(".*)', linha)
		if m:
			x = centro[0] + int(m.group(3))
			y = centro[1] + int(m.group(5))
			z = int(m.group(7))
			acao = ajustes.get((x, y, z, m.group(2).lower()))
			if acao and acao[0] == 'remover':
				removidos += 1
				continue
			if acao and acao[0] == 'mover':
				nx, ny = int(acao[1]), int(acao[2])
				linha = '%s%d%s%d%s%s%s' % (m.group(1), nx - centro[0], m.group(4), ny - centro[1], m.group(6), m.group(7), m.group(8))
				movidos += 1
		# o TFS descarta spawntime abaixo de 10s (o Canary usa 5s em alguns, ex.: Lost Gnome)
		m = re.search(r'spawntime="(\d+)"', linha)
		if m and int(m.group(1)) < 10:
			linha = linha.replace(m.group(0), 'spawntime="10"')
			movidos += 1
		bloco.append(linha)
	open(arq, 'w', encoding='utf-8').write('\n'.join(saida))
	print('%d monstros movidos e %d removidos em %s' % (movidos, removidos, arq))


if __name__ == '__main__':
	main()
