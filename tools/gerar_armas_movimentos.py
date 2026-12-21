#!/usr/bin/env python3
"""
Gera data/weapons/weapons.xml e data/movements/movements.xml a partir do items.xml do Canary.

No Canary as regras de arma e de equipamento ficam dentro do proprio item (<attribute key="script" value="moveevent;weapon">
com level, vocacao, mana, dano da varinha, slot...). O TFS 1.5 le essas regras de weapons.xml e movements.xml, entao:
  - weapons.xml: varinhas e rods (level, mana, dano, elemento), armas corpo a corpo e de distancia com level/vocacao,
    municao que gasta (removecount) e armas com cargas (removecharge);
  - movements.xml: Equip/DeEquip de cada item com slot (level e vocacao exigidos, transformEquipTo do items.xml) e
    StepIn/AddItem de todos os campos (fogo, veneno, energia...) do nosso items.xml.
Os ids ja sao os do servidor (id do servidor = id do cliente).

Uso:
  python3 tools/gerar_armas_movimentos.py <canary/data/items/items.xml>
"""
import glob
import re
import sys
import xml.etree.ElementTree as ET
from xml.sax.saxutils import quoteattr

SLOTS = {'body': 'armor', 'armor': 'armor', 'head': 'head', 'legs': 'legs', 'feet': 'feet', 'necklace': 'necklace',
	'ring': 'ring', 'backpack': 'backpack', 'ammo': 'ammo', 'hand': 'hand', 'shield': 'hand', 'right-hand': 'right-hand',
	'left-hand': 'left-hand', 'two-handed': 'hand'}
ARMAS = {'sword': 'melee', 'axe': 'melee', 'club': 'melee', 'distance': 'distance', 'missile': 'distance', 'ammo': 'distance'}
# vocacoes que existem aqui (data/XML/vocations.xml); a promovida vem junto pelo fromvoc
VOCACOES = {'sorcerer', 'druid', 'paladin', 'knight', 'master sorcerer', 'elder druid', 'royal paladin', 'elite knight',
	'monk', 'exalted monk'}


def vocacoes(texto):
	"""'Sorcerer;true, Master Sorcerer' -> [('Sorcerer', True), ('Master Sorcerer', False)]"""
	out = []
	for parte in (texto or '').split(','):
		parte = parte.strip()
		if not parte:
			continue
		nome, _, mostra = parte.partition(';')
		if nome.strip().lower() in VOCACOES:
			out.append((nome.strip(), mostra.strip().lower() == 'true'))
	return out


def linhas_voc(lista, tab):
	return ['%s<vocation name=%s%s />' % (tab, quoteattr(n), '' if m else ' showInDescription="0"') for n, m in lista]


def ids(item):
	if item.get('id'):
		return [int(item.get('id'))]
	return list(range(int(item.get('fromid')), int(item.get('toid')) + 1))


def main():
	if len(sys.argv) < 2:
		print(__doc__)
		sys.exit(1)
	canary = ET.parse(sys.argv[1]).getroot()
	nossos = ET.parse('data/items/items.xml').getroot()
	existe = set()
	campos = []
	for it in nossos.findall('item'):
		for i in ids(it):
			existe.add(i)
		for a in it.findall('attribute'):
			if a.get('key') == 'type' and a.get('value', '').lower() == 'magicfield':
				campos.extend(ids(it))

	# armas que tem script proprio em data/scripts/weapons (burst arrow, diamond arrow...) nao entram no xml
	com_script = set()
	for f in glob.glob('data/scripts/weapons/*.lua'):
		com_script |= {int(n) for n in re.findall(r':id\((\d+)\)', open(f, encoding='utf-8').read())}
	armas = ['<?xml version="1.0" encoding="UTF-8"?>',
		'<!-- Gerado por tools/gerar_armas_movimentos.py a partir do items.xml do Canary -->', '<weapons>']
	mov = ['<?xml version="1.0" encoding="UTF-8"?>',
		'<!-- Gerado por tools/gerar_armas_movimentos.py a partir do items.xml do Canary -->', '<movements>',
		'\t<!-- campos (fogo, veneno, energia...) -->']
	for i in sorted(set(campos)):
		mov.append('\t<movevent event="StepIn" itemid="%d" function="onStepInField" />' % i)
		mov.append('\t<movevent event="AddItem" itemid="%d" function="onAddField" />' % i)
	mov.append('\t<!-- equipamentos -->')
	n_armas = n_equip = 0
	for it in canary.iter('item'):
		script = None
		for a in it.findall('attribute'):
			if a.get('key', '').lower() == 'script':
				script = a
		if script is None:
			continue
		d = {b.get('key'): b.get('value') for b in script.findall('attribute')}
		voc = vocacoes(d.get('vocation'))
		level = int(d.get('level') or 0)
		for i in ids(it):
			if i not in existe:
				continue
			# arma
			tipo = (d.get('weaponType') or '').lower()
			if 'weapon' in script.get('value', '') and i not in com_script:
				if tipo == 'wand':
					armas.append('\t<wand id="%d" level="%d" mana="%d" min="%s" max="%s" type=%s>' % (i, level, int(d.get('mana') or 0),
						d.get('fromDamage', '0'), d.get('toDamage', '0'), quoteattr((d.get('wandType') or 'energy').lower())))
					armas += linhas_voc(voc, '\t\t')
					armas.append('\t</wand>')
					n_armas += 1
				elif tipo in ARMAS:
					attrs = 'id="%d"' % i
					if level:
						attrs += ' level="%d"' % level
					if d.get('unproperly', '').lower() == 'true':
						attrs += ' unproperly="1"'
					if d.get('action'):
						attrs += ' action=%s' % quoteattr(d['action'])
					if d.get('breakChance'):
						attrs += ' breakchance="%s"' % d['breakChance']
					tag = ARMAS[tipo]
					if voc:
						armas.append('\t<%s %s>' % (tag, attrs))
						armas += linhas_voc(voc, '\t\t')
						armas.append('\t</%s>' % tag)
					else:
						armas.append('\t<%s %s />' % (tag, attrs))
					n_armas += 1
			# equipar
			slot = SLOTS.get((d.get('slot') or '').lower())
			if slot:
				extra = ' level="%d"' % level if level else ''
				for evento, func in (('Equip', 'onEquipItem'), ('DeEquip', 'onDeEquipItem')):
					if evento == 'Equip' and voc:
						mov.append('\t<movevent event="Equip" itemid="%d" slot="%s"%s function="%s">' % (i, slot, extra, func))
						mov += linhas_voc(voc, '\t\t')
						mov.append('\t</movevent>')
					else:
						mov.append('\t<movevent event="%s" itemid="%d" slot="%s"%s function="%s" />'
							% (evento, i, slot, extra if evento == 'Equip' else '', func))
				n_equip += 1
	armas.append('</weapons>')
	mov.append('</movements>')
	open('data/weapons/weapons.xml', 'w', encoding='utf-8').write('\n'.join(armas) + '\n')
	open('data/movements/movements.xml', 'w', encoding='utf-8').write('\n'.join(mov) + '\n')
	print('weapons.xml: %d armas; movements.xml: %d campos e %d equipamentos' % (n_armas, len(set(campos)), n_equip))


if __name__ == '__main__':
	main()
