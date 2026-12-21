#!/usr/bin/env python3
"""
FolgaOt - consulta pisos de um mapa .otbm: quais itens tem e se da para andar.

Uso como biblioteca:
  from consultar_tiles import ler_tiles, carregar_flags, andavel
  tiles = ler_tiles('data/world/forgotten.otbm', {(x, y, z), ...})   # {pos: [item ids]}
  flags = carregar_flags('data/items/items.otb')                     # {id: (grupo, flags)}
  andavel(tiles[pos], flags) -> True/False

Uso pela linha de comando:
  python3 tools/consultar_tiles.py data/world/forgotten.otbm x,y,z [x,y,z ...]
"""
import struct
import sys

ESC, START, END = 0xFD, 0xFE, 0xFF
FLAG_BLOCK_SOLID = 1 << 0
FLAG_FLOORCHANGE = 1 << 13  # FLAG_FLOORCHANGEDOWN no items.otb
GRUPO_GROUND = 1


def _props(d, p):
	out = bytearray()
	while True:
		b = d[p]
		if b == ESC:
			out.append(d[p + 1])
			p += 2
		elif b in (START, END):
			return bytes(out), p
		else:
			out.append(b)
			p += 1


def _pular(d, p):
	prof = 0
	while True:
		b = d[p]
		if b == ESC:
			p += 2
			continue
		if b == START:
			prof += 1
		elif b == END:
			prof -= 1
			if prof == 0:
				return p + 1
		p += 1


def _itens_do_no(d, p, ids):
	"""Le um no ITEM (p no START) e os itens dentro dele; devolve p depois do END."""
	p += 2
	pr, p = _props(d, p)
	ids.append(struct.unpack('<H', pr[:2])[0])
	while d[p] == START:
		p = _pular(d, p)  # itens dentro de containers nao importam aqui
	return p + 1


def ler_tiles(caminho, posicoes):
	d = open(caminho, 'rb').read()
	posicoes = set(posicoes)
	areas = {(x & ~0xFF, y & ~0xFF, z) for x, y, z in posicoes}
	res = {}
	p = 4
	p += 2
	_, p = _props(d, p)  # root
	p += 2
	_, p = _props(d, p)  # map data
	while d[p] == START:
		tipo = d[p + 1]
		if tipo != 4:
			p = _pular(d, p)
			continue
		ini = p
		p += 2
		pr, p = _props(d, p)
		bx, by, bz = struct.unpack('<HHB', pr[:5])
		if (bx, by, bz) not in areas:
			p = _pular(d, ini)
			continue
		while d[p] == START:
			ttipo = d[p + 1]
			tini = p
			p += 2
			pr, p = _props(d, p)
			x, y = bx + pr[0], by + pr[1]
			if (x, y, bz) not in posicoes:
				p = _pular(d, tini)
				continue
			ids = []
			i = 2 + (4 if ttipo == 14 else 0)
			while i < len(pr):
				a = pr[i]
				i += 1
				if a == 3:  # flags do tile
					i += 4
				elif a == 9:  # item inline
					ids.append(struct.unpack('<H', pr[i:i + 2])[0])
					i += 2
				else:
					break
			while d[p] == START:
				if d[p + 1] == 6:
					p = _itens_do_no(d, p, ids)
				else:
					p = _pular(d, p)
			p += 1
			res[(x, y, bz)] = ids
		p += 1
	return res


def carregar_flags(caminho):
	d = open(caminho, 'rb').read()
	out = {}
	p = 4 + 2
	_, p = _props(d, p)
	while d[p] == START:
		grupo = d[p + 1]
		p += 2
		pr, p = _props(d, p)
		while d[p] == START:
			p = _pular(d, p)
		p += 1
		fl = struct.unpack('<I', pr[:4])[0]
		i = 4
		while i < len(pr):
			a = pr[i]
			ln = struct.unpack('<H', pr[i + 1:i + 3])[0]
			if a == 0x10:
				out[struct.unpack('<H', pr[i + 3:i + 5])[0]] = (grupo, fl)
			i += 3 + ln
	return out


def andavel(ids, flags):
	if not ids:
		return False
	if flags.get(ids[0], (0, 0))[0] != GRUPO_GROUND:
		return False
	for i in ids:
		g, f = flags.get(i, (0, 0))
		if f & FLAG_BLOCK_SOLID:
			return False
	return True


if __name__ == '__main__':
	mapa = sys.argv[1]
	pos = [tuple(int(v) for v in a.split(',')) for a in sys.argv[2:]]
	fl = carregar_flags('data/items/items.otb')
	t = ler_tiles(mapa, pos)
	for p in pos:
		print(p, t.get(p), 'ANDAVEL' if andavel(t.get(p), fl) else 'bloqueado')
