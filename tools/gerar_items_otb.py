#!/usr/bin/env python3
"""
Gera o data/items/items.otb a partir do appearances.dat do Tibia atual (graficos 15.x).

Regra do projeto: o id do item no servidor e IGUAL ao id do cliente (o mesmo do items.xml e do mapa do Canary).
Assim nao existe tabela de traducao entre servidor, mapa e cliente.

As marcacoes do otb (bloqueia, empilha, pega, chao, borda...) saem das marcacoes do appearances.dat.
Os nomes, pesos, ataques etc. ficam no items.xml (tools/gerar_items_xml.py).

Uso:
  python3 tools/gerar_items_otb.py <appearances-*.dat> [data/items/items.otb]

So usa a biblioteca padrao do Python.
"""
import struct
import sys

# ---------------------------------------------------------------- leitor de protobuf (so o que precisamos)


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
	"""Devolve (numero do campo, tipo, valor) de uma mensagem protobuf. valor e int ou bytes."""
	p, fim = 0, len(b)
	while p < fim:
		chave, p = varint(b, p)
		n, t = chave >> 3, chave & 7
		if t == 0:
			v, p = varint(b, p)
		elif t == 2:
			tam, p = varint(b, p)
			v = b[p:p + tam]
			p += tam
		elif t == 5:
			v = struct.unpack_from('<I', b, p)[0]
			p += 4
		elif t == 1:
			v = struct.unpack_from('<Q', b, p)[0]
			p += 8
		else:
			raise ValueError('tipo de campo protobuf desconhecido: %d' % t)
		yield n, t, v


def sub(b):
	"""Mensagem pequena -> dicionario {campo: valor} (ultimo valor de cada campo)."""
	return {n: v for n, _, v in campos(b)}


# numeros dos campos de AppearanceFlags (appearances.proto)
BANK, CLIP, BOTTOM, TOP, CONTAINER, CUMULATIVE, USABLE, FORCEUSE, MULTIUSE, WRITE, WRITE_ONCE = range(1, 12)
LIQUIDPOOL, UNPASS, UNMOVE, UNSIGHT, AVOID = 12, 13, 14, 15, 16
TAKE, LIQUIDCONTAINER, HANG, HOOK, ROTATE, LIGHT = 18, 19, 20, 21, 22, 23
HEIGHT, LENSHELP, IGNORE_LOOK, MARKET, ANIMATE_ALWAYS = 27, 31, 33, 36, 29
HOOK_SOUTH, HOOK_EAST = 70, 71


def ler_objetos(caminho):
	"""Lista de (id, flags {campo: valor}, tem_animacao) dos objetos (itens) do appearances.dat."""
	dados = open(caminho, 'rb').read()
	objetos = []
	for n, _, v in campos(dados):
		if n != 1:  # 1 = object; 2 outfit, 3 effect, 4 missile
			continue
		ident, flags, animado = 0, {}, False
		for m, _, w in campos(v):
			if m == 1:
				ident = w
			elif m == 3:
				for f, _, x in campos(w):
					flags[f] = x
			elif m == 2:
				# FrameGroup -> SpriteInfo (3) -> animation (6): item com mais de uma fase
				for g, _, y in campos(w):
					if g == 3 and any(h == 6 for h, _, _ in campos(y)):
						animado = True
		objetos.append((ident, flags, animado))
	return objetos


# ---------------------------------------------------------------- regra appearances -> otb

FLAG = {
	'BLOCK_SOLID': 1 << 0, 'BLOCK_PROJECTILE': 1 << 1, 'BLOCK_PATHFIND': 1 << 2, 'HAS_HEIGHT': 1 << 3,
	'USEABLE': 1 << 4, 'PICKUPABLE': 1 << 5, 'MOVEABLE': 1 << 6, 'STACKABLE': 1 << 7,
	'ALWAYSONTOP': 1 << 13, 'READABLE': 1 << 14, 'ROTATABLE': 1 << 15, 'HANGABLE': 1 << 16,
	'VERTICAL': 1 << 17, 'HORIZONTAL': 1 << 18, 'ALLOWDISTREAD': 1 << 20, 'LOOKTHROUGH': 1 << 23,
	'ANIMATION': 1 << 24, 'FORCEUSE': 1 << 26,
}
GRUPO_CHAO, GRUPO_CONTAINER, GRUPO_SPLASH, GRUPO_FLUIDO = 1, 2, 11, 12
LENSHELP_LIVRO = 1112  # "texto para ler" (placas, livros)


def converter(flags, animado):
	"""-> (grupo, marcacoes, velocidade do chao, luz (nivel, cor), ordem no topo, ware id)"""
	borda = CLIP in flags
	baixo = BOTTOM in flags
	topo = TOP in flags
	chao = BANK in flags

	grupo = 0
	if chao:
		grupo = GRUPO_CHAO
	elif CONTAINER in flags:
		grupo = GRUPO_CONTAINER
	elif LIQUIDCONTAINER in flags:
		grupo = GRUPO_FLUIDO
	elif LIQUIDPOOL in flags:
		grupo = GRUPO_SPLASH

	f = 0
	if UNPASS in flags:
		f |= FLAG['BLOCK_SOLID']
	if UNSIGHT in flags:
		f |= FLAG['BLOCK_PROJECTILE']
	if AVOID in flags:
		f |= FLAG['BLOCK_PATHFIND']
	if HEIGHT in flags:
		f |= FLAG['HAS_HEIGHT']
	if MULTIUSE in flags:
		f |= FLAG['USEABLE']
	if TAKE in flags:
		f |= FLAG['PICKUPABLE']
	if UNMOVE not in flags and not chao and not (borda or baixo or topo):
		f |= FLAG['MOVEABLE']
	if CUMULATIVE in flags:
		f |= FLAG['STACKABLE']
	if borda or baixo or topo:
		f |= FLAG['ALWAYSONTOP']
	lens = sub(flags[LENSHELP]).get(1, 0) if LENSHELP in flags else 0
	if WRITE in flags or WRITE_ONCE in flags or lens == LENSHELP_LIVRO:
		f |= FLAG['READABLE']
	if lens == LENSHELP_LIVRO and UNMOVE in flags:
		f |= FLAG['ALLOWDISTREAD']
	if ROTATE in flags:
		f |= FLAG['ROTATABLE']
	if HANG in flags:
		f |= FLAG['HANGABLE']
	gancho = sub(flags[HOOK]).get(1, 0) if HOOK in flags else 0  # HOOK_TYPE: 1 sul, 2 leste
	if gancho == 2 or HOOK_EAST in flags:
		f |= FLAG['VERTICAL']
	if gancho == 1 or HOOK_SOUTH in flags:
		f |= FLAG['HORIZONTAL']
	if IGNORE_LOOK in flags:
		f |= FLAG['LOOKTHROUGH']
	if animado or ANIMATE_ALWAYS in flags:
		f |= FLAG['ANIMATION']
	if FORCEUSE in flags:
		f |= FLAG['FORCEUSE']

	velocidade = sub(flags[BANK]).get(1, 0) if chao else 0
	luz = None
	if LIGHT in flags:
		l = sub(flags[LIGHT])
		luz = (l.get(1, 0), l.get(2, 0))
	ordem = 1 if borda else 2 if baixo else 3 if topo else None
	ware = sub(flags[MARKET]).get(2, 0) if MARKET in flags else 0
	return grupo, f, velocidade, luz, ordem, ware


# ---------------------------------------------------------------- escrita do otb

ESC, START, END = 0xFD, 0xFE, 0xFF
ATTR_SERVERID, ATTR_CLIENTID, ATTR_SPEED, ATTR_LIGHT2, ATTR_TOPORDER, ATTR_WAREID = 0x10, 0x11, 0x14, 0x2A, 0x2B, 0x2D


def escapar(b):
	o = bytearray()
	for c in b:
		if c in (ESC, START, END):
			o.append(ESC)
		o.append(c)
	return bytes(o)


def atributo(tipo, dados):
	return bytes([tipo]) + struct.pack('<H', len(dados)) + dados


def no_item(ident, grupo, f, velocidade, luz, ordem, ware):
	p = struct.pack('<I', f)
	p += atributo(ATTR_SERVERID, struct.pack('<H', ident))
	p += atributo(ATTR_CLIENTID, struct.pack('<H', ident))
	if grupo == GRUPO_CHAO:
		p += atributo(ATTR_SPEED, struct.pack('<H', velocidade))
	if luz:
		p += atributo(ATTR_LIGHT2, struct.pack('<HH', luz[0], luz[1]))
	if ordem:
		p += atributo(ATTR_TOPORDER, struct.pack('<B', ordem))
	if ware:
		p += atributo(ATTR_WAREID, struct.pack('<H', ware))
	return bytes([START, grupo]) + escapar(p) + bytes([END])


def main():
	if len(sys.argv) < 2:
		print(__doc__)
		sys.exit(1)
	saida = sys.argv[2] if len(sys.argv) > 2 else 'data/items/items.otb'
	objetos = sorted(ler_objetos(sys.argv[1]))
	# raiz: flags 0 + atributo versao (0x01): major 3, minor 20 (8.60), build 1 + 128 bytes de descricao
	versao = struct.pack('<III', 3, 20, 1) + b'OT Tibia - items do Tibia atual (id do servidor = id do cliente)'.ljust(128, b'\0')
	raiz = struct.pack('<I', 0) + bytes([0x01]) + struct.pack('<H', len(versao)) + versao
	out = bytearray(b'\0\0\0\0')
	out += bytes([START, 0]) + escapar(raiz)
	n = 0
	for ident, flags, animado in objetos:
		if ident < 100 or ident > 0xFFFF:
			continue
		out += no_item(ident, *converter(flags, animado))
		n += 1
	out.append(END)
	open(saida, 'wb').write(out)
	print('%d itens gravados em %s (ids %d a %d)' % (n, saida, objetos[0][0], objetos[-1][0]))


if __name__ == '__main__':
	main()
