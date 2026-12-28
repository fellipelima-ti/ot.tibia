#!/usr/bin/env python3
"""
FolgaOt - video de divulgacao com narracao e legenda, montado com os graficos do Tibia 15.25.

Cada cena tem um titulo, a fala da narracao e um desenho feito com os graficos do jogo (monstros com as cores da roupa,
itens, o banner do site). A narracao sai do Piper (voz em portugues .onnx); a duracao de cada cena acompanha a fala.
A legenda vai na imagem e tambem num arquivo .srt ao lado do .mp4.

Uso (na pasta do servidor):
  python3 tools/video_divulgacao.py <pasta 1525> <voz.onnx> <saida.mp4> [horizontal|vertical]
    <pasta 1525>: os graficos do cliente (data/things/1525, montados pelo cliente/montar-cliente.sh)
    horizontal = 1920x1080 (YouTube), vertical = 1080x1920 (Reels, TikTok, Shorts)
Precisa de: python3-pil, numpy, ffmpeg e o piper (pip install piper-tts). Fontes: FOLGAOT_FONTES=<pasta com
Cinzel.ttf e OpenSans.ttf> (sem elas usa a DejaVu).
"""
import json
import math
import os
import re
import subprocess
import sys
import tempfile
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, 'tools'))
from gerar_imagens_site import Graficos, roupa  # noqa: E402

FPS = 30
DOURADO = (224, 170, 72)
VERMELHO = (196, 35, 27)
TEXTO = (240, 232, 220)

# ------------------------------------------------------------------ roteiro
# visual: intro | grade | cliente | roda | tarefas | almas | itens | eventos | pvp | fim
CENAS = [
	{'titulo': '', 'visual': 'intro',
	 'fala': 'Conheça o FolgaOt: o Tibia de hoje, no clássico oito ponto sessenta.'},
	{'titulo': 'O mapa atual inteiro', 'visual': 'grade',
	 'fala': 'O mapa atual completo, com as cidades, as hunts, as quests e os monstros com a aparência original.'},
	{'titulo': 'Cliente próprio', 'visual': 'cliente',
	 'fala': 'Um cliente próprio, com os gráficos do Tibia quinze, que se atualiza sozinho. E agora também no celular.'},
	{'titulo': 'Wheel of Destiny', 'visual': 'roda',
	 'fala': 'Evolua o seu personagem na Wheel of Destiny, com gemas, revelações e magias mais fortes.'},
	{'titulo': 'Task Board e Prey', 'visual': 'tarefas',
	 'fala': 'Tarefas do dia e da semana no Task Board, Prey, Bestiário e Charms: cada caçada rende mais.'},
	{'titulo': 'Soul Pit', 'visual': 'almas',
	 'fala': 'Enfrente a alma das criaturas no Soul Pit e ganhe experiência extra contra elas para sempre.'},
	{'titulo': 'Forja, imbuements e loot', 'visual': 'itens',
	 'fala': 'Forja, imbuements, mercado e a LootFOC, uma bolsa que não pesa, com mais de mil espaços.'},
	{'titulo': 'Eventos todo dia', 'visual': 'eventos',
	 'fala': 'Todo dia um monstro e um boss em destaque, invasões às quinze e às vinte e uma horas, e experiência extra no fim de semana.'},
	{'titulo': 'Guerras e Assistente', 'visual': 'pvp',
	 'fala': 'Guerras de guild com placar, rankings, e o Assistente: o único bot permitido, já dentro do cliente.'},
	{'titulo': '', 'visual': 'fim',
	 'fala': 'Crie a sua conta grátis em folgaot ponto tech e venha jogar com a gente!'},
]
# como a legenda escreve o que a narracao fala por extenso
LEGENDA = {'oito ponto sessenta': '8.60', 'Tibia quinze': 'Tibia 15', 'às quinze e às vinte e uma horas': 'às 15h e às 21h',
	'folgaot ponto tech': 'folgaot.tech'}

MONSTROS_GRADE = ['Demon', 'Dragon Lord', 'Hydra', 'Juggernaut', 'Grim Reaper', 'Gorerilla', 'Behemoth', 'Medusa',
	'Undead Dragon', 'Werelion', 'Warlock', 'Knowledge Elemental']


# ------------------------------------------------------------------ utilidades
def fonte(nome, tam):
	pasta = os.environ.get('FOLGAOT_FONTES', '')
	caminho = os.path.join(pasta, nome)
	if pasta and os.path.isfile(caminho):
		f = ImageFont.truetype(caminho, tam)
		try:
			f.set_variation_by_axes([800 if 'Cinzel' in nome else 650] + ([100] if 'OpenSans' in nome else []))
		except Exception:
			pass
		return f
	return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf' if 'Cinzel' in nome else
		'/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', tam)


def ampliar(img, fator):
	return img.resize((img.width * fator, img.height * fator), Image.NEAREST)


def aparar(img):
	caixa = img.getbbox()
	return img.crop(caixa) if caixa else img


def sombra(img, raio=10, cor=(0, 0, 0, 200)):
	"""imagem com sombra suave em volta (para os desenhos se destacarem do fundo)"""
	m = raio * 2
	base = Image.new('RGBA', (img.width + m * 2, img.height + m * 2), (0, 0, 0, 0))
	alfa = img.split()[3].point(lambda a: 255 if a > 0 else 0)
	s = Image.new('RGBA', img.size, cor)
	s.putalpha(alfa.point(lambda a: a * cor[3] // 255))
	base.paste(s, (m, m), s)
	base = base.filter(ImageFilter.GaussianBlur(raio))
	base.alpha_composite(img, (m, m))
	return base


def texto_centro(d, xy, txt, f, cor, contorno=3):
	d.text(xy, txt, font=f, fill=cor, anchor='mm', stroke_width=contorno, stroke_fill=(0, 0, 0))


def legenda_texto(t):
	for a, b in LEGENDA.items():
		t = t.replace(a, b)
	return t


def pedacos(fala, maximo):
	"""divide a legenda em pedacos de ate `maximo` letras, quebrando nas palavras"""
	palavras, linhas, atual = fala.split(), [], ''
	for p in palavras:
		if atual and len(atual) + 1 + len(p) > maximo:
			linhas.append(atual)
			atual = p
		else:
			atual = (atual + ' ' + p).strip()
	if atual:
		linhas.append(atual)
	return linhas


# ------------------------------------------------------------------ narracao
def narrar(voz, cenas, pasta):
	for i, c in enumerate(cenas):
		arq = os.path.join(pasta, 'fala%02d.wav' % i)
		subprocess.run([sys.executable, '-m', 'piper', '-m', voz, '-f', arq], input=c['fala'].encode('utf-8'),
			check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
		with wave.open(arq) as w:
			c['taxa'] = w.getframerate()
			c['audio'] = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
		c['fala_s'] = len(c['audio']) / c['taxa']
		c['dur'] = c['fala_s'] + (1.4 if c['visual'] in ('intro', 'fim') else 0.9)


def trilha(total, taxa):
	"""fundo musical suave: acordes de seno com volume baixo, trocando a cada 4 s"""
	t = np.arange(int(total * taxa)) / taxa
	acordes = [(110.0, 164.8, 220.0, 261.6), (98.0, 146.8, 196.0, 246.9), (87.3, 130.8, 174.6, 220.0), (98.0, 146.8, 196.0, 293.7)]
	som = np.zeros_like(t)
	for i, ac in enumerate(acordes * int(total / 16 + 2)):
		ini, fim = i * 4.0, i * 4.0 + 4.6
		jan = (t >= ini) & (t < fim)
		if not jan.any():
			break
		tt = t[jan] - ini
		env = np.minimum(1, tt / 1.2) * np.minimum(1, (fim - ini - tt) / 1.2)
		for f in ac:
			som[jan] += np.sin(2 * math.pi * f * tt) * env * 0.25
	som *= 0.05
	som *= np.minimum(1, t / 2) * np.minimum(1, (total - t) / 2.5)
	return som


def montar_audio(cenas, arq):
	taxa = cenas[0]['taxa']
	total = sum(c['dur'] for c in cenas)
	saida = trilha(total, taxa)
	ini = 0.0
	for c in cenas:
		c['ini'] = ini
		p = int((ini + 0.35) * taxa)
		saida[p:p + len(c['audio'])] += c['audio'][:max(0, len(saida) - p)]
		ini += c['dur']
	saida = np.clip(saida, -1, 1)
	with wave.open(arq, 'wb') as w:
		w.setnchannels(1)
		w.setsampwidth(2)
		w.setframerate(taxa)
		w.writeframes((saida * 32767).astype(np.int16).tobytes())
	return total


# ------------------------------------------------------------------ desenhos de cada cena
class Desenhista:
	def __init__(self, g, W, H, looks):
		self.g, self.W, self.H, self.looks = g, W, H, looks
		self.vertical = H > W
		self.u = min(W, H) / 1080  # unidade de tamanho

	def monstro(self, nome, fator):
		lk = self.looks.get(nome)
		if not lk:
			return None
		img = roupa(self.g, lk.get('lookType', 0), [lk.get('lookHead', 0), lk.get('lookBody', 0), lk.get('lookLegs', 0), lk.get('lookFeet', 0)])
		return sombra(ampliar(aparar(img), fator)) if img else None

	def item(self, iid, fator):
		img = self.g.item(iid)
		return sombra(ampliar(aparar(img), fator)) if img else None

	def roupa_jogador(self, look, cores, fator):
		img = roupa(self.g, look, cores)
		return sombra(ampliar(aparar(img), fator)) if img else None

	def cartao(self, w, h, cor=VERMELHO):
		c = Image.new('RGBA', (w, h), (0, 0, 0, 0))
		d = ImageDraw.Draw(c)
		d.rounded_rectangle((0, 0, w - 1, h - 1), radius=int(14 * self.u), fill=(23, 17, 15, 225), outline=(61, 29, 22, 255), width=2)
		d.rectangle((int(14 * self.u), 0, w - int(14 * self.u), int(5 * self.u)), fill=cor)
		return c

	# cada metodo devolve uma lista de (imagem, (cx, cy), flutuar)
	def grade(self):
		W, H, u = self.W, self.H, self.u
		cols = 3 if self.vertical else 6
		fator = 4
		itens = []
		for i, nome in enumerate(MONSTROS_GRADE):
			img = self.monstro(nome, fator)
			if img is None:
				continue
			col, lin = i % cols, i // cols
			linhas = math.ceil(len(MONSTROS_GRADE) / cols)
			cx = W * (col + 0.5) / cols
			cy = H * (0.48 if self.vertical else 0.5) + (lin - (linhas - 1) / 2) * (300 * u if self.vertical else 270 * u)
			itens.append((img, (cx, cy), i))
		return itens

	def cliente(self):
		W, H, u = self.W, self.H, self.u
		logo = Image.open(os.path.join(RAIZ, 'cliente/data/images/folgaot_logo.png')).convert('RGBA')
		lw = int(W * (0.8 if self.vertical else 0.45))
		logo = logo.resize((lw, int(logo.height * lw / logo.width)), Image.LANCZOS)
		icone = Image.open(os.path.join(RAIZ, 'site/icone/favicon.png')).convert('RGBA').resize((int(170 * u), int(170 * u)), Image.LANCZOS)
		# celular desenhado com o icone do app na tela
		cw, ch = int(230 * u), int(420 * u)
		cel = Image.new('RGBA', (cw, ch), (0, 0, 0, 0))
		d = ImageDraw.Draw(cel)
		d.rounded_rectangle((0, 0, cw - 1, ch - 1), radius=int(34 * u), fill=(12, 10, 10, 255), outline=DOURADO, width=int(5 * u))
		d.rounded_rectangle((int(14 * u), int(40 * u), cw - int(14 * u), ch - int(40 * u)), radius=int(10 * u), fill=(40, 16, 14, 255))
		cel.alpha_composite(icone, ((cw - icone.width) // 2, (ch - icone.height) // 2 - int(20 * u)))
		f = fonte('OpenSans.ttf', int(30 * u))
		ImageDraw.Draw(cel).text((cw // 2, ch - int(95 * u)), 'FolgaOt', font=f, fill=TEXTO, anchor='mm')
		if self.vertical:
			return [(sombra(logo), (W / 2, H * 0.36), 0), (sombra(cel), (W / 2, H * 0.6), 1)]
		return [(sombra(logo), (W * 0.36, H * 0.5), 0), (sombra(cel), (W * 0.76, H * 0.5), 1)]

	def roda(self):
		W, H, u = self.W, self.H, self.u
		r = int(330 * u)
		img = Image.new('RGBA', (r * 2 + 20, r * 2 + 20), (0, 0, 0, 0))
		d = ImageDraw.Draw(img)
		cores = [(60, 170, 80), (200, 50, 40), (60, 120, 210), (150, 70, 190)]
		c = r + 10
		aneis = [(0.25, 0.5, 2), (0.5, 0.75, 3), (0.75, 1.0, 4)]
		for anel, (ri, ro, n) in reversed(list(enumerate(aneis))):
			for q in range(4):
				for fat in range(n):
					a0 = q * 90 + fat * 90 / n + 1.5
					a1 = q * 90 + (fat + 1) * 90 / n - 1.5
					cor = tuple(int(x * (0.5 + 0.2 * anel)) for x in cores[q])
					d.pieslice((c - ro * r, c - ro * r, c + ro * r, c + ro * r), a0 - 90, a1 - 90, fill=cor + (255,))
			d.ellipse((c - (ri + 0.012) * r, c - (ri + 0.012) * r, c + (ri + 0.012) * r, c + (ri + 0.012) * r), fill=(20, 14, 12, 255))
		d.ellipse((c - 0.22 * r, c - 0.22 * r, c + 0.22 * r, c + 0.22 * r), fill=(35, 24, 18, 255), outline=DOURADO, width=int(5 * u))
		d.ellipse((c - r, c - r, c + r, c + r), outline=DOURADO, width=int(6 * u))
		pos = (W / 2, H * 0.5) if self.vertical else (W * 0.5, H * 0.52)
		return [(sombra(img, 16), pos, 0)]

	def tarefas(self):
		W, H, u = self.W, self.H, self.u
		lista = [('Hydra', 'Prata', (190, 190, 200), '0/120'), ('Grim Reaper', 'Ouro', DOURADO, '87/200'), ('Juggernaut', 'Normal', VERMELHO, '0/90')]
		itens = []
		fv = fonte('OpenSans.ttf', int(34 * u))
		for i, (nome, rar, cor, prog) in enumerate(lista):
			cw, ch = int(360 * u), int(440 * u)
			c = self.cartao(cw, ch, cor)
			m = self.monstro(nome, 4)
			if m:
				c.alpha_composite(m, ((cw - m.width) // 2, max(0, int(175 * u) - m.height // 2)))
			d = ImageDraw.Draw(c)
			d.text((cw // 2, int(345 * u)), nome, font=fv, fill=DOURADO, anchor='mm')
			d.text((cw // 2, int(395 * u)), prog + ' · ' + rar, font=fonte('OpenSans.ttf', int(28 * u)), fill=TEXTO, anchor='mm')
			if self.vertical:
				c = c.resize((int(cw * 0.8), int(ch * 0.8)), Image.LANCZOS)
				pos = (W * (0.3 if i != 1 else 0.7), H * (0.3 + 0.18 * i))
			else:
				pos = (W * (0.27 + 0.23 * i), H * 0.5)
			itens.append((c, pos, i))
		return itens

	def almas(self):
		W, H, u = self.W, self.H, self.u
		itens = []
		m = self.monstro('Demon', 6)
		if m:
			# alma: o monstro azulado e meio transparente, com brilho
			r, g, b, a = m.split()
			alma = Image.merge('RGBA', (r.point(lambda x: x // 3), g.point(lambda x: min(255, x // 2 + 60)), b.point(lambda x: min(255, x + 90)),
				a.point(lambda x: x * 3 // 4)))
			brilho = alma.filter(ImageFilter.GaussianBlur(18))
			brilho.alpha_composite(alma)
			itens.append((brilho, (W / 2, H * (0.38 if self.vertical else 0.4)), 0))
		cores = [47384, 47381, 47385]
		for i, iid in enumerate(cores):
			img = self.item(iid, 6)
			if img:
				y = H * (0.66 if self.vertical else 0.7)
				itens.append((img, (W / 2 + (i - 1) * 260 * u, y), i + 1))
		return itens

	def itens(self):
		W, H, u = self.W, self.H, self.u
		lista = [(25175, 'Imbuing shrine'), (37110, 'Exalted core'), (53074, 'LootFOC'), (28552, 'Exercise sword'), (7643, 'Poções'), (3043, 'Crystal coin')]
		cols = 2 if self.vertical else 3
		itens = []
		f = fonte('OpenSans.ttf', int(30 * u))
		for i, (iid, nome) in enumerate(lista):
			img = self.item(iid, 4)
			if img is None:
				continue
			cw, ch = int(320 * u), int(260 * u)
			c = self.cartao(cw, ch, DOURADO if nome == 'LootFOC' else VERMELHO)
			fx = min(1, (cw - 20) / img.width, (ch - 80 * u) / img.height)
			if fx < 1:
				img = img.resize((int(img.width * fx), int(img.height * fx)), Image.NEAREST)
			c.alpha_composite(img, ((cw - img.width) // 2, max(0, int(110 * u) - img.height // 2)))
			ImageDraw.Draw(c).text((cw // 2, int(220 * u)), nome, font=f, fill=DOURADO, anchor='mm')
			col, lin = i % cols, i // cols
			linhas = math.ceil(len(lista) / cols)
			if self.vertical:
				pos = (W * (col + 0.5) / cols, H * 0.49 + (lin - (linhas - 1) / 2) * 300 * u)
			else:
				pos = (W * (0.27 + 0.23 * col), H * 0.47 + (lin - (linhas - 1) / 2) * 280 * u)
			itens.append((c, pos, i))
		return itens

	def eventos(self):
		W, H, u = self.W, self.H, self.u
		itens = []
		f1, f2 = fonte('OpenSans.ttf', int(28 * u)), fonte('Cinzel.ttf', int(40 * u))
		for i, (nome, rot) in enumerate([('Blood Beast', 'Monstro do dia'), ('Ancient Lion Knight', 'Boss do dia')]):
			cw, ch = int(440 * u), int(380 * u)
			c = self.cartao(cw, ch, DOURADO if i == 0 else VERMELHO)
			m = self.monstro(nome, 4)
			if m:
				c.alpha_composite(m, ((cw - m.width) // 2, max(0, int(150 * u) - m.height // 2)))
			d = ImageDraw.Draw(c)
			d.text((cw // 2, int(276 * u)), rot.upper(), font=f1, fill=TEXTO, anchor='mm')
			d.text((cw // 2, int(320 * u)), nome, font=fonte('Cinzel.ttf', int(30 * u)), fill=DOURADO, anchor='mm')
			pos = (W / 2, H * (0.27 + 0.23 * i)) if self.vertical else (W * (0.3 + 0.4 * i), H * 0.4)
			itens.append((c, pos, i))
		faixa = Image.new('RGBA', (int((900 if not self.vertical else 940) * u), int(110 * u)), (0, 0, 0, 0))
		d = ImageDraw.Draw(faixa)
		d.rounded_rectangle((0, 0, faixa.width - 1, faixa.height - 1), radius=int(20 * u), fill=(60, 14, 10, 230), outline=DOURADO, width=2)
		d.text((faixa.width // 2, faixa.height // 2), 'Invasões 15h e 21h  ·  +50% XP no fim de semana', font=fonte('OpenSans.ttf', int(34 * u)),
			fill=TEXTO, anchor='mm')
		itens.append((faixa, (W / 2, H * (0.68 if self.vertical else 0.69)), 2))
		return itens

	def pvp(self):
		W, H, u = self.W, self.H, self.u
		itens = []
		a = self.roupa_jogador(131, [95, 94, 94, 115], 7)  # knight
		b = self.roupa_jogador(130, [114, 76, 76, 114], 7)  # mage
		f = fonte('Cinzel.ttf', int(70 * u))
		placar = Image.new('RGBA', (int(380 * u), int(150 * u)), (0, 0, 0, 0))
		d = ImageDraw.Draw(placar)
		d.rounded_rectangle((0, 0, placar.width - 1, placar.height - 1), radius=int(18 * u), fill=(23, 17, 15, 235), outline=DOURADO, width=3)
		d.text((placar.width // 2, placar.height // 2), '7  x  5', font=f, fill=DOURADO, anchor='mm')
		if self.vertical:
			if a: itens.append((a, (W * 0.27, H * 0.42), 0))
			if b: itens.append((b.transpose(Image.FLIP_LEFT_RIGHT), (W * 0.73, H * 0.42), 1))
			itens.append((placar, (W / 2, H * 0.6), 2))
		else:
			if a: itens.append((a, (W * 0.26, H * 0.5), 0))
			if b: itens.append((b.transpose(Image.FLIP_LEFT_RIGHT), (W * 0.74, H * 0.5), 1))
			itens.append((placar, (W / 2, H * 0.5), 2))
		return itens

	def fim(self):
		W, H, u = self.W, self.H, self.u
		logo = Image.open(os.path.join(RAIZ, 'cliente/data/images/folgaot_logo.png')).convert('RGBA')
		lw = int(W * (0.85 if self.vertical else 0.5))
		logo = logo.resize((lw, int(logo.height * lw / logo.width)), Image.LANCZOS)
		site = Image.new('RGBA', (int(760 * u), int(150 * u)), (0, 0, 0, 0))
		d = ImageDraw.Draw(site)
		d.rounded_rectangle((0, 0, site.width - 1, site.height - 1), radius=int(26 * u), fill=VERMELHO + (255,), outline=DOURADO, width=4)
		d.text((site.width // 2, site.height // 2), 'folgaot.tech', font=fonte('Cinzel.ttf', int(76 * u)), fill=(255, 245, 225), anchor='mm')
		sub = Image.new('RGBA', (int(900 * u), int(70 * u)), (0, 0, 0, 0))
		ImageDraw.Draw(sub).text((sub.width // 2, sub.height // 2), 'Conta grátis · Windows e Android', font=fonte('OpenSans.ttf', int(40 * u)),
			fill=TEXTO, anchor='mm', stroke_width=2, stroke_fill=(0, 0, 0))
		return [(sombra(logo), (W / 2, H * (0.3 if self.vertical else 0.27)), 0), (sombra(site), (W / 2, H * (0.5 if self.vertical else 0.52)), 1),
			(sub, (W / 2, H * (0.58 if self.vertical else 0.65)), 2)]

	def intro(self):
		W, H = self.W, self.H
		ban = Image.open(os.path.join(RAIZ, 'site/templates/folgaot/images/topo.jpg')).convert('RGBA')
		lw = int(W * (1.0 if not self.vertical else 1.75))
		ban = ban.resize((lw, int(ban.height * lw / ban.width)), Image.LANCZOS)
		if self.vertical:  # corta as laterais: o logo fica no meio do banner
			x = (ban.width - W) // 2
			ban = ban.crop((x, 0, x + W, ban.height))
		return [(ban, (W / 2, H * (0.42 if self.vertical else 0.45)), 0)]


# ------------------------------------------------------------------ montagem
def main():
	if len(sys.argv) < 4:
		print(__doc__)
		sys.exit(1)
	pasta, voz, saida = sys.argv[1], sys.argv[2], sys.argv[3]
	formato = sys.argv[4] if len(sys.argv) > 4 else 'horizontal'
	W, H = (1080, 1920) if formato == 'vertical' else (1920, 1080)
	looks = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'video_looks.json')))
	g = Graficos(pasta)
	ds = Desenhista(g, W, H, looks)
	u = ds.u
	tmp = tempfile.mkdtemp(prefix='folgaot_video_')
	cenas = [dict(c) for c in CENAS]
	narrar(voz, cenas, tmp)
	audio = os.path.join(tmp, 'audio.wav')
	total = montar_audio(cenas, audio)

	# fundo: imagem do cliente, desfocada e escura, um pouco maior para dar movimento
	fundo = Image.open(os.path.join(RAIZ, 'cliente/data/images/background.png')).convert('RGB')
	escala = max(W * 1.15 / fundo.width, H * 1.15 / fundo.height)
	fundo = fundo.resize((int(fundo.width * escala), int(fundo.height * escala)), Image.LANCZOS).filter(ImageFilter.GaussianBlur(14))
	fundo = Image.blend(fundo, Image.new('RGB', fundo.size, (8, 4, 4)), 0.72)

	ftit = fonte('Cinzel.ttf', int(84 * u) if formato == 'vertical' else int(78 * u))
	fleg = fonte('OpenSans.ttf', int(46 * u) if formato == 'vertical' else int(44 * u))
	maxleg = 30 if formato == 'vertical' else 52
	srt, nsrt = [], 1
	for c in cenas:
		c['desenhos'] = getattr(ds, c['visual'])()
		# legenda: pedacos proporcionais ao tamanho do texto dentro do tempo da fala
		txt = legenda_texto(c['fala'])
		pz = pedacos(txt, maxleg * 2)
		tot = sum(len(p) for p in pz)
		t0 = c['ini'] + 0.35
		c['legendas'] = []
		for p in pz:
			dur = c['fala_s'] * len(p) / tot
			linhas = pedacos(p, maxleg)
			img = Image.new('RGBA', (W, int(len(linhas) * 62 * u + 30 * u)), (0, 0, 0, 0))
			d = ImageDraw.Draw(img)
			for k, l in enumerate(linhas):
				lw = d.textlength(l, font=fleg)
				y = int(15 * u + k * 62 * u)
				d.rounded_rectangle((W / 2 - lw / 2 - 18 * u, y - 4 * u, W / 2 + lw / 2 + 18 * u, y + 58 * u), radius=int(10 * u), fill=(0, 0, 0, 170))
				d.text((W / 2, y + 27 * u), l, font=fleg, fill=(255, 255, 255), anchor='mm')
			c['legendas'].append((t0, t0 + dur, img))
			def hms(t):
				return '%02d:%02d:%02d,%03d' % (t // 3600, t % 3600 // 60, t % 60, (t - int(t)) * 1000)
			srt.append('%d\n%s --> %s\n%s\n' % (nsrt, hms(t0), hms(t0 + dur), '\n'.join(linhas)))
			nsrt += 1
			t0 += dur
		if c['titulo']:
			ti = Image.new('RGBA', (W, int(170 * u)), (0, 0, 0, 0))
			d = ImageDraw.Draw(ti)
			# titulo largo demais (na vertical): diminui a fonte ate caber
			ft, tam = ftit, ftit.size
			while d.textlength(c['titulo'], font=ft) > W * 0.9 and tam > 30:
				tam -= 4
				ft = fonte('Cinzel.ttf', tam)
			texto_centro(d, (W / 2, int(80 * u)), c['titulo'], ft, DOURADO, contorno=int(4 * u))
			tw = d.textlength(c['titulo'], font=ft)
			d.rectangle((W / 2 - tw / 2, int(140 * u), W / 2 + tw / 2, int(145 * u)), fill=VERMELHO)
			c['titulo_img'] = ti
	open(os.path.splitext(saida)[0] + '.srt', 'w', encoding='utf-8').write('\n'.join(srt))

	ff = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '%dx%d' % (W, H), '-r', str(FPS),
		'-i', '-', '-i', audio, '-c:v', 'libx264', '-preset', 'medium', '-crf', '20', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k',
		'-shortest', '-movflags', '+faststart', saida], stdin=subprocess.PIPE)
	nquadros = int(total * FPS)
	yt = H * (0.1 if formato == 'vertical' else 0.06)
	yl = H * (0.83 if formato == 'vertical' else 0.84)
	for q in range(nquadros):
		t = q / FPS
		c = next(x for x in reversed(cenas) if x['ini'] <= t)
		lt = t - c['ini']
		# movimento lento do fundo
		px = (fundo.width - W) * (0.5 + 0.5 * math.sin(t / 9))
		py = (fundo.height - H) * (0.5 + 0.5 * math.cos(t / 11))
		quadro = fundo.crop((int(px), int(py), int(px) + W, int(py) + H)).convert('RGBA')
		# entrada e saida da cena
		alfa = min(1, lt / 0.45, (c['dur'] - lt) / 0.35)
		alfa = max(0, alfa)
		camada = Image.new('RGBA', (W, H), (0, 0, 0, 0))
		if c.get('titulo_img'):
			camada.alpha_composite(c['titulo_img'], (0, int(yt - 20 * u * (1 - min(1, lt / 0.5)))))
		for k, (img, (cx, cy), n) in enumerate(c['desenhos']):
			# cada desenho entra um pouco depois do outro e flutua
			atraso = 0.12 * n
			e = max(0, min(1, (lt - atraso) / 0.4))
			if e <= 0:
				continue
			dy = math.sin(t * 1.6 + n) * 6 * u - (1 - e) * 40 * u
			x, y = int(cx - img.width / 2), int(cy - img.height / 2 + dy)
			if e < 1:
				tmpimg = img.copy()
				tmpimg.putalpha(tmpimg.split()[3].point(lambda a, e=e: int(a * e)))
				camada.alpha_composite(tmpimg, (x, y)) if 0 <= x and 0 <= y and x + img.width <= W and y + img.height <= H else camada.paste(tmpimg, (x, y), tmpimg)
			else:
				camada.alpha_composite(img, (x, y)) if 0 <= x and 0 <= y and x + img.width <= W and y + img.height <= H else camada.paste(img, (x, y), img)
		if alfa < 1:
			camada.putalpha(camada.split()[3].point(lambda a: int(a * alfa)))
		quadro.alpha_composite(camada)
		for (a0, a1, img) in c['legendas']:
			if a0 <= t < a1:
				quadro.alpha_composite(img, (0, int(yl - img.height / 2)))
				break
		ff.stdin.write(quadro.convert('RGB').tobytes())
	ff.stdin.close()
	ff.wait()
	print('%s: %.1f s, %d cenas (legenda: %s)' % (saida, total, len(cenas), os.path.splitext(saida)[0] + '.srt'))


if __name__ == '__main__':
	main()
