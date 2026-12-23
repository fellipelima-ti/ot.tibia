#!/usr/bin/env python3
"""
FolgaOt - ajusta o appearances-*.dat dos graficos do Tibia 15 (pasta data/things/1525 do cliente).

Uso:
  python3 tools/ajustar_appearances.py <pasta com appearances-*.dat> semmultiuse 25060 [outros ids...]
      tira a marcacao "usar com" (multiuse) dos itens (ex.: santuario de imbuement, para o clique abrir a janela direto)
  python3 tools/ajustar_appearances.py <pasta com appearances-*.dat> desenho 53074 cliente/folgaot_sprites/mochila_lootfoc.png
      troca o desenho do item (id do cliente) por uma imagem 32x32 propria: cria uma folha de sprites nova
      (sprites-folgaot-<id>.bmp.lzma), poe no catalog-content.json e aponta o item para ela
  python3 tools/ajustar_appearances.py <pasta com appearances-*.dat> piso 479 2x2 a.png b.png c.png d.png
      troca o desenho de um piso por varias imagens 32x32 que se alternam pela posicao no mapa (aqui 2x2: a e b na
      linha de cima, c e d na de baixo), numa folha de sprites nova (sprites-folgaot-<id>.bmp.lzma)
  python3 tools/ajustar_appearances.py <pasta com appearances-*.dat> sincronizar data/items/items.otb
      deixa empilhavel / fluido / poca (as marcacoes que fazem o servidor mandar a quantidade do item) igual ao
      items.otb do servidor. Sem isso o cliente le um byte a mais ou a menos e o mapa se desencontra
      (no Tibia 15 muitos itens viraram empilhaveis, como ossos e lixo, e no 8.60 nao sao).

So usa a biblioteca padrao do Python. Pode rodar de novo: se o item ja estiver ajustado, nao muda nada.
"""
import glob
import os
import sys


def varint(b, p):
	r = s = 0
	while True:
		c = b[p]
		p += 1
		r |= (c & 0x7F) << s
		s += 7
		if c < 0x80:
			return r, p


def enc_varint(n):
	o = bytearray()
	while True:
		c = n & 0x7F
		n >>= 7
		if n:
			o.append(c | 0x80)
		else:
			o.append(c)
			return bytes(o)


def campos(b):
	"""(numero do campo, tipo, valor, bytes originais do campo inteiro)"""
	p = 0
	while p < len(b):
		ini = p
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
		yield f, t, v, b[ini:p]


def campo_bytes(f, v):
	return enc_varint(f << 3 | 2) + enc_varint(len(v)) + v


def sem_multiuse(obj):
	"""devolve o objeto sem o campo multiuse (9) dentro de flags (3), ou None se nao mudou"""
	saida = bytearray()
	mudou = False
	for f, t, v, raw in campos(obj):
		if f == 3 and t == 2:
			novo = bytearray()
			for f2, t2, v2, raw2 in campos(v):
				if f2 == 9:
					mudou = True
					continue
				novo += raw2
			saida += campo_bytes(3, bytes(novo))
		else:
			saida += raw
	return bytes(saida) if mudou else None


FLAG_EMPILHAVEL, FLAG_POCA, FLAG_FLUIDO = 6, 12, 19
GRUPO_POCA, GRUPO_FLUIDO = 11, 12


def ler_otb(caminho):
	"""{client id: marcacao esperada (6, 12, 19) ou 0 se o servidor nao manda quantidade}"""
	import struct
	d = open(caminho, 'rb').read()
	ESC, START, END = 0xFD, 0xFE, 0xFF

	def props(p):
		o = bytearray()
		while True:
			b = d[p]
			if b == ESC:
				o.append(d[p + 1])
				p += 2
			elif b in (START, END):
				return bytes(o), p
			else:
				o.append(b)
				p += 1

	p = 6
	_, p = props(p)
	esperado = {}
	while d[p] == START:
		g = d[p + 1]
		p += 2
		pr, p = props(p)
		while d[p] == START:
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
						p += 1
						break
				p += 1
		p += 1
		flags = struct.unpack('<I', pr[0:4])[0]
		i, at = 4, {}
		while i < len(pr):
			ln = struct.unpack('<H', pr[i + 1:i + 3])[0]
			at[pr[i]] = pr[i + 3:i + 3 + ln]
			i += 3 + ln
		if 0x11 not in at:
			continue
		cid = struct.unpack('<H', at[0x11])[0]
		if g == GRUPO_FLUIDO:
			quer = FLAG_FLUIDO
		elif g == GRUPO_POCA:
			quer = FLAG_POCA
		elif flags & (1 << 7):
			quer = FLAG_EMPILHAVEL
		else:
			quer = 0
		esperado.setdefault(cid, quer)
	return esperado


def sincronizar(obj, quer):
	"""devolve o objeto com as marcacoes de quantidade iguais as do servidor, ou None se ja estava igual"""
	saida = bytearray()
	mudou = False
	tem_flags = False
	for f, t, v, raw in campos(obj):
		if f == 3 and t == 2:
			tem_flags = True
			novo = bytearray()
			tem = set()
			for f2, t2, v2, raw2 in campos(v):
				if f2 in (FLAG_EMPILHAVEL, FLAG_POCA, FLAG_FLUIDO) and t2 == 0:
					if v2 and f2 != quer:
						mudou = True
						continue
					if v2:
						tem.add(f2)
				novo += raw2
			if quer and quer not in tem:
				novo += enc_varint(quer << 3) + b'\x01'
				mudou = True
			saida += campo_bytes(3, bytes(novo))
		else:
			saida += raw
	if not tem_flags and quer:
		saida += campo_bytes(3, enc_varint(quer << 3) + b'\x01')
		mudou = True
	return bytes(saida) if mudou else None


def folha_cip(pasta, rgba):
	"""folha de sprites do Tibia 15 (BMP 384x384 de 32 bits em LZMA, com o cabecalho da CipSoft) com a imagem 32x32 na 1a casa
	(rgba: bytes de uma imagem, ou lista de bytes de varias: a imagem k vai para a casa k, 12 por linha)"""
	imagens = rgba if isinstance(rgba, list) else [rgba]
	import json
	import lzma
	import struct
	cat = json.load(open(os.path.join(pasta, 'catalog-content.json')))
	modelo = next(x['file'] for x in cat if x['type'] == 'sprite' and x.get('spritetype') == 0)
	raw = open(os.path.join(pasta, modelo), 'rb').read()
	p = raw[32]
	dic = struct.unpack('<I', raw[33:37])[0]
	filtro = [{'id': lzma.FILTER_LZMA1, 'dict_size': dic, 'lc': p % 9, 'lp': (p // 9) % 5, 'pb': (p // 9) // 5}]
	bmp = lzma.decompress(raw[45:], format=lzma.FORMAT_RAW, filters=filtro)
	ini = struct.unpack('<I', bmp[10:14])[0]
	lado = 384
	px = bytearray(b'\xff\x00\xff\x00' * (lado * lado))  # magenta = transparente (BGRA)
	for k, img in enumerate(imagens):
		ox, oy = (k % 12) * 32, (k // 12) * 32
		for y in range(32):
			for x in range(32):
				r, g, b, a = img[(y * 32 + x) * 4:(y * 32 + x) * 4 + 4]
				if a < 128:
					continue
				linha = lado - 1 - (oy + y)  # o BMP guarda de baixo para cima
				o = (linha * lado + ox + x) * 4
				px[o:o + 4] = bytes((b, g, r, 255))
	novo_bmp = bmp[:ini] + bytes(px)
	novo_bmp = novo_bmp[:2] + struct.pack('<I', len(novo_bmp)) + novo_bmp[6:]
	dados = lzma.compress(novo_bmp, format=lzma.FORMAT_RAW, filters=filtro)
	corpo = bytes([p]) + struct.pack('<I', dic) + struct.pack('<Q', len(dados)) + dados
	tam = enc_varint(len(corpo))
	cab = b'\x70\x0a\xfa\x80\x24' + tam
	return b'\x00' * (32 - len(cab)) + cab + corpo


def trocar_desenho(pasta, oid, imagem):
	import json
	from PIL import Image
	im = Image.open(imagem).convert('RGBA')
	if im.size != (32, 32):
		im = im.resize((32, 32), Image.LANCZOS)
	cat_arq = os.path.join(pasta, 'catalog-content.json')
	cat = json.load(open(cat_arq))
	nome = 'sprites-folgaot-%d.bmp.lzma' % oid
	cat = [x for x in cat if x.get('file') != nome]
	primeiro = max(x['lastspriteid'] for x in cat if x['type'] == 'sprite') + 1
	open(os.path.join(pasta, nome), 'wb').write(folha_cip(pasta, im.tobytes()))
	cat.append({'type': 'sprite', 'file': nome, 'spritetype': 0, 'firstspriteid': primeiro, 'lastspriteid': primeiro + 143, 'area': 0})
	json.dump(cat, open(cat_arq, 'w'), indent=1)
	for arq in [a for a in glob.glob(os.path.join(pasta, 'appearances-*.dat')) if not a.endswith('.lzma')]:
		d = open(arq, 'rb').read()
		saida = bytearray()
		achou = False
		for f, t, v, raw in campos(d):
			if f == 1 and t == 2 and not achou:
				pid = next((v2 for f2, t2, v2, r2 in campos(v) if f2 == 1), 0)
				if pid == oid:
					obj = bytearray()
					for f2, t2, v2, r2 in campos(v):
						if f2 == 2 and t2 == 2:
							grupo = bytearray()
							for f3, t3, v3, r3 in campos(v2):
								if f3 == 3 and t3 == 2:
									info = bytearray()
									for f4, t4, v4, r4 in campos(v3):
										if f4 == 5 and t4 == 0:
											info += enc_varint(5 << 3) + enc_varint(primeiro)
										elif f4 == 5 and t4 == 2:
											n, q = 0, 0
											while q < len(v4):
												_, q = varint(v4, q)
												n += 1
											info += campo_bytes(5, enc_varint(primeiro) * n)
										else:
											info += r4
									grupo += campo_bytes(3, bytes(info))
								else:
									grupo += r3
							obj += campo_bytes(2, bytes(grupo))
						else:
							obj += r2
					saida += campo_bytes(1, bytes(obj))
					achou = True
					continue
			saida += raw
		if not achou:
			sys.exit('item %d nao encontrado no %s' % (oid, arq))
		open(arq, 'wb').write(saida)
	print('item %d com o desenho de %s (sprite %d, folha %s)' % (oid, imagem, primeiro, nome))


def trocar_piso(pasta, oid, imagens, pw, ph):
	"""troca o desenho de um piso por pw x ph imagens 32x32 que se alternam pela posicao no mapa (padrao do cliente:
	a imagem da coluna x % pw e linha y % ph); a imagem k da lista e a da coluna k % pw, linha k // pw"""
	import json
	from PIL import Image
	ims = []
	for arq in imagens:
		im = Image.open(arq).convert('RGBA')
		if im.size != (32, 32):
			im = im.resize((32, 32), Image.LANCZOS)
		ims.append(im.tobytes())
	if len(ims) != pw * ph:
		sys.exit('precisa de %d imagens (%dx%d)' % (pw * ph, pw, ph))
	cat_arq = os.path.join(pasta, 'catalog-content.json')
	cat = json.load(open(cat_arq))
	nome = 'sprites-folgaot-%d.bmp.lzma' % oid
	cat = [x for x in cat if x.get('file') != nome]
	primeiro = max(x['lastspriteid'] for x in cat if x['type'] == 'sprite') + 1
	open(os.path.join(pasta, nome), 'wb').write(folha_cip(pasta, ims))
	cat.append({'type': 'sprite', 'file': nome, 'spritetype': 0, 'firstspriteid': primeiro, 'lastspriteid': primeiro + 143, 'area': 0})
	json.dump(cat, open(cat_arq, 'w'), indent=1)
	for arq in [a for a in glob.glob(os.path.join(pasta, 'appearances-*.dat')) if not a.endswith('.lzma')]:
		d = open(arq, 'rb').read()
		saida = bytearray()
		achou = False
		for f, t, v, raw in campos(d):
			if f == 1 and t == 2 and not achou:
				pid = next((v2 for f2, t2, v2, r2 in campos(v) if f2 == 1), 0)
				if pid == oid:
					obj = bytearray()
					for f2, t2, v2, r2 in campos(v):
						if f2 == 2 and t2 == 2:
							grupo = bytearray()
							for f3, t3, v3, r3 in campos(v2):
								if f3 == 3 and t3 == 2:
									info = bytearray()
									for f4, t4, v4, r4 in campos(v3):
										if f4 == 1 and t4 == 0:
											info += enc_varint(1 << 3) + enc_varint(pw)
										elif f4 == 2 and t4 == 0:
											info += enc_varint(2 << 3) + enc_varint(ph)
										elif f4 == 5:
											continue  # os ids dos sprites vao todos juntos depois
										else:
											info += r4
									# ids dos sprites (um por imagem), logo depois dos tamanhos
									ids = b''.join(enc_varint(5 << 3) + enc_varint(primeiro + k) for k in range(pw * ph))
									grupo += campo_bytes(3, _inserir_ids(bytes(info), ids))
								else:
									grupo += r3
							obj += campo_bytes(2, bytes(grupo))
						else:
							obj += r2
					saida += campo_bytes(1, bytes(obj))
					achou = True
					continue
			saida += raw
		if not achou:
			sys.exit('item %d nao encontrado no %s' % (oid, arq))
		open(arq, 'wb').write(saida)
	print('piso %d com %d desenhos (%dx%d; sprites %d-%d, folha %s)' % (oid, pw * ph, pw, ph, primeiro, primeiro + pw * ph - 1, nome))


def _inserir_ids(info, ids):
	"""poe os ids dos sprites (campo 5) depois dos campos 1 a 4 do SpriteInfo, na ordem do protobuf"""
	saida = bytearray()
	pos = None
	for f, t, v, raw in campos(info):
		if f > 5 and pos is None:
			saida += ids
			pos = True
		saida += raw
	if pos is None:
		saida += ids
	return bytes(saida)


def main():
	if len(sys.argv) >= 6 and sys.argv[2] == 'piso':
		pw, ph = (int(v) for v in sys.argv[4].split('x'))
		trocar_piso(sys.argv[1], int(sys.argv[3]), sys.argv[5:], pw, ph)
		return
	if len(sys.argv) == 5 and sys.argv[2] == 'desenho':
		trocar_desenho(sys.argv[1], int(sys.argv[3]), sys.argv[4])
		return
	if len(sys.argv) == 4 and sys.argv[2] == 'sincronizar':
		esperado = ler_otb(sys.argv[3])
		for arq in [a for a in glob.glob(os.path.join(sys.argv[1], 'appearances-*.dat')) if not a.endswith('.lzma')]:
			d = open(arq, 'rb').read()
			saida = bytearray()
			n = 0
			for f, t, v, raw in campos(d):
				if f == 1 and t == 2:
					oid = 0
					for f2, t2, v2, raw2 in campos(v):
						if f2 == 1:
							oid = v2
							break
					if oid in esperado:
						novo = sincronizar(v, esperado[oid])
						if novo is not None:
							saida += campo_bytes(1, novo)
							n += 1
							continue
				saida += raw
			if n:
				open(arq, 'wb').write(saida)
			print('%s: %d itens ajustados para o items.otb' % (os.path.basename(arq), n))
		return
	if len(sys.argv) < 4 or sys.argv[2] != 'semmultiuse':
		print(__doc__)
		sys.exit(1)
	arqs = [a for a in glob.glob(os.path.join(sys.argv[1], 'appearances-*.dat')) if not a.endswith('.lzma')]
	if not arqs:
		sys.exit('appearances-*.dat nao encontrado em ' + sys.argv[1])
	ids = {int(x) for x in sys.argv[3:]}
	for arq in arqs:
		d = open(arq, 'rb').read()
		saida = bytearray()
		ajustados = []
		for f, t, v, raw in campos(d):
			if f == 1 and t == 2:
				oid = 0
				for f2, t2, v2, raw2 in campos(v):
					if f2 == 1:
						oid = v2
						break
				if oid in ids:
					novo = sem_multiuse(v)
					if novo is not None:
						saida += campo_bytes(1, novo)
						ajustados.append(oid)
						continue
			saida += raw
		if ajustados:
			open(arq, 'wb').write(saida)
		print('%s: %s' % (os.path.basename(arq), ('sem multiuse: ' + ', '.join(map(str, ajustados))) if ajustados else 'nada a mudar'))


if __name__ == '__main__':
	main()
