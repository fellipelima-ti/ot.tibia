#!/usr/bin/env python3
"""
FolgaOt - le um Tibia.dat no formato 8.60 (com ou sem "extended": ids de sprite u32).

  from ler_dat import ler_dat
  itens = ler_dat('Tibia.dat', extended=True)   # {client id: set de flags}

Flags devolvidas: 'ground', 'stackable', 'fluid', 'splash', 'container', 'notwalkable', ...
"""
import struct
import sys

ATTR = {
	0: ('ground', 2), 1: ('groundborder', 0), 2: ('onbottom', 0), 3: ('ontop', 0), 4: ('container', 0),
	5: ('stackable', 0), 6: ('forceuse', 0), 7: ('multiuse', 0), 8: ('writable', 2), 9: ('writableonce', 2),
	10: ('fluid', 0), 11: ('splash', 0), 12: ('notwalkable', 0), 13: ('notmoveable', 0), 14: ('blockprojectile', 0),
	15: ('notpathable', 0), 16: ('pickupable', 0), 17: ('hangable', 0), 18: ('hooksouth', 0), 19: ('hookeast', 0),
	20: ('rotateable', 0), 21: ('light', 4), 22: ('donthide', 0), 23: ('translucent', 0), 24: ('displacement', 4),
	25: ('elevation', 2), 26: ('lyingcorpse', 0), 27: ('animatealways', 0), 28: ('minimapcolor', 2), 29: ('lenshelp', 2),
	30: ('fullground', 0), 31: ('look', 0), 32: ('cloth', 2), 33: ('market', None), 34: ('usable', 0),
}


def ler_dat(caminho, extended=True):
	d = open(caminho, 'rb').read()
	sig, itens, roupas, efeitos, projeteis = struct.unpack('<IHHHH', d[:12])
	p = 12
	res = {}
	total = itens + roupas + efeitos + projeteis
	cid = 100
	categoria = 'item'
	limites = [(itens, 'item'), (itens + roupas, 'outfit'), (itens + roupas + efeitos, 'effect'), (total, 'missile')]
	idx = 100
	while idx <= total:
		flags = set()
		while True:
			a = d[p]
			p += 1
			if a == 0xFF:
				break
			nome, tam = ATTR.get(a, (None, None))
			if nome is None:
				raise ValueError('atributo desconhecido %d no objeto %d (pos %d)' % (a, idx, p))
			flags.add(nome)
			if nome == 'market':
				p += 2 + 2 + 2  # categoria, trade as, show as
				ln = struct.unpack('<H', d[p:p + 2])[0]
				p += 2 + ln + 2 + 2  # nome, vocacao, level
			else:
				p += tam
		w, h = d[p], d[p + 1]
		p += 2
		if w > 1 or h > 1:
			p += 1
		layers, px, py, pz, frames = d[p:p + 5]
		p += 5
		n = w * h * layers * px * py * pz * frames
		p += n * (4 if extended else 2)
		for lim, cat in limites:
			if idx <= lim + (99 if cat == 'item' else 0):
				categoria = cat
				break
		if idx <= itens:
			res[idx] = flags
		idx += 1
		if idx == itens + 1:
			# roupas, efeitos e projeteis comecam do 1 no .dat; aqui so nos interessam os itens
			break
	return res, (itens, roupas, efeitos, projeteis)


if __name__ == '__main__':
	r, cab = ler_dat(sys.argv[1], extended=len(sys.argv) < 3 or sys.argv[2] != 'normal')
	print('cabecalho itens/roupas/efeitos/projeteis:', cab, 'itens lidos:', len(r))
	for c in sys.argv[3:]:
		print(c, sorted(r.get(int(c), [])))
