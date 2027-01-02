#!/usr/bin/env python3
"""FolgaOt - confere as viagens dos NPCs: todo destino cai num piso andavel? e as rotas de barco vao e voltam?
Uso (na raiz do repositorio):  xz -dk data/world/otservbr.otbm.xz && python3 tools/auditar_viagens.py data/world/otservbr.otbm
"""
import re, os, sys, glob, xml.etree.ElementTree as ET
sys.path.insert(0, 'tools')
from consultar_tiles import ler_tiles, carregar_flags, andavel
# npcs que nascem no mapa
spawn = open('data/world/otservbr-spawn.xml', encoding='utf-8', errors='ignore').read()
no_mapa = set(n.lower() for n in re.findall(r'<npc name="([^"]+)"', spawn))
# npc -> script
scripts = {}
for f in glob.glob('data/npc/*.xml'):
    try:
        r = ET.parse(f).getroot()
    except Exception:
        continue
    nome = (r.get('name') or '').lower()
    sc = r.get('script')
    if nome and sc:
        scripts[nome] = sc
viagens = []  # (npc, destino_nome, (x,y,z), arquivo, linha)
for npc in sorted(no_mapa):
    sc = scripts.get(npc)
    if not sc:
        continue
    caminho = os.path.join('data/npc/scripts', sc)
    if not os.path.isfile(caminho):
        continue
    for i, l in enumerate(open(caminho, encoding='utf-8', errors='ignore'), 1):
        if 'kick' in l.lower():
            continue
        m = re.search(r'addTravelKeyword\(\s*"([^"]+)"[^P]*Position\((\d+),\s*(\d+),\s*(\d+)\)', l)
        if m:
            viagens.append((npc, m.group(1), tuple(map(int, m.group(2, 3, 4))), caminho, i)); continue
        if 'travel' in l.lower() or 'destination' in l.lower():
            for m in re.finditer(r'Position\((\d+),\s*(\d+),\s*(\d+)\)', l):
                k = re.search(r'\{\s*"([^"]+)"', l)
                viagens.append((npc, k.group(1) if k else '?', tuple(map(int, m.groups())), caminho, i))
print(len(no_mapa), 'npcs no mapa;', len(viagens), 'destinos de viagem em', len(set(v[0] for v in viagens)), 'npcs')
pos = set(v[2] for v in viagens)
tiles = ler_tiles(sys.argv[1], pos)
flags = carregar_flags('data/items/items.otb')
ruins = []
for v in viagens:
    t = tiles.get(v[2])
    ok = t is not None and andavel(t, flags)
    if not ok:
        ruins.append(v + ('sem piso' if t is None else 'bloqueado',))
print(len(ruins), 'destinos com problema:')
for r in ruins:
    print('  %-22s -> %-18s %s  %s  (%s:%d)' % (r[0], r[1], r[2], r[5], os.path.basename(r[3]), r[4]))

# ---------- rotas: de onde cada barqueiro sai (posicao no spawn) e onde cada destino chega
import collections
pos_npc = {}
for m in re.finditer(r'<spawn centerx="(\d+)" centery="(\d+)" centerz="(\d+)"[^>]*>(.*?)</spawn>', spawn, re.S):
    cx, cy, cz = map(int, m.group(1, 2, 3))
    for n in re.finditer(r'<npc name="([^"]+)" x="(-?\d+)" y="(-?\d+)"(?: z="(\d+)")?', m.group(4)):
        pos_npc.setdefault(n.group(1).lower(), (cx + int(n.group(2)), cy + int(n.group(3)), int(n.group(4) or cz)))
barqueiros = sorted(set(v[0] for v in viagens))
def perto(p, raio=14):
    return [b for b in barqueiros if b in pos_npc and pos_npc[b][2] == p[2] and abs(pos_npc[b][0]-p[0]) <= raio and abs(pos_npc[b][1]-p[1]) <= raio]
grafo = collections.defaultdict(set)
sem_volta = []
for v in viagens:
    alvos = perto(v[2])
    if not alvos:
        sem_volta.append(v)
    for a in alvos:
        if a != v[0]:
            grafo[v[0]].add(a)
def alcance(inicio):
    vis, fila = {inicio}, [inicio]
    while fila:
        x = fila.pop()
        for y in grafo[x]:
            if y not in vis:
                vis.add(y); fila.append(y)
    return vis
base = [b for b in barqueiros if b in ('captain bluebear', 'captain seagull')]
print('barqueiros:', len(barqueiros), '| partindo de', base)
if base:
    todos = alcance(base[0])
    print('alcancaveis de', base[0], ':', len(todos))
    # quem alcanca de volta o ponto de partida
    volta = [b for b in todos if base[0] in alcance(b)]
    print('que conseguem voltar:', len(volta))
    print('nao alcancaveis:', sorted(set(barqueiros) - todos))
    print('vao mas nao voltam (ida sem volta por barco):', sorted(set(todos) - set(volta)))
print('destinos sem nenhum barqueiro perto (chegada so de ida):', len(sem_volta))
for v in sem_volta[:40]:
    print('   %-20s -> %-16s %s' % (v[0], v[1], v[2]))
