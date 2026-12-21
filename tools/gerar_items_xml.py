#!/usr/bin/env python3
"""
Gera o data/items/items.xml a partir do items.xml do Canary (opentibiabr), que ja usa os ids do cliente atual.

Como no items.otb (tools/gerar_items_otb.py), o id do servidor e igual ao do cliente, entao os ids passam direto.
So ficam as chaves que o TFS 1.5 entende; o resto e trocado por uma equivalente ou deixado de fora
(o relatorio no fim mostra o que saiu, para portar depois).

Uso:
  python3 tools/gerar_items_xml.py <canary/data/items/items.xml> [data/items/items.xml]
"""
import collections
import re
import sys
import xml.etree.ElementTree as ET
from xml.sax.saxutils import quoteattr

# chaves que o items.cpp do TFS 1.5 aceita (ItemParseAttributesMap)
SUPORTADAS = set('''type description runespellname weight showcount armor defense extradef attack attackspeed rotateto
moveable movable blockprojectile ignoreblocking allowpickupable pickupable forceserialize forcesave floorchange corpsetype
containersize fluidsource fluidcontainer readable writeable maxtextlen writeonceitemid weapontype slottype ammotype
shoottype effect range stopduration decayto transformequipto transformdeequipto duration showduration charges showcharges
showattributes hitchance maxhitchance invisible speed healthgain healthticks managain manaticks manashield skillsword
skillaxe skillclub skilldist skillfish skillshield skillfist maxhitpoints maxhitpointspercent maxmanapoints
maxmanapointspercent magicpoints magiclevelpoints magicpointspercent criticalhitchance criticalhitamount lifeleechchance
lifeleechamount manaleechchance manaleechamount fieldabsorbpercentenergy fieldabsorbpercentfire fieldabsorbpercentpoison
fieldabsorbpercentearth absorbpercentall absorbpercentallelements absorbpercentelements absorbpercentmagic
absorbpercentenergy absorbpercentfire absorbpercentpoison absorbpercentearth absorbpercentice absorbpercentholy
absorbpercentdeath absorbpercentlifedrain absorbpercentmanadrain absorbpercentdrown absorbpercentphysical
absorbpercenthealing absorbpercentundefined suppressdrunk suppressenergy suppressfire suppresspoison suppressdrown
suppressphysical suppressfreeze suppressdazzle suppresscurse field replaceable partnerdirection leveldoor maletransformto
malesleeper femaletransformto femalesleeper transformto destroyto elementice elementearth elementfire elementenergy
elementdeath elementholy walkstack blocking allowdistread storeitem worth'''.split())

# tipos de item que o TFS 1.5 conhece (ItemTypesMap); os outros do Canary (carpet, ladder, dummy...) saem
TIPOS = {'key', 'magicfield', 'container', 'depot', 'mailbox', 'trashholder', 'teleport', 'door', 'bed', 'rune'}

# chaves do Canary com outro nome no TFS
RENOMEAR = {}

# valor das moedas (no Canary fica no C++; o TFS conta o dinheiro pelo atributo worth do items.xml)
MOEDAS = {3031: 1, 3035: 100, 3043: 10000}

# slot do bloco "moveevent" do Canary -> slotType do TFS (mao/escudo ficam no padrao do TFS, que ja e a mao)
SLOT_DO_SCRIPT = {'head': 'head', 'armor': 'body', 'body': 'body', 'legs': 'legs', 'feet': 'feet', 'necklace': 'necklace',
	'ring': 'ring', 'backpack': 'backpack', 'ammo': 'ammo', 'right-hand': 'right-hand', 'left-hand': 'left-hand'}

# valores do Tibia atual que o motor 8.60 ainda nao tem: troca pelo mais parecido (o projetil novo entra na etapa do cliente)
VALORES = {
	'weapontype': {'spellbook': 'shield', 'fist': None},
	'slottype': {'dualwielding': 'hand'},
	'shoottype': {
		'spectralbolt': 'infernalbolt', 'vortexbolt': 'powerbolt', 'prismaticbolt': 'powerbolt', 'drillbolt': 'piercingbolt',
		'diamondarrow': 'sniperarrow', 'crystallinearrow': 'sniperarrow', 'tarsalarrow': 'poisonarrow',
		'envenomedarrow': 'poisonarrow', 'royalstar': 'redstar', 'leafstar': 'greenstar', 'gloothspear': 'spear',
	},
}


def ids_do_otb(caminho):
	"""Ids que existem no items.otb gerado (para nao criar item que o servidor nao conhece)."""
	b = open(caminho, 'rb').read()
	ids = set()
	# cada item: ... 0x10 (server id) 0x02 0x00 <id u16> -- com escape 0xFD antes de 0xFD/0xFE/0xFF
	i = 0
	while True:
		i = b.find(b'\x10\x02\x00', i)
		if i < 0:
			break
		j = i + 3
		v = []
		while len(v) < 2:
			c = b[j]
			if c == 0xFD:
				j += 1
				c = b[j]
			v.append(c)
			j += 1
		ids.add(v[0] | v[1] << 8)
		i = j
	return ids


def attr_xml(a, nivel, saiu):
	"""<attribute> do Canary -> linha do nosso xml (ou None se o TFS nao usa)."""
	chave = a.get('key', '')
	k = chave.lower()
	k = RENOMEAR.get(k, k)
	valor = a.get('value', '')
	# dentro de um atributo (ex.: field -> ticks, count, start, damage) as chaves passam como estao
	if nivel == 2 and k not in SUPORTADAS:
		saiu[k] += 1
		return None
	if k in VALORES and valor.lower() in VALORES[k]:
		novo = VALORES[k][valor.lower()]
		saiu['%s=%s -> %s' % (k, valor, novo or 'fora')] += 1
		if novo is None:
			return None
		valor = novo
	if k == 'type' and valor.lower() not in TIPOS:
		saiu['type=' + valor] += 1
		return None
	filhos = [attr_xml(f, nivel + 1, saiu) for f in a.findall('attribute')]
	filhos = [f for f in filhos if f]
	tab = '\t' * nivel
	if filhos:
		return '%s<attribute key=%s value=%s>\n%s\n%s</attribute>' % (tab, quoteattr(k), quoteattr(valor), '\n'.join(filhos), tab)
	return '%s<attribute key=%s value=%s />' % (tab, quoteattr(k), quoteattr(valor))


def main():
	if len(sys.argv) < 2:
		print(__doc__)
		sys.exit(1)
	saida = sys.argv[2] if len(sys.argv) > 2 else 'data/items/items.xml'
	existem = ids_do_otb('data/items/items.otb')
	raiz = ET.parse(sys.argv[1]).getroot()
	saiu = collections.Counter()
	linhas = ['<?xml version="1.0" encoding="UTF-8"?>',
		'<!-- Gerado por tools/gerar_items_xml.py a partir do items.xml do Canary (id do servidor = id do cliente). -->',
		'<items>']
	n = fora = 0
	for it in raiz.findall('item'):
		if it.get('id'):
			a = b = int(it.get('id'))
		else:
			a, b = int(it.get('fromid')), int(it.get('toid'))
		if not any(i in existem for i in range(a, b + 1)):
			fora += 1
			continue
		cab = ['id="%d"' % a] if a == b else ['fromid="%d" toid="%d"' % (a, b)]
		for chave in ('name', 'article', 'plural'):
			if it.get(chave) is not None:
				cab.append('%s=%s' % (chave, quoteattr(it.get(chave))))
		attrs = [attr_xml(x, 2, saiu) for x in it.findall('attribute')]
		attrs = [x for x in attrs if x]
		# No Canary o lugar onde o item e vestido fica no bloco <attribute key="script" value="moveevent"> (slot);
		# o TFS so le o slotType. Sem isto, armaduras, capacetes, mochilas, aneis etc. nao podiam ser vestidos.
		if a == b and a in MOEDAS:
			attrs.append('\t\t<attribute key="worth" value="%d" />' % MOEDAS[a])
		tem_slot = any(x.get('key', '').lower() == 'slottype' for x in it.findall('attribute'))
		if not tem_slot:
			for x in it.findall('attribute'):
				if x.get('key', '').lower() == 'script':
					for y in x.findall('attribute'):
						if y.get('key', '').lower() == 'slot':
							slot = SLOT_DO_SCRIPT.get(y.get('value', '').lower())
							if slot:
								attrs.append('\t\t<attribute key="slottype" value="%s" />' % slot)
								saiu['slot do moveevent -> slottype'] += 1
		if attrs:
			linhas.append('\t<item %s>\n%s\n\t</item>' % (' '.join(cab), '\n'.join(attrs)))
		else:
			linhas.append('\t<item %s />' % ' '.join(cab))
		n += 1
	# itens proprios do FolgaOt (aparencia do Tibia 15 sem item no Canary)
	# 53074: LootFOC, com o desenho proprio posto no cliente por tools/ajustar_appearances.py (data/scripts/sistemas/vip_lootfoc.lua)
	linhas.extend([
		'\t<item id="53074" name="lootfoc" article="a">',
		'\t\t<attribute key="description" value="Bolsa do FolgaOt (FolgaCoins): nao pesa e recebe o autoloot." />',
		'\t\t<attribute key="containersize" value="22" />',
		'\t\t<attribute key="weight" value="1700" />',
		'\t\t<attribute key="slottype" value="backpack" />',
		'\t</item>',
	])
	linhas.append('</items>')
	open(saida, 'w', encoding='utf-8').write('\n'.join(linhas) + '\n')
	print('%d itens gravados em %s (%d do Canary sem desenho no cliente ficaram de fora)' % (n, saida, fora))
	print('Chaves do Canary que o TFS 1.5 nao usa (para portar depois):')
	for k, q in saiu.most_common():
		print('  %-32s %d' % (k, q))


if __name__ == '__main__':
	main()
