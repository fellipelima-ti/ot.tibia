#!/usr/bin/env python3
"""
FolgaOt - gera data/lib/folgaot/roda_gemas.lua (gemas da Roda do Destino) a partir do codigo do Canary.

Uso (na pasta do servidor):  python3 tools/gerar_gemas_roda.py <pasta do canary>
Le src/enums/player_wheel.hpp (lista de modificadores), src/creatures/players/components/wheel/player_wheel.cpp
(modificadores que podem sair no 1o e 2o espaco) e wheel_gems.cpp (o efeito de cada modificador e os valores de vida,
mana e capacidade por vocacao). Os efeitos viram uma tabela Lua usada por data/scripts/sistemas/roda_destino.lua.
"""
import re
import sys

COMBATES = {'PHYSICAL': 'COMBAT_PHYSICALDAMAGE', 'HOLY': 'COMBAT_HOLYDAMAGE', 'DEATH': 'COMBAT_DEATHDAMAGE',
	'FIRE': 'COMBAT_FIREDAMAGE', 'EARTH': 'COMBAT_EARTHDAMAGE', 'ICE': 'COMBAT_ICEDAMAGE', 'ENERGY': 'COMBAT_ENERGYDAMAGE',
	'MANADRAIN': 'COMBAT_MANADRAIN', 'LIFEDRAIN': 'COMBAT_LIFEDRAIN'}
VOCS = {'KNIGHT': 1, 'PALADIN': 2, 'SORCERER': 3, 'DRUID': 4, 'MONK': 5}
AFINIDADE = {'Green': 1, 'Red': 2, 'Blue': 3, 'Purple': 4}


def ler_enum(texto, nome):
	bloco = re.search(r'enum class ' + nome + r' : uint8_t \{(.*?)\};', texto, re.S).group(1)
	bloco = re.sub(r'//[^\n]*', '', bloco)
	valores, n = [], 0
	for parte in bloco.split(','):
		parte = parte.strip()
		if not parte:
			continue
		m = re.match(r'(\w+)\s*=\s*(\d+)', parte)
		if m:
			n = int(m.group(2))
			parte = m.group(1)
		valores.append((parte, n))
		n += 1
	return valores


def lua_str(s):
	return '"' + s.replace('"', '\\"') + '"'


def casos(bloco, enum):
	"""divide um switch em {nome do caso: corpo} (varios case juntos dividem o mesmo corpo)"""
	saida = {}
	pendentes = []
	for parte in re.split(r'\n\s*(?=case |default:)', bloco):
		m = re.match(r'case ' + enum + r'::(\w+):(.*)', parte, re.S)
		if not m:
			continue
		nome, corpo = m.group(1), m.group(2)
		pendentes.append(nome)
		if 'break;' in corpo or 'm_strategies' in corpo or 'bonus.' in corpo:
			for p in pendentes:
				saida[p] = corpo
			pendentes = []
	return saida


def efeitos(corpo):
	lista = []
	bonus = {}
	for m in re.finditer(r'bonus\.(\w+)\.(\w+)\s*=\s*([^;]+);', corpo):
		bonus[m.group(1) + '.' + m.group(2)] = m.group(3).strip()
	for m in re.finditer(r'make_unique<GemModifier(\w+)Strategy>\(m_wheel, ([^;]+)\)\);', corpo):
		tipo, args = m.group(1), m.group(2)
		g = 'gradeMultiplier' in args
		if tipo == 'Resistance':
			c, v = re.match(r'CombatType_t::COMBAT_(\w+)DAMAGE, (.+)', args.replace('COMBAT_MANADRAIN', 'COMBAT_MANADRAINDAMAGE').replace('COMBAT_LIFEDRAIN', 'COMBAT_LIFEDRAINDAMAGE')).groups()
			num = int(re.search(r'-?\d+', v).group(0))
			lista.append('{"res", %s, %d, %s}' % (COMBATES[c], num, 'true' if g else 'false'))
		elif tipo == 'Stat':
			st, v = re.match(r'WheelStat_t::(\w+), (.+)', args).groups()
			mv = re.search(r'get(Health|Mana|Capacity)Value', v)
			if mv:
				lista.append('{"stat", "%s", "%s", true}' % (st, mv.group(1).lower()))
			else:
				lista.append('{"stat", "%s", %d, %s}' % (st, int(re.search(r'-?\d+', v).group(0)), 'true' if g else 'false'))
		elif tipo == 'Revelation':
			af, v = re.match(r'WheelGemAffinity_t::(\w+), (.+)', args).groups()
			lista.append('{"revelacao", %d, %d, true}' % (AFINIDADE[af], int(re.search(r'\d+', v).group(0))))
		elif tipo == 'SpellBonus':
			magia = re.search(r'"([^"]+)"', args).group(1)
			campos = []
			for k, v in bonus.items():
				num = re.search(r'-?\d+(\.\d+)?', v)
				if 'true' in v:
					campos.append('["%s"] = true' % k)
				elif num:
					campos.append('["%s"] = %s' % (k, num.group(0)))
			lista.append('{"magia", %s, {%s}, true}' % (lua_str(magia), ', '.join(campos)))
			bonus = {}
	return lista


def tabela_vocacao(texto, funcao):
	bloco = re.search(r'int32_t WheelGemUtils::' + funcao + r'\(.*?\n\}', texto, re.S).group(0)
	saida = {}
	for m in re.finditer(r'WheelGemBasicModifier_t::(\w+),\s*\{(.*?)\},\s*\}', bloco, re.S):
		vals = {VOCS[v]: int(n) for v, n in re.findall(r'VOCATION_(\w+), (-?\d+)', m.group(2)) if v in VOCS}
		saida[m.group(1)] = vals
	return saida


def main():
	canary = sys.argv[1] if len(sys.argv) > 1 else '/home/user/opentibiabr/canary'
	enums = open(canary + '/src/enums/player_wheel.hpp').read()
	pw = open(canary + '/src/creatures/players/components/wheel/player_wheel.cpp').read()
	wg = open(canary + '/src/creatures/players/components/wheel/wheel_gems.cpp').read()
	basicos = ler_enum(enums, 'WheelGemBasicModifier_t')
	supremos = ler_enum(enums, 'WheelGemSupremeModifier_t')
	idb = dict(basicos)
	slot1 = re.findall(r'WheelGemBasicModifier_t::(\w+)', re.search(r'wheelGemBasicSlot1Allowed = \{(.*?)\};', pw, re.S).group(1))
	slot2 = re.findall(r'WheelGemBasicModifier_t::(\w+)', re.search(r'wheelGemBasicSlot2Allowed = \{(.*?)\};', pw, re.S).group(1))
	sw_b = re.search(r'addStrategies\(WheelGemBasicModifier_t modifier, uint8_t grade\) \{(.*?)\n\}', wg, re.S).group(1)
	sw_s = re.search(r'addStrategies\(WheelGemSupremeModifier_t modifier, uint8_t grade\) \{(.*?)\n\}', wg, re.S).group(1)
	cb = casos(sw_b, 'WheelGemBasicModifier_t')
	cs = casos(sw_s, 'WheelGemSupremeModifier_t')
	vida = tabela_vocacao(wg, 'getHealthValue')
	mana = tabela_vocacao(wg, 'getManaValue')
	cap = tabela_vocacao(wg, 'getCapacityValue')

	o = ['-- FolgaOt: gemas da Roda do Destino (gerado por tools/gerar_gemas_roda.py a partir do Canary; nao edite a mao)',
		'-- efeitos: {"res", combate, valor (1/100 %), escala com o grau} | {"stat", nome, valor ou "health"/"mana"/"capacity", escala}',
		'--          {"revelacao", dominio, pontos, escala} | {"magia", nome, {bonus}, escala}',
		'RODA_GEMAS = {}']
	o.append('RODA_GEMAS.basico = {')
	for nome, n in basicos:
		ef = efeitos(cb.get(nome, ''))
		o.append('\t[%d] = {nome = "%s", efeitos = {%s}},' % (n, nome, ', '.join(ef)))
	o.append('}')
	o.append('RODA_GEMAS.supremo = {')
	for nome, n in supremos:
		ef = efeitos(cs.get(nome, ''))
		alvo = nome.split('_')[0].lower()
		o.append('\t[%d] = {nome = "%s", vocacao = "%s", efeitos = {%s}},' % (n, nome, alvo, ', '.join(ef)))
	o.append('}')
	o.append('RODA_GEMAS.espaco1 = {%s}' % ', '.join(str(idb[x]) for x in slot1))
	o.append('RODA_GEMAS.espaco2 = {%s}' % ', '.join(str(idb[x]) for x in slot2))
	for nome, t in (('vida', vida), ('mana', mana), ('capacidade', cap)):
		o.append('RODA_GEMAS.%s = {' % nome)
		for mod, vals in t.items():
			o.append('\t[%d] = {%s},' % (idb[mod], ', '.join('[%d] = %d' % (k, v) for k, v in sorted(vals.items()))))
		o.append('}')
	open('data/lib/folgaot/roda_gemas.lua', 'w').write('\n'.join(o) + '\n')
	print('%d basicos, %d supremos, %d/%d sem efeito' % (len(basicos), len(supremos),
		sum(1 for nome, _ in basicos if not efeitos(cb.get(nome, ''))), sum(1 for nome, _ in supremos if not efeitos(cs.get(nome, '')))))


if __name__ == '__main__':
	main()
