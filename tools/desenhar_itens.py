#!/usr/bin/env python3
"""
FolgaOt - desenha itens do jogo num PNG (para planejar mapas sem abrir o jogo).

Uso: python3 tools/desenhar_itens.py Tibia.dat Tibia.spr saida.png 1025 1026 1027 ...
  (ids do SERVIDOR; o id do cliente vem do data/items/items.otb)

Como biblioteca:
  from desenhar_itens import Sprites
  s = Sprites('Tibia.dat', 'Tibia.spr')
  img = s.item(server_id)          # PIL.Image RGBA (32*largura x 32*altura)
"""
import struct
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, __file__.rsplit('/', 1)[0])
from ler_dat import ATTR  # noqa: E402
import consultar_tiles as ct  # noqa: E402


def mapa_cliente(otb='data/items/items.otb'):
	"""{server id: client id} lido do items.otb."""
	d = open(otb, 'rb').read()
	p = 6
	_, p = ct._props(d, p)
	out = {}
	while d[p] == ct.START:
		p += 2
		pr, p = ct._props(d, p)
		while d[p] == ct.START:
			p = ct._pular(d, p)
		p += 1
		i = 4
		sid = cid = None
		while i < len(pr):
			a = pr[i]
			ln = struct.unpack('<H', pr[i + 1:i + 3])[0]
			if a == 0x10:
				sid = struct.unpack('<H', pr[i + 3:i + 5])[0]
			elif a == 0x11:
				cid = struct.unpack('<H', pr[i + 3:i + 5])[0]
			i += 3 + ln
		if sid is not None and cid is not None:
			out[sid] = cid
	return out


class Sprites:
	def __init__(self, dat, spr, otb='data/items/items.otb'):
		self.spr = open(spr, 'rb').read()
		self.cid = mapa_cliente(otb)
		self.objs = {}
		d = open(dat, 'rb').read()
		_, itens, roupas = struct.unpack('<IHH', d[:8])
		p = 12
		self.roupas = {}
		for idx in list(range(100, itens + 1)) + [('o', i) for i in range(1, roupas + 1)]:
			while True:
				a = d[p]
				p += 1
				if a == 0xFF:
					break
				p += ATTR[a][1]
			w, h = d[p], d[p + 1]
			p += 2
			if w > 1 or h > 1:
				p += 1
			layers, px, py, pz, frames = d[p:p + 5]
			p += 5
			n = w * h * layers * px * py * pz * frames
			ids = struct.unpack('<%dI' % n, d[p:p + 4 * n])
			p += 4 * n
			if isinstance(idx, tuple):
				self.roupas[idx[1]] = (w, h, layers, px, py, pz, frames, ids)
			else:
				self.objs[idx] = (w, h, layers, px, py, pz, frames, ids)

	def sprite(self, sid):
		img = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
		if sid == 0:
			return img
		off = struct.unpack('<I', self.spr[8 + (sid - 1) * 4:12 + (sid - 1) * 4])[0]  # extended: assinatura + contador u32
		if off == 0:
			return img
		p = off + 3
		tam = struct.unpack('<H', self.spr[p:p + 2])[0]
		p += 2
		fim = p + tam
		px = 0
		pix = img.load()
		while p < fim and px < 1024:
			transp, cor = struct.unpack('<HH', self.spr[p:p + 4])
			p += 4
			px += transp
			for _ in range(cor):
				if px >= 1024:
					break
				r, g, b = self.spr[p], self.spr[p + 1], self.spr[p + 2]
				p += 3
				pix[px % 32, px // 32] = (r, g, b, 255)
				px += 1
		return img

	def item(self, server_id, padrao=(0, 0)):
		cid = self.cid.get(server_id)
		if cid is None or cid not in self.objs:
			return Image.new('RGBA', (32, 32), (255, 0, 255, 120))
		w, h, layers, pxn, pyn, pzn, frames, ids = self.objs[cid]
		img = Image.new('RGBA', (32 * w, 32 * h), (0, 0, 0, 0))
		ax, ay = padrao[0] % pxn, padrao[1] % pyn
		for layer in range(layers):
			for yy in range(h):
				for xx in range(w):
					i = ((((((0 * pzn) + 0) * pyn + ay) * pxn + ax) * layers + layer) * h + yy) * w + xx
					spr = self.sprite(ids[i])
					img.alpha_composite(spr, (32 * (w - 1 - xx), 32 * (h - 1 - yy)))
		return img


def roupa(s, look, direcao=2):
	"""Desenha uma aparencia de criatura (lookType) olhando para o sul."""
	if look not in s.roupas:
		return Image.new('RGBA', (32, 32), (255, 0, 255, 120))
	w, h, layers, pxn, pyn, pzn, frames, ids = s.roupas[look]
	img = Image.new('RGBA', (32 * w, 32 * h), (0, 0, 0, 0))
	ax = direcao % pxn
	for yy in range(h):
		for xx in range(w):
			i = ((((((0 * pzn) + 0) * pyn + 0) * pxn + ax) * layers + 0) * h + yy) * w + xx
			img.alpha_composite(s.sprite(ids[i]), (32 * (w - 1 - xx), 32 * (h - 1 - yy)))
	return img


def cor_tibia(c):
	"""Cor da paleta de roupas do Tibia (0-132) em RGB."""
	if c >= 133:
		c = 0
	if c % 19:
		l1 = c % 19 / 18.0
		l2, l3 = {0: (.25, 1), 1: (.25, .75), 2: (.5, .75), 3: (.667, .75), 4: (1, 1), 5: (1, .75), 6: (1, .5)}[c // 19]
	else:
		l1, l2, l3 = 0, 0, 1 - c / 19 / 7
	if l3 == 0:
		return (0, 0, 0)
	if l2 == 0:
		v = int(l3 * 255)
		return (v, v, v)
	if l1 < 1 / 6:
		r = l3; b = l3 * (1 - l2); g = b + (l3 - b) * 6 * l1
	elif l1 < 2 / 6:
		g = l3; b = l3 * (1 - l2); r = g - (l3 - b) * (6 * l1 - 1)
	elif l1 < 3 / 6:
		g = l3; r = l3 * (1 - l2); b = r + (l3 - r) * (6 * l1 - 2)
	elif l1 < 4 / 6:
		b = l3; r = l3 * (1 - l2); g = b - (l3 - r) * (6 * l1 - 3)
	elif l1 < 5 / 6:
		b = l3; g = l3 * (1 - l2); r = g + (l3 - g) * (6 * l1 - 4)
	else:
		r = l3; g = l3 * (1 - l2); b = r - (l3 - g) * (6 * l1 - 5)
	return (int(r * 255), int(g * 255), int(b * 255))


def roupa_colorida(s, look, cores):
	"""Aparencia pintada como no jogo: cores = (head, body, legs, feet)."""
	w, h, layers, pxn, pyn, pzn, frames, ids = s.roupas[look]
	img = Image.new('RGBA', (32 * w, 32 * h), (0, 0, 0, 0))
	ax = 2 % pxn
	for yy in range(h):
		for xx in range(w):
			def idx(layer):
				return ((((((0 * pzn) + 0) * pyn + 0) * pxn + ax) * layers + layer) * h + yy) * w + xx
			base = s.sprite(ids[idx(0)])
			if layers > 1:
				bp, mp = base.load(), s.sprite(ids[idx(1)]).load()
				for y in range(32):
					for x in range(32):
						m = mp[x, y]
						k = {(255, 255, 0): 0, (255, 0, 0): 1, (0, 255, 0): 2, (0, 0, 255): 3}.get(m[:3]) if m[3] else None
						if k is not None:
							c, p = cor_tibia(cores[k]), bp[x, y]
							bp[x, y] = (p[0] * c[0] // 255, p[1] * c[1] // 255, p[2] * c[2] // 255, p[3])
			img.alpha_composite(base, (32 * (w - 1 - xx), 32 * (h - 1 - yy)))
	return img


def folha_cores(s, opcoes, saida):
	"""opcoes: lista de (look, (head, body, legs, feet))."""
	out = Image.new('RGBA', (len(opcoes) * 140, 175), (60, 60, 60, 255))
	dr = ImageDraw.Draw(out)
	for n, (lk, cores) in enumerate(opcoes):
		im = roupa_colorida(s, lk, cores).resize((128, 128), Image.NEAREST)
		out.alpha_composite(im, (n * 140 + 6, 10))
		dr.text((n * 140 + 8, 150), '%d %s' % (lk, cores), fill=(255, 255, 0, 255))
	out.save(saida)


def folha_roupas(s, looks, saida, colunas=20):
	cel = 72
	linhas = (len(looks) + colunas - 1) // colunas
	out = Image.new('RGBA', (colunas * cel, linhas * (cel + 12)), (50, 50, 50, 255))
	dr = ImageDraw.Draw(out)
	for n, lk in enumerate(looks):
		im = roupa(s, lk)
		x0, y0 = (n % colunas) * cel, (n // colunas) * (cel + 12)
		im = im.crop((max(0, im.width - 64), max(0, im.height - 64), im.width, im.height))
		out.alpha_composite(im, (x0 + 64 - im.width, y0 + 64 - im.height))
		dr.text((x0 + 2, y0 + 64), str(lk), fill=(255, 255, 0, 255))
	out.save(saida)


def folha(s, ids, saida, colunas=8, escala=2):
	cel = 64 + 14
	linhas = (len(ids) + colunas - 1) // colunas
	out = Image.new('RGBA', (colunas * cel * escala // 2 + 20, linhas * (cel + 16) * escala // 2 + 10), (40, 40, 40, 255))
	dr = ImageDraw.Draw(out)
	for n, i in enumerate(ids):
		im = s.item(i)
		x0 = (n % colunas) * cel * escala // 2 + 10
		y0 = (n // colunas) * (cel + 16) * escala // 2 + 5
		fundo = Image.new('RGBA', (64, 64), (90, 120, 90, 255))
		fundo.alpha_composite(im.crop((max(0, im.width - 64), max(0, im.height - 64), im.width, im.height)), (max(0, 64 - im.width), max(0, 64 - im.height)))
		out.alpha_composite(fundo.resize((64 * escala // 2 * 1, 64 * escala // 2 * 1)), (x0, y0))
		dr.text((x0, y0 + 64 * escala // 2 + 2), str(i), fill=(255, 255, 255, 255))
	out.save(saida)


if __name__ == '__main__':
	s = Sprites(sys.argv[1], sys.argv[2])
	folha(s, [int(x) for x in sys.argv[4:]], sys.argv[3])
