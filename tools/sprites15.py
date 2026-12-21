#!/usr/bin/env python3
"""
FolgaOt - desenha itens e criaturas com os graficos do Tibia 15 (pasta data/things/1525 do cliente: catalog-content.json,
appearances-*.dat e as folhas sprites-*.bmp.lzma). Usado pelas ferramentas do site (tools/gerar_bestiario.py...).

Uso como biblioteca:
  from sprites15 import Sprites15
  s = Sprites15('caminho/1525')
  s.item(id_do_servidor) -> imagem PIL
  s.quadro(lookType, (head, body, legs, feet), n) -> quadro n da criatura andando para o sul, pintada
  s.quadros(lookType) -> quantos quadros a animacao tem
"""
import glob
import io
import json
import lzma
import os
import struct
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ajustar_appearances import campos  # noqa: E402
from desenhar_itens import cor_tibia, mapa_cliente  # noqa: E402

TAMANHOS = {0: (32, 32), 1: (32, 64), 2: (64, 32), 3: (64, 64)}


def _info(fg):
	"""SpriteInfo de um FrameGroup: (pw, ph, pd, layers, ids, fases)"""
	pw = ph = pd = layers = 1
	ids, fases = [], 1
	for f, t, v, raw in campos(fg):
		if f == 3 and t == 2:
			for f2, t2, v2, r2 in campos(v):
				if f2 == 1:
					pw = v2
				elif f2 == 2:
					ph = v2
				elif f2 == 3:
					pd = v2
				elif f2 == 4:
					layers = v2
				elif f2 == 5 and t2 == 0:
					ids.append(v2)
				elif f2 == 5 and t2 == 2:
					q = 0
					from ajustar_appearances import varint
					while q < len(v2):
						x, q = varint(v2, q)
						ids.append(x)
				elif f2 == 6 and t2 == 2:  # animacao: conta as fases
					fases = max(1, sum(1 for f3, t3, v3, r3 in campos(v2) if f3 == 6))
	return pw, ph, pd, layers, ids, fases


class Sprites15:
	def __init__(self, pasta, otb='data/items/items.otb'):
		self.pasta = pasta
		cat = json.load(open(os.path.join(pasta, 'catalog-content.json')))
		self.folhas = sorted((x['firstspriteid'], x['lastspriteid'], x['spritetype'], x['file']) for x in cat if x['type'] == 'sprite')
		self.cache = {}
		self.cid = mapa_cliente(otb)
		arq = [a for a in glob.glob(os.path.join(pasta, 'appearances-*.dat')) if not a.endswith('.lzma')][0]
		self.objs, self.roupas, self.efeitos, self.projeteis = {}, {}, {}, {}
		for f, t, v, raw in campos(open(arq, 'rb').read()):
			if f not in (1, 2, 3, 4):
				continue
			oid, grupos = 0, []
			for f2, t2, v2, r2 in campos(v):
				if f2 == 1:
					oid = v2
				elif f2 == 2:
					grupos.append(v2)
			if not grupos:
				continue
			if f == 1:
				self.objs[oid] = _info(grupos[0])
			elif f == 3:
				self.efeitos[oid] = _info(grupos[0])
			elif f == 4:
				self.projeteis[oid] = _info(grupos[0])
			else:
				# criatura: o grupo andando (fixed_frame_group 1) se tiver, senao o parado
				andando = [g for g in grupos if any(f3 == 1 and v3 == 1 for f3, t3, v3, r3 in campos(g))]
				self.roupas[oid] = _info(andando[0] if andando else grupos[0])

	def _folha(self, i):
		if i not in self.cache:
			ini, fim, tipo, arq = self.folhas[i]
			raw = open(os.path.join(self.pasta, arq), 'rb').read()
			p = 0
			while raw[p] == 0:
				p += 1
			p += 5
			while raw[p] & 0x80:
				p += 1
			p += 1
			props = raw[p]
			dic = struct.unpack('<I', raw[p + 1:p + 5])[0]
			filtro = [{'id': lzma.FILTER_LZMA1, 'dict_size': dic, 'lc': props % 9, 'lp': (props // 9) % 5, 'pb': (props // 9) // 5}]
			bmp = lzma.decompress(raw[p + 13:], format=lzma.FORMAT_RAW, filters=filtro)
			img = Image.open(io.BytesIO(bmp)).convert('RGBA')
			# magenta = transparente
			dados = [(0, 0, 0, 0) if px[:3] == (255, 0, 255) else px for px in img.getdata()]
			img.putdata(dados)
			if len(self.cache) > 40:
				self.cache.clear()
			self.cache[i] = img
		return self.cache[i]

	def sprite(self, sid):
		if not sid:
			return Image.new('RGBA', (32, 32), (0, 0, 0, 0))
		for i, (ini, fim, tipo, arq) in enumerate(self.folhas):
			if ini <= sid <= fim:
				w, h = TAMANHOS.get(tipo, (32, 32))
				folha = self._folha(i)
				colunas = 384 // w
				n = sid - ini
				x, y = (n % colunas) * w, (n // colunas) * h
				return folha.crop((x, y, x + w, y + h))
		return Image.new('RGBA', (32, 32), (0, 0, 0, 0))

	def item(self, server_id):
		cid = self.cid.get(server_id)
		if cid is None or cid not in self.objs:
			return Image.new('RGBA', (32, 32), (255, 0, 255, 120))
		pw, ph, pd, layers, ids, fases = self.objs[cid]
		img = None
		for layer in range(layers):
			i = layer
			if i < len(ids):
				s = self.sprite(ids[i])
				if img is None:
					img = Image.new('RGBA', s.size, (0, 0, 0, 0))
				if s.size == img.size:
					img.alpha_composite(s)
		return img or Image.new('RGBA', (32, 32), (0, 0, 0, 0))

	def quadros(self, look):
		return self.roupas[look][5] if look in self.roupas else 1

	def quadro(self, look, cores, quadro=0, direcao=2):
		pw, ph, pd, layers, ids, fases = self.roupas[look]
		fase = quadro % fases
		d = direcao % pw

		def idx(layer):
			return ((((fase * pd + 0) * ph + 0) * pw + d) * layers + layer)
		base = self.sprite(ids[idx(0)] if idx(0) < len(ids) else 0).copy()
		if layers > 1 and idx(1) < len(ids):
			bp, mp = base.load(), self.sprite(ids[idx(1)]).load()
			for y in range(base.height):
				for x in range(base.width):
					m = mp[x, y]
					k = {(255, 255, 0): 0, (255, 0, 0): 1, (0, 255, 0): 2, (0, 0, 255): 3}.get(m[:3]) if m[3] else None
					if k is not None:
						c, px = cor_tibia(cores[k]), bp[x, y]
						bp[x, y] = (px[0] * c[0] // 255, px[1] * c[1] // 255, px[2] * c[2] // 255, px[3])
		return base


class SpritesMagia15(Sprites15):
	"""o que o tools/gerar_magias.py usa: roupas, efeitos e projeteis do Tibia 15"""

	def _desenho(self, info, fase=0, ax=0, ay=0):
		pw, ph, pd, layers, ids, fases = info
		i = ((((fase % fases) * pd + 0) * ph + ay % ph) * pw + ax % pw) * layers
		return self.sprite(ids[i] if i < len(ids) else 0)

	def efeito(self, ef, quadro, x, y):
		info = self.efeitos.get(ef)
		if not info:
			return None
		chave = ('e', ef, quadro % info[5], x % info[0], y % info[1])
		if chave not in self.cache_desenho:
			self.cache_desenho[chave] = self._desenho(info, quadro, x, y)
		return self.cache_desenho[chave]

	def quadros_efeito(self, ef):
		info = self.efeitos.get(ef)
		return info[5] if info else 0

	def projetil(self, pr, dx, dy):
		info = self.projeteis.get(pr)
		if not info:
			return None
		ax = 0 if dx < 0 else (2 if dx > 0 else 1)
		ay = 0 if dy < 0 else (2 if dy > 0 else 1)
		return self._desenho(info, 0, ax, ay)

	def roupa(self, look, cores, direcao):
		return self.quadro(look, cores, 0, direcao)

	def __init__(self, pasta, otb='data/items/items.otb'):
		super().__init__(pasta, otb)
		self.cache_desenho = {}
