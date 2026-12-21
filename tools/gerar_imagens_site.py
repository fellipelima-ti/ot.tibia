#!/usr/bin/env python3
"""
FolgaOt - imagens e nomes dos itens para o site, tirados dos graficos do Tibia 15.25 (a pasta data/things/1525 do
cliente, ou a pasta assets do repositorio de assets: catalog-content.json, appearances-*.dat e sprites-*.bmp.lzma).

No FolgaOt o id do item no servidor e o mesmo do cliente, entao a imagem do item <id> e o desenho do objeto <id>.

Uso (na pasta do servidor):
  python3 tools/gerar_imagens_site.py <pasta 1525> <saida> [site_dados.json]
Grava <saida>/items/<id>.png (um para cada item com nome no data/items/items.xml), <saida>/itens.json e, com o
3o parametro (o json de tools/extrair_site.lua), <saida>/monstros/<nome>.png
({"id": "nome"}). O instalar-site.sh roda isto e o site usa as imagens (item_images_url) e os nomes (Mercado).
"""
import glob
import io
import json
import lzma
import os
import re
import struct
import sys

from PIL import Image, ImageChops

TAMANHOS = {0: (32, 32), 1: (32, 64), 2: (64, 32), 3: (64, 64)}


def varint(b, p):
	r = s = 0
	while True:
		c = b[p]
		p += 1
		r |= (c & 0x7F) << s
		s += 7
		if c < 0x80:
			return r, p


def campos(b):
	"""campos de uma mensagem protobuf: (numero, tipo, valor)"""
	p = 0
	while p < len(b):
		k, p = varint(b, p)
		f, t = k >> 3, k & 7
		if t == 0:
			v, p = varint(b, p)
		elif t == 2:
			ln, p = varint(b, p)
			v = b[p:p + ln]
			p += ln
		elif t == 5:
			v = b[p:p + 4]
			p += 4
		elif t == 1:
			v = b[p:p + 8]
			p += 8
		else:
			raise ValueError('tipo protobuf %d' % t)
		yield f, t, v


def sprite_info(grupo, completo=False):
	"""(camadas, ids das sprites) do primeiro FrameGroup de um objeto; completo: (pw, ph, pd, camadas, ids)"""
	camadas, ids = 1, []
	pw = ph = pd = 1
	for f, t, v in campos(grupo):
		if f == 3 and t == 2:  # SpriteInfo
			for f2, t2, v2 in campos(v):
				if f2 == 1:
					pw = v2
				elif f2 == 2:
					ph = v2
				elif f2 == 3:
					pd = v2
				elif f2 == 4:
					camadas = v2
				elif f2 == 5 and t2 == 0:
					ids.append(v2)
				elif f2 == 5 and t2 == 2:  # ids "packed"
					q = 0
					while q < len(v2):
						x, q = varint(v2, q)
						ids.append(x)
	if completo:
		return pw, ph, pd, camadas, ids
	return camadas, ids


def cor_tibia(c):
	"""cor da paleta de roupas do Tibia (0-132) em RGB"""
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


class Graficos:
	def __init__(self, pasta):
		self.pasta = pasta
		cat = json.load(open(os.path.join(pasta, 'catalog-content.json')))
		self.folhas = sorted((x['firstspriteid'], x['lastspriteid'], x['spritetype'], x['file']) for x in cat if x['type'] == 'sprite')
		arq = [a for a in glob.glob(os.path.join(pasta, 'appearances-*.dat')) if not a.endswith('.lzma')][0]
		self.objetos, self.roupas = {}, {}
		for f, t, v in campos(open(arq, 'rb').read()):
			if f == 2:  # roupas (criaturas): o primeiro grupo e o parado
				oid, grupo = 0, None
				for f2, t2, v2 in campos(v):
					if f2 == 1:
						oid = v2
					elif f2 == 2 and grupo is None:
						grupo = v2
				if grupo is not None:
					self.roupas[oid] = sprite_info(grupo, True)
				continue
			if f != 1:  # so objetos (itens)
				continue
			oid, grupo = 0, None
			for f2, t2, v2 in campos(v):
				if f2 == 1:
					oid = v2
				elif f2 == 2 and grupo is None:
					grupo = v2
			if grupo is not None:
				self.objetos[oid] = sprite_info(grupo)
		self.cache = {}

	def folha(self, i):
		if i not in self.cache:
			ini, fim, tipo, arq = self.folhas[i]
			raw = open(os.path.join(self.pasta, arq), 'rb').read()
			# cabecalho da CipSoft: zeros, 5 bytes, tamanho (varint), depois o LZMA "cru"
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
			# magenta (255, 0, 255) = transparente
			r, g, b, a = img.split()
			magenta = ImageChops.multiply(ImageChops.multiply(r.point(lambda x: 255 if x == 255 else 0),
				g.point(lambda x: 255 if x == 0 else 0)), b.point(lambda x: 255 if x == 255 else 0))
			img.putalpha(ImageChops.multiply(a, ImageChops.invert(magenta)))
			if len(self.cache) > 60:
				self.cache.clear()
			self.cache[i] = img
		return self.cache[i]

	def indice_folha(self, sid):
		for i, (ini, fim, tipo, arq) in enumerate(self.folhas):
			if ini <= sid <= fim:
				return i
		return None

	def sprite(self, sid):
		i = self.indice_folha(sid) if sid else None
		if i is None:
			return None
		ini, fim, tipo, arq = self.folhas[i]
		w, h = TAMANHOS.get(tipo, (32, 32))
		colunas = 384 // w
		n = sid - ini
		x, y = (n % colunas) * w, (n // colunas) * h
		return self.folha(i).crop((x, y, x + w, y + h))

	def item(self, oid):
		if oid not in self.objetos:
			return None
		camadas, ids = self.objetos[oid]
		img = None
		for camada in range(min(camadas, len(ids))):
			s = self.sprite(ids[camada])
			if s is None:
				continue
			if img is None:
				img = Image.new('RGBA', s.size, (0, 0, 0, 0))
			if s.size == img.size:
				img.alpha_composite(s)
		return img


def roupa(g, look, cores):
	"""criatura parada olhando para o sul, com as cores da roupa (cabeca, corpo, pernas, pes)"""
	if look not in g.roupas:
		return None
	pw, ph, pd, camadas, ids = g.roupas[look]
	x = 2 if pw >= 4 else 0  # sul

	def idx(camada):
		return ((((0 * pd + 0) * ph + 0) * pw + x) * camadas + camada)
	if idx(0) >= len(ids):
		return None
	base = g.sprite(ids[idx(0)])
	if base is None:
		return None
	base = base.copy()
	if camadas > 1 and idx(1) < len(ids):
		mascara = g.sprite(ids[idx(1)])
		if mascara is not None and mascara.size == base.size:
			bp, mp = base.load(), mascara.load()
			for yy in range(base.height):
				for xx in range(base.width):
					m = mp[xx, yy]
					k = {(255, 255, 0): 0, (255, 0, 0): 1, (0, 255, 0): 2, (0, 0, 255): 3}.get(m[:3]) if m[3] else None
					if k is not None:
						c, px = cor_tibia(cores[k]), bp[xx, yy]
						bp[xx, yy] = (px[0] * c[0] // 255, px[1] * c[1] // 255, px[2] * c[2] // 255, px[3])
	return base


def nome_arquivo(nome):
	return re.sub(r'[^a-z0-9]+', '_', nome.lower()).strip('_')


def nomes_dos_itens(xml='data/items/items.xml'):
	texto = open(xml, encoding='utf-8', errors='replace').read()
	nomes = {}
	for m in re.finditer(r'<item\s+([^>]*?)/?>', texto):
		at = dict(re.findall(r'(\w+)="([^"]*)"', m.group(1)))
		if 'name' not in at:
			continue
		if 'id' in at:
			faixa = [int(at['id'])]
		elif 'fromid' in at and 'toid' in at:
			faixa = range(int(at['fromid']), int(at['toid']) + 1)
		else:
			continue
		for i in faixa:
			nomes[i] = at['name']
	return nomes


def main():
	if len(sys.argv) < 3:
		print(__doc__)
		sys.exit(1)
	pasta, saida = sys.argv[1], sys.argv[2]
	os.makedirs(os.path.join(saida, 'items'), exist_ok=True)
	g = Graficos(pasta)
	nomes = nomes_dos_itens()
	# ordena pela folha da primeira sprite para nao abrir a mesma folha muitas vezes
	def chave(i):
		info = g.objetos.get(i)
		return g.indice_folha(info[1][0]) if info and info[1] and info[1][0] else -1
	feitos = 0
	for i in sorted(nomes, key=chave):
		img = g.item(i)
		if img is None:
			continue
		img.save(os.path.join(saida, 'items', '%d.png' % i))
		feitos += 1
	json.dump({str(k): v for k, v in sorted(nomes.items())}, open(os.path.join(saida, 'itens.json'), 'w'), ensure_ascii=False)
	print('%d imagens de itens e %d nomes em %s' % (feitos, len(nomes), saida))
	# monstros: a lista vem de tools/extrair_site.lua (terceiro parametro)
	if len(sys.argv) > 3:
		dados = json.load(open(sys.argv[3]))
		os.makedirs(os.path.join(saida, 'monstros'), exist_ok=True)
		feitos = 0
		for m in dados.get('monstros', []):
			look = m['look']
			img = g.item(look[6]) if look[6] else roupa(g, look[0], look[1:5])
			if img is None:
				continue
			img.save(os.path.join(saida, 'monstros', nome_arquivo(m['nome']) + '.png'))
			feitos += 1
		print('%d imagens de monstros' % feitos)


if __name__ == '__main__':
	main()
