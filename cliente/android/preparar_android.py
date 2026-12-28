#!/usr/bin/env python3
"""
FolgaOt - prepara o projeto Android do OTClient (pasta android/ do mehah/otclient) com a cara do FolgaOt:
nome do app, id do pacote e o icone do site (site/icone/favicon.png) em todas as densidades.

Uso: python3 cliente/android/preparar_android.py <pasta android do OTClient> <favicon.png>
"""
import glob
import os
import re
import shutil
import sys

from PIL import Image

android, icone = sys.argv[1], sys.argv[2]
app = os.path.join(android, 'app')

# nome do app
strings = os.path.join(app, 'src/main/res/values/strings.xml')
s = open(strings, encoding='utf-8').read()
s = re.sub(r'<string name="app_name">[^<]*</string>', '<string name="app_name">FolgaOt</string>', s)
open(strings, 'w', encoding='utf-8').write(s)

# id do pacote (o namespace do codigo Java continua o do OTClient)
gradle = os.path.join(app, 'build.gradle.kts')
g = open(gradle, encoding='utf-8').read()
g2 = g.replace('applicationId = "com.github.otclient"', 'applicationId = "tech.folgaot.cliente"')
if g2 == g:
    sys.exit('nao achei o applicationId em ' + gradle)
# numero de versao: sobe a cada compilacao (o Android so instala por cima uma versao maior)
num = os.environ.get('FOLGAOT_VERSAO_APP', '')
if num.isdigit():
    g2 = re.sub(r'versionCode = \d+', 'versionCode = ' + num, g2)
    g2 = re.sub(r'versionName = "[^"]*"', 'versionName = "1.' + num + '"', g2)
open(gradle, 'w', encoding='utf-8').write(g2)

# icone: PNG em cada densidade (o icone adaptativo do OTClient sai)
res = os.path.join(app, 'src/main/res')
shutil.rmtree(os.path.join(res, 'mipmap-anydpi-v26'), ignore_errors=True)
TAM = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
img = Image.open(icone).convert('RGBA')
for dens, px in TAM.items():
    pasta = os.path.join(res, 'mipmap-' + dens)
    os.makedirs(pasta, exist_ok=True)
    for f in glob.glob(os.path.join(pasta, 'ic_launcher*')):
        os.remove(f)
    for nome in ('ic_launcher.png', 'ic_launcher_round.png'):
        img.resize((px, px), Image.LANCZOS).save(os.path.join(pasta, nome))
print('Android: app FolgaOt (tech.folgaot.cliente) com o icone do site')
