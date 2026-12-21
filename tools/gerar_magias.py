#!/usr/bin/env python3
"""
FolgaOt - gera os dados e as imagens da pagina "Magias" do site.

Uso (na pasta do servidor):
  python3 tools/gerar_magias.py <Tibia.dat> <Tibia.spr> <spell-icons-32x32.png> <modules/gamelib/spells.lua>
  python3 tools/gerar_magias.py <pasta data/things/1525> <spell-icons-32x32.png> <modules/gamelib/spells.lua>
      (graficos do Tibia 15, tools/sprites15.py)
  (os dois ultimos vem do OTClient: data/images/game/spells/ e modules/gamelib/)

Le todas as magias do servidor (data/spells/spells.xml e data/scripts/spells/*.lua), com level, mana, vocacoes,
e o efeito, o projetil e a area de cada uma. Para cada magia grava o icone (o mesmo do cliente; runa = desenho
da runa) e uma animacao: o personagem lanca a magia, o projetil voa e o efeito aparece na area real dela.
Grava em site/magias/ (dados.js + img/). O instalar-site.sh copia para o site.
"""
import glob
import json
import os
import re
import struct
import subprocess
import sys
import xml.etree.ElementTree as ET

sys.path.insert(0, __file__.rsplit('/', 1)[0])
from desenhar_itens import Sprites, cor_tibia  # noqa: E402
from ler_dat import ATTR  # noqa: E402
from PIL import Image  # noqa: E402

SAIDA = 'site/magias'
T = 32
MS = 90                 # duracao de cada quadro do GIF
PISO = 4526             # grama
ALVO_LOOK = 35          # demon (alvo das magias de ataque)
LOOKS = {'knight': (131, (78, 69, 58, 76)), 'paladin': (129, (95, 116, 121, 115)),
	'sorcerer': (130, (19, 71, 128, 128)), 'druid': (130, (114, 82, 38, 95)), 'monk': (1824, (78, 69, 58, 76)),
	'none': (128, (78, 69, 58, 76))}
BASE = {'sorcerer': 'sorcerer', 'master sorcerer': 'sorcerer', 'arch sorcerer': 'sorcerer',
	'druid': 'druid', 'elder druid': 'druid', 'ancient druid': 'druid',
	'paladin': 'paladin', 'royal paladin': 'paladin', 'divine paladin': 'paladin',
	'knight': 'knight', 'elite knight': 'knight', 'supreme knight': 'knight', 'monk': 'monk', 'exalted monk': 'monk',
	'none': 'none', 'rookgaard': 'none'}
ORDEM_VOC = ['knight', 'paladin', 'sorcerer', 'druid', 'monk', 'none']
ELEMENTOS = {'COMBAT_PHYSICALDAMAGE': 'fisico', 'COMBAT_ENERGYDAMAGE': 'energia', 'COMBAT_EARTHDAMAGE': 'terra',
	'COMBAT_FIREDAMAGE': 'fogo', 'COMBAT_ICEDAMAGE': 'gelo', 'COMBAT_HOLYDAMAGE': 'sagrado', 'COMBAT_DEATHDAMAGE': 'morte',
	'COMBAT_HEALING': 'cura', 'COMBAT_LIFEDRAIN': 'vida', 'COMBAT_MANADRAIN': 'mana', 'COMBAT_DROWNDAMAGE': 'agua'}
EXCLUSIVAS = 'data/scripts/spells/folgaot.lua'


# ------------------------------------------------------------------ sprites: efeitos e projeteis
class SpritesMagia(Sprites):
	def __init__(self, dat, spr):
		super().__init__(dat, spr)
		d = open(dat, 'rb').read()
		_, itens, roupas, efeitos, projeteis = struct.unpack('<IHHHH', d[:12])
		p = 12
		self.efeitos, self.projeteis = {}, {}
		for idx in [('i', i) for i in range(100, itens + 1)] + [('o', i) for i in range(1, roupas + 1)] + \
				[('e', i) for i in range(1, efeitos + 1)] + [('p', i) for i in range(1, projeteis + 1)]:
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
			if idx[0] == 'e':
				self.efeitos[idx[1]] = (w, h, layers, px, py, pz, frames, ids)
			elif idx[0] == 'p':
				self.projeteis[idx[1]] = (w, h, layers, px, py, pz, frames, ids)
		self.cache = {}

	def desenho(self, obj, quadro=0, ax=0, ay=0):
		w, h, layers, pxn, pyn, pzn, frames, ids = obj
		img = Image.new('RGBA', (T * w, T * h), (0, 0, 0, 0))
		quadro %= frames
		for yy in range(h):
			for xx in range(w):
				i = ((((((quadro * pzn) + 0) * pyn + ay % pyn) * pxn + ax % pxn) * layers + 0) * h + yy) * w + xx
				img.alpha_composite(self.sprite(ids[i]), (T * (w - 1 - xx), T * (h - 1 - yy)))
		return img

	def efeito(self, ef, quadro, x, y):
		obj = self.efeitos.get(ef)
		if not obj:
			return None
		chave = ('e', ef, quadro % obj[6], x % obj[3], y % obj[4])
		if chave not in self.cache:
			self.cache[chave] = self.desenho(obj, quadro, x, y)
		return self.cache[chave]

	def quadros_efeito(self, ef):
		obj = self.efeitos.get(ef)
		return obj[6] if obj else 0

	def projetil(self, pr, dx, dy):
		obj = self.projeteis.get(pr)
		if not obj:
			return None
		# padrao 3x3 por direcao (como no cliente)
		ax = 0 if dx < 0 else (2 if dx > 0 else 1)
		ay = 0 if dy < 0 else (2 if dy > 0 else 1)
		return self.desenho(obj, 0, ax, ay)

	def roupa(self, look, cores, direcao):
		w, h, layers, pxn, pyn, pzn, frames, ids = self.roupas[look]
		img = Image.new('RGBA', (T * w, T * h), (0, 0, 0, 0))
		ax = direcao % pxn
		for yy in range(h):
			for xx in range(w):
				def idx(layer):
					return ((((((0 * pzn) + 0) * pyn + 0) * pxn + ax) * layers + layer) * h + yy) * w + xx
				base = self.sprite(ids[idx(0)])
				if layers > 1:
					bp, mp = base.load(), self.sprite(ids[idx(1)]).load()
					for y in range(T):
						for x in range(T):
							m = mp[x, y]
							k = {(255, 255, 0): 0, (255, 0, 0): 1, (0, 255, 0): 2, (0, 0, 255): 3}.get(m[:3]) if m[3] else None
							if k is not None:
								c, q = cor_tibia(cores[k]), bp[x, y]
								bp[x, y] = (q[0] * c[0] // 255, q[1] * c[1] // 255, q[2] * c[2] // 255, q[3])
				img.alpha_composite(base, (T * (w - 1 - xx), T * (h - 1 - yy)))
		return img


# ------------------------------------------------------------------ leitura das magias
def constantes():
	s = open('src/const.h').read()
	linhas, nomes = [], {}
	for pre in ('CONST_ME_', 'CONST_ANI_'):
		blk = s[s.index(pre):]
		blk = blk[:blk.index('};')]
		n = -1
		for m in re.finditer(r'(%s\w+)\s*(?:=\s*(\d+))?,' % pre, blk):
			n = int(m.group(2)) if m.group(2) else n + 1
			linhas.append('%s = %d' % (m.group(1), n))
			nomes[m.group(1)] = n
	caminho = os.path.join(SAIDA, '.constantes.lua')
	open(caminho, 'w').write('\n'.join(linhas) + '\n')
	return caminho, nomes


def dump(arquivos, consts):
	out = subprocess.run(['lua5.1', 'tools/magias_dump.lua', consts] + arquivos, capture_output=True, text=True,
		encoding='latin-1')
	if out.stderr.strip():
		print(out.stderr.strip())
	return [json.loads(l) for l in out.stdout.splitlines() if l.startswith('{')]


def sim(v):
	return str(v).lower() in ('1', 'true', 'yes')


def ler_magias(consts):
	raiz = ET.parse('data/spells/spells.xml').getroot()
	xml = []
	for el in raiz:
		if el.tag not in ('instant', 'rune', 'conjure'):
			continue
		if el.get('script', '').startswith('house/'):
			continue  # magias de casa (aleta sio...) nao entram na pagina
		a = el.attrib
		m = {'tipo': 'rune' if el.tag == 'rune' else 'instant', 'nome': a.get('name', ''), 'palavras': a.get('words', ''),
			'level': int(a.get('level', a.get('lvl', 0)) or 0), 'mana': int(a.get('mana', 0) or 0),
			'ml': int(a.get('magiclevel', a.get('maglv', 0)) or 0), 'alma': int(a.get('soul', 0) or 0),
			'cooldown': int(a.get('cooldown', a.get('exhaustion', 0)) or 0), 'grupo': a.get('group', ''),
			'premium': sim(a.get('premium', 0)), 'alvo': sim(a.get('needtarget', 0)), 'proprio': sim(a.get('selftarget', 0)),
			'alcance': int(a.get('range', 0) or 0), 'direcao': sim(a.get('direction', 0)),
			'alvoOuDirecao': sim(a.get('casterTargetOrDirection', 0)), 'runa': int(a.get('id', 0) or 0),
			'cargas': int(a.get('charges', 0) or 0), 'vocacoes': [v.get('name', '').lower() for v in el.findall('vocation')],
			'script': a.get('script', ''), 'arquivo': 'data/spells/spells.xml'}
		if el.tag == 'rune':
			m['alvo'] = m['alvo'] or sim(a.get('needtarget', 0))
		xml.append(m)
	scripts = sorted({'data/spells/scripts/' + m['script'] for m in xml if m['script']})
	scripts = [s for s in scripts if os.path.isfile(s)]
	efeitos = {d['arquivo']: d for d in dump(scripts, consts)}
	for m in xml:
		d = efeitos.get('data/spells/scripts/' + m['script'], {})
		for k in ('efeito', 'projetil', 'area'):
			if k in d:
				m[k] = d[k]
		if d.get('dano'):
			m['dano'] = d['dano']
	# so as magias de jogador (data/scripts/spells/jogador; as de monstro ficam em spells/monster), sem as de casa
	rev = [f for f in sorted(glob.glob('data/scripts/spells/jogador/**/*.lua', recursive=True))
		if not os.path.basename(f).startswith('#') and '/house/' not in f]
	revs = []
	for d in dump(rev, consts):
		if not d.get('palavras') and not d.get('nome'):
			continue
		d['tipo'] = 'rune' if d.get('tipo') == 'rune' else 'instant'
		revs.append(d)
	return xml, revs


def icones_cliente(spells_lua):
	t = open(spells_lua, encoding='latin-1').read()
	t = t[:t.find('SpellIcons')] if 'SpellIcons' in t else t
	por_palavras = {}
	for m in re.finditer(r"words\s*=\s*'([^']*)'.*?clientId\s*=\s*(\d+)", t):
		por_palavras.setdefault(m.group(1).lower(), int(m.group(2)))
	return por_palavras


# ------------------------------------------------------------------ animacao
def girar180(area):
	return [list(reversed(l)) for l in reversed(area)]


def centro(area):
	for y, l in enumerate(area):
		for x, v in enumerate(l):
			if v in (2, 3):
				return x, y
	return len(area[0]) // 2, len(area) // 2


def cena(m):
	"""Monta a cena: (tamanho em sqm, posicao do jogador, posicao do alvo ou None, pisos do efeito, direcao do jogador)."""
	area = m.get('area')
	if area and not all(isinstance(l, list) and l for l in area):
		area = None
	alvo = m.get('alvo') or m.get('tipo') == 'rune' and m.get('grupo') == 'attack' or (
		m.get('alcance') and not m.get('direcao') and not m.get('proprio')) or (m.get('projetil') and not m.get('direcao') and not m.get('proprio'))
	if m.get('tipo') == 'rune' and m.get('grupo') != 'attack' and not m.get('projetil'):
		alvo = False
	if m.get('direcao') and area:
		a = girar180(area)  # a onda sai para baixo (o jogador olha para o sul)
		cx, cy = centro(a)
		pisos = [(x - cx, y - cy) for y, l in enumerate(a) for x, v in enumerate(l) if v == 1]
		return montar([(0, 0)] + pisos, (0, 0), None, pisos, 2)
	if alvo:
		dist = 4
		pisos = [(0, 0)]
		if area:
			cx, cy = centro(area)
			pisos = [(x - cx, y - cy) for y, l in enumerate(area) for x, v in enumerate(l) if v]
		pisos = [(dist + x, y) for x, y in pisos]
		return montar([(0, 0), (dist, 0)] + pisos, (0, 0), (dist, 0), pisos, 1)
	if area:
		cx, cy = centro(area)
		pisos = [(x - cx, y - cy) for y, l in enumerate(area) for x, v in enumerate(l) if v]
		return montar(pisos + [(0, 0)], (0, 0), None, pisos, 2)
	return montar([(0, 0)], (0, 0), None, [(0, 0)], 2)


def montar(todos, jogador, alvo, pisos, direcao):
	minx = min(x for x, _ in todos) - 1
	miny = min(y for _, y in todos) - 1
	maxx = max(x for x, _ in todos) + 1
	maxy = max(y for _, y in todos) + 1
	if maxx - minx < 2:
		minx, maxx = minx - 1, maxx + 1
	desl = lambda p: (p[0] - minx, p[1] - miny)  # noqa: E731
	return {'w': maxx - minx + 1, 'h': maxy - miny + 1, 'jogador': desl(jogador), 'alvo': desl(alvo) if alvo else None,
		'pisos': [desl(p) for p in pisos], 'direcao': direcao}


EF_PADRAO = {'healing': 'CONST_ME_MAGIC_BLUE', 'support': 'CONST_ME_MAGIC_GREEN', 'attack': 'CONST_ME_HITAREA'}


def animar(s, m, nomes, caminho):
	c = cena(m)
	ef = m.get('efeito')
	if not ef or ef not in s.efeitos:
		ef = nomes.get(EF_PADRAO.get(m.get('grupo'), 'CONST_ME_MAGIC_BLUE'))
	pr = m.get('projetil') if m.get('projetil') in s.projeteis else None
	vocs = m.get('vocs') or ['none']
	look, cores = LOOKS[vocs[0]]
	W, H = c['w'] * T, c['h'] * T
	fundo = Image.new('RGBA', (W, H), (0, 0, 0, 255))
	chao = s.item(PISO)
	for y in range(c['h']):
		for x in range(c['w']):
			fundo.alpha_composite(chao, (x * T, y * T))

	def criatura(img, im, pos):
		w, h = im.size
		img.alpha_composite(im, (pos[0] * T - (w - T), pos[1] * T - (h - T)))

	jogador = s.roupa(look, cores, c['direcao'])
	alvo = s.roupa(ALVO_LOOK, (0, 0, 0, 0), 3) if c['alvo'] and ALVO_LOOK in s.roupas else None

	def base():
		img = fundo.copy()
		criatura(img, jogador, c['jogador'])
		if alvo:
			criatura(img, alvo, c['alvo'])
		return img

	quadros = [base()]
	# projetil: do jogador ate o alvo
	if pr and c['alvo']:
		(x0, y0), (x1, y1) = c['jogador'], c['alvo']
		passos = max(4, abs(x1 - x0) * 3)
		im = s.projetil(pr, x1 - x0, y1 - y0)
		for i in range(1, passos):
			f = base()
			px = x0 * T + (x1 - x0) * T * i / passos
			py = y0 * T + (y1 - y0) * T * i / passos
			w, h = im.size
			f.alpha_composite(im, (int(px) - (w - T), int(py) - (h - T)))
			quadros.append(f)
	n = max(1, s.quadros_efeito(ef))
	repetir = 1 if n >= 6 else (2 if n >= 3 else 4)
	for i in range(n * repetir):
		f = base()
		for (x, y) in sorted(c['pisos'], key=lambda p: (p[1], p[0])):
			im = s.efeito(ef, i, x, y)
			if im:
				w, h = im.size
				f.alpha_composite(im, (x * T - (w - T), y * T - (h - T)))
		quadros.append(f)
	quadros.append(base())
	# uma paleta so para todos os quadros: o GIF guarda so o que muda de um quadro para o outro
	rgb = [q.convert('RGB') for q in quadros]
	amostra = rgb[::max(1, len(rgb) // 8)]
	mosaico = Image.new('RGB', (W, H * len(amostra)))
	for i, q in enumerate(amostra):
		mosaico.paste(q, (0, H * i))
	paleta = mosaico.quantize(255, dither=Image.Dither.NONE)
	pal = [q.quantize(palette=paleta, dither=Image.Dither.NONE) for q in rgb]
	duracoes = [MS] * len(pal)
	duracoes[-1] = MS * 6  # pausa antes de repetir
	pal[0].save(caminho, save_all=True, append_images=pal[1:], duration=duracoes, loop=0, optimize=False)
	return W, H


# ------------------------------------------------------------------ principal
def descricao(m):
	partes = []
	if m['cat'] == 'runa':
		partes.append('Runa' + (' de alvo' if m.get('alvo') else (' em área' if m.get('area') else '')))
	elif m.get('direcao') and m.get('area'):
		partes.append('Ataque em área à frente')
	elif m.get('alcance') or m.get('alvo'):
		partes.append('No alvo' + (' (alcance %d)' % m['alcance'] if m.get('alcance') else ''))
	elif m.get('area') and m['cat'] == 'ataque':
		partes.append('Ataque em área em volta')
	return ', '.join(partes)


def main():
	graficos15 = len(sys.argv) >= 4 and os.path.isdir(sys.argv[1])
	if len(sys.argv) < 5 and not graficos15:
		print(__doc__)
		sys.exit(1)
	if graficos15:
		dat, (folha_icones, spells_lua), spr = sys.argv[1], sys.argv[2:4], None
	else:
		dat, spr, folha_icones, spells_lua = sys.argv[1:5]
	os.makedirs(SAIDA + '/img', exist_ok=True)
	for f in glob.glob(SAIDA + '/img/*'):
		os.remove(f)
	consts, nomes = constantes()
	xml, revs = ler_magias(consts)
	# valores calculados a partir de configuracoes do servidor chegam como texto: viram numero (ou 0)
	for _m in xml + revs:
		for _k in ('level', 'mana', 'ml', 'alma', 'cooldown', 'alcance', 'runa', 'cargas'):
			try:
				_m[_k] = int(float(_m.get(_k, 0) or 0))
			except (TypeError, ValueError):
				_m[_k] = 0
	os.remove(consts)

	# runas: junta a runa (uso) com a magia que conjura (palavras, mana, alma)
	conjura = {m['nome'].lower(): m for m in xml + revs if m['tipo'] == 'instant'}
	magias = []
	usadas = set()
	for m in xml + revs:
		if m['tipo'] == 'rune':
			c = conjura.get(m['nome'].lower())
			if c:
				usadas.add(id(c))
				m['palavras'] = c.get('palavras', '')
				m['mana'] = c.get('mana', 0)
				m['alma'] = c.get('alma', 0)
				m['nivelConjurar'] = c.get('level', 0)
				m['vocacoes'] = c.get('vocacoes', [])
			magias.append(m)
	vistas = set()
	for m in revs + xml:
		if m['tipo'] == 'instant' and id(m) not in usadas:
			chave = (m.get('palavras') or m.get('nome')).lower()
			if chave in vistas:
				continue
			vistas.add(chave)
			magias.append(m)

	if graficos15:
		from sprites15 import SpritesMagia15
		s = SpritesMagia15(dat)
	else:
		s = SpritesMagia(dat, spr)
	icones = Image.open(folha_icones).convert('RGBA')
	n_icones = icones.width // T
	por_palavras = icones_cliente(spells_lua)
	dados = []
	# magias internas do Canary (sem palavras de verdade, ex.: '#####462') nao sao do jogador
	magias = [m for m in magias if m['tipo'] == 'rune' or not (m.get('palavras') or '').strip().startswith('#')]
	for n, m in enumerate(sorted(magias, key=lambda m: (m.get('level', 0), m['nome']))):
		vocs = sorted({BASE.get(v, 'none') for v in m.get('vocacoes', [])}, key=ORDEM_VOC.index)
		m['vocs'] = vocs
		palavras = (m.get('palavras') or '').strip()
		if m['tipo'] == 'rune':
			cat = 'runa'
		elif m.get('grupo') == 'healing':
			cat = 'cura'
		elif m.get('grupo') == 'attack':
			cat = 'ataque'
		elif re.match(r'^(adori|adevo|adana|adura|adeta|adito|exevo con|exevo gran con|exevo mas san|exevo pan)\b', palavras) and 'conjure' in m['nome'].lower() or 'rune' in m['nome'].lower() and palavras.startswith('ad'):
			cat = 'conjurar'
		else:
			cat = 'suporte'
		if m['nome'].lower().startswith('conjure'):
			cat = 'conjurar'
		m['cat'] = cat
		base_arq = 'm%03d' % n
		# icone
		icone = None
		if m['tipo'] == 'rune' and m.get('runa'):
			im = s.item(m['runa'])
			if im.getpixel((0, 0))[:3] != (255, 0, 255):
				icone = im
		cid = por_palavras.get(palavras.lower())
		if icone is None and cid is not None and cid < n_icones:
			icone = icones.crop((cid * T, 0, cid * T + T, T))
		if icone is None:
			ef = m.get('efeito') if m.get('efeito') in s.efeitos else nomes.get(EF_PADRAO.get(m.get('grupo'), 'CONST_ME_MAGIC_BLUE'))
			q = s.quadros_efeito(ef)
			icone = Image.new('RGBA', (T, T), (24, 18, 30, 255))
			e = s.efeito(ef, q // 2, 0, 0)
			if e:
				e = e.resize((T, T), Image.LANCZOS) if e.size != (T, T) else e
				icone.alpha_composite(e)
		icone.save('%s/img/%s.png' % (SAIDA, base_arq), optimize=True)
		w, h = animar(s, m, nomes, '%s/img/%s.gif' % (SAIDA, base_arq))
		d = {'n': m['nome'], 'p': palavras, 'c': cat, 'v': vocs, 'l': m.get('level', 0), 'm': m.get('mana', 0),
			'i': base_arq, 'w': w, 'h': h}
		if m.get('ml'):
			d['ml'] = m['ml']
		if m.get('alma'):
			d['s'] = m['alma']
		if m.get('cooldown'):
			d['cd'] = round(m['cooldown'] / 1000, 1)
		if m.get('premium'):
			d['pr'] = 1
		if m['arquivo'] == EXCLUSIVAS:
			d['x'] = 1
		if m.get('cargas'):
			d['cg'] = m['cargas']
		if m.get('nivelConjurar'):
			d['lc'] = m['nivelConjurar']
		el = ELEMENTOS.get(m.get('dano', ''))
		if el:
			d['e'] = el
		desc = descricao(m)
		if desc:
			d['d'] = desc
		dados.append(d)
	with open(SAIDA + '/dados.js', 'w', encoding='utf-8') as f:
		f.write('window.FOLGA_MAGIAS = ')
		json.dump(dados, f, ensure_ascii=False, separators=(',', ':'))
		f.write(';\n')
	tam = sum(os.path.getsize(f) for f in glob.glob(SAIDA + '/img/*'))
	print('%d magias (%d runas), imagens: %.1f MB' % (len(dados), sum(1 for d in dados if d['c'] == 'runa'), tam / 1048576))


if __name__ == '__main__':
	main()
