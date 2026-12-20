#!/usr/bin/env python3
"""
Prepara o mapa global do Canary (otservbr.otbm) para o TFS 1.5 8.60.

Os itens do mapa do Canary ja usam o id do cliente, que no nosso servidor e o proprio id do item
(tools/gerar_items_otb.py), entao nenhum item precisa ser traduzido. So o cabecalho muda:
  - versao do OTBM 4 -> 2 e versao dos itens -> a do nosso items.otb (3 / 20);
  - tira os campos que o TFS 1.5 nao conhece (arquivo de NPCs e de zonas do Canary);
  - aponta os spawns para otservbr-spawn.xml (formato do TFS, gerado por tools/converter_spawns.py).

Uso:
  python3 tools/preparar_mapa.py <otservbr.otbm do Canary> [data/world/otservbr.otbm]
"""
import struct
import sys

ESC, START, END = 0xFD, 0xFE, 0xFF
DESCRICAO, SPAWN, CASA = 1, 11, 13


def campo(tipo, texto):
	t = texto.encode('latin-1')
	return bytes([tipo]) + struct.pack('<H', len(t)) + t


def escapar(b):
	o = bytearray()
	for c in b:
		if c in (ESC, START, END):
			o.append(ESC)
		o.append(c)
	return bytes(o)


def main():
	if len(sys.argv) < 2:
		print(__doc__)
		sys.exit(1)
	saida = sys.argv[2] if len(sys.argv) > 2 else 'data/world/otservbr.otbm'
	b = open(sys.argv[1], 'rb').read()
	assert b[4] == START and b[5] == 0, 'nao parece um .otbm'
	versao, largura, altura, _, _ = struct.unpack_from('<IHHII', b, 6)
	p = 22
	assert b[p] == START and b[p + 1] == 2, 'esperava o no MAP_DATA logo depois da raiz'
	p += 2
	textos = []
	while b[p] != START:
		tipo = b[p]
		tam = struct.unpack_from('<H', b, p + 1)[0]
		valor = b[p + 3:p + 3 + tam].decode('latin-1')
		if tipo == DESCRICAO:
			textos.append(valor)
		p += 3 + tam
	raiz = struct.pack('<IHHII', 2, largura, altura, 3, 20)
	dados = b''.join(campo(DESCRICAO, t) for t in textos)
	dados += campo(DESCRICAO, 'OT Tibia: mapa global do Canary preparado por tools/preparar_mapa.py')
	dados += campo(SPAWN, 'otservbr-spawn.xml') + campo(CASA, 'otservbr-house.xml')
	with open(saida, 'wb') as f:
		f.write(b[:4] + bytes([START, 0]) + escapar(raiz) + bytes([START, 2]) + escapar(dados))
		f.write(b[p:])
	print('mapa %dx%d (OTBM %d) gravado em %s' % (largura, altura, versao, saida))


if __name__ == '__main__':
	main()
