#!/usr/bin/env bash
# FolgaOt - monta o OTClient completo (Windows) numa pasta, a partir do Ubuntu/WSL.
# Uso:  sudo ./cliente/montar-cliente.sh [PASTA] [IP] [PORTA]
#       PASTA padrao: /mnt/c/FolgaOt  (= C:\FolgaOt no Windows)
#       IP: IP do servidor que o cliente vai usar (padrao 127.0.0.1 = este PC).
#           Para um cliente de amigo: sudo ./cliente/montar-cliente.sh /mnt/c/FolgaOt-amigo SEU_IP_PUBLICO
#
# Faz tudo:
#  1) baixa o OTClient Redemption 4.2 do FolgaOt para Windows (OpenGL), compilado com o patch dos graficos do
#     Tibia 15 (cliente/otclient/*.patch) pelo workflow .github/workflows/cliente-otclient.yml (Release "cliente-otclient")
#  2) baixa as pastas data, modules e mods da mesma versao (o .exe sozinho nao abre) e aplica o patch nelas
#  3) aplica o init.lua (abertura e atualizacao automatica), os mods, as imagens e os modulos do FolgaOt; tira o game_bot
#  4) baixa os graficos do Tibia 15.25 (assets) em data/things/1525
# Pode rodar de novo para atualizar: o que for do FolgaOt e sobrescrito.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
DEST="${1:-/mnt/c/FolgaOt}"
SERVIDOR_IP="${2:-127.0.0.1}"
# aceita "https://meusite.com/" ou "IP " e deixa so o endereco
SERVIDOR_IP="$(printf '%s' "$SERVIDOR_IP" | sed -E 's#^[a-zA-Z]+://##; s#[/[:space:]].*$##; s#:[0-9]+$##')"
SERVIDOR_PORTA="${3:-7171}"   # porta de login (loginProtocolPort do config.lua)
VERSAO="4.2"
EXE_URL="${FOLGAOT_EXE_URL:-https://github.com/fellipelima-ti/ot.tibia/releases/download/cliente-otclient/otclient-folgaot-windows.zip}"
SRC_URL="https://github.com/mehah/otclient"
# graficos do Tibia 15.25 (mesmos ids de item/roupa/efeito do servidor; o protocolo continua 8.60)
ASSETS_REPO="https://github.com/dudantas/tibia-client"
ASSETS_COMMIT="eb9a6fc8722ff8e0250e687b56bbfc42c8bd67bb"  # branch version-15.25
# Para usar uma pasta assets ja baixada: FOLGAOT_ASSETS_DIR=/caminho/assets sudo -E ./cliente/montar-cliente.sh

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode com sudo: sudo ./cliente/montar-cliente.sh"
	exit 1
fi

echo ">> [1/5] Instalando ferramentas (unzip, git, extrator de .rar)..."
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq unzip git curl libarchive-tools python3-pil > /dev/null 2>&1 || {
	apt-get update -qq > /dev/null && apt-get install -y -qq unzip git curl libarchive-tools python3-pil > /dev/null
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$DEST"

if [ -n "${FOLGAOT_SEM_EXE:-}" ]; then
	# so os dados (init.lua, data, modules, mods): usado pelo workflow do Android (.github/workflows/cliente-android.yml)
	echo ">> [2/5] Sem o executavel do Windows (FOLGAOT_SEM_EXE): so os dados do cliente."
else
echo ">> [2/5] Baixando o OTClient $VERSAO do FolgaOt (executavel para Windows, com os graficos do Tibia 15)..."
if ! curl -sSfL -o "$TMP/otc.zip" "$EXE_URL"; then
	echo "ERRO: nao achei o executavel em $EXE_URL"
	echo "      Ele e gerado pelo workflow 'Cliente OTClient FolgaOt' do GitHub (Actions) - rode o workflow e tente de novo."
	exit 1
fi
unzip -o -q "$TMP/otc.zip" -d "$DEST"
fi

echo ">> [3/5] Baixando as pastas data, modules e mods do OTClient $VERSAO..."
git clone -q --depth 1 -b "$VERSAO" "$SRC_URL" "$TMP/src" 2> /dev/null
# a parte Lua do patch (carregar os graficos do Tibia 15 com o protocolo 8.60)
for pt in "$DIR"/otclient/*.patch; do
	git -C "$TMP/src" apply --include='modules/*' --include='data/*' --include='mods/*' "$pt"
done
for p in data modules mods init.lua; do
	cp -r "$TMP/src/$p" "$DEST/"
done

echo ">> [4/5] Aplicando o init.lua e o mod do FolgaOt..."
# init.lua (abertura com o logo e atualizacao automatica), os mods, as imagens do FolgaOt (logo, emblema, fundo) e os
# modulos do OTClient que o FolgaOt muda (modules/: Cyclopedia no 8.60, FPS e ping no canto)
cp -r "$DIR/init.lua" "$DIR/mods" "$DIR/data" "$DIR/modules" "$DEST/"
sed -i "s/\[\"127\.0\.0\.1\"\] = {/[\"$SERVIDOR_IP\"] = {/" "$DEST/init.lua"
sed -i -E "s/port = [0-9]+,/port = $SERVIDOR_PORTA,/" "$DEST/init.lua"
echo "   cliente apontado para o servidor: $SERVIDOR_IP (porta $SERVIDOR_PORTA)"
# atualizacao automatica: o publicar-cliente.sh diz o endereco do site (FOLGAOT_ATUALIZADOR=https://site/atualizar_cliente.php)
if [ -n "${FOLGAOT_ATUALIZADOR:-}" ]; then
	sed -i -E "s#^([[:space:]]*)--folgaotAtualizacao = \"[^\"]*\",#\1folgaotAtualizacao = \"$FOLGAOT_ATUALIZADOR\",#" "$DEST/init.lua"
	grep -q "^[[:space:]]*folgaotAtualizacao = \"$FOLGAOT_ATUALIZADOR\"" "$DEST/init.lua" && echo "   atualizacao automatica: $FOLGAOT_ATUALIZADOR"
fi

# Sem bot do OTClient: o OTClient traz o mod game_bot (painel Bot); no FolgaOt o unico bot permitido e o Assistente
# (mods/folgaot_assistente, Ctrl+J)
rm -rf "$DEST/mods/game_bot"
# janela oficial da Forja: no 8.60 ela se descarrega ao entrar no jogo e da erro no terminal ("ForgeController");
# a Forja do FolgaOt usa a janela propria (mods/folgaot_forja)
rm -rf "$DEST/modules/game_forge"
echo "   bot do OTClient removido (o Assistente do FolgaOt faz cura, combate, suporte e cavebot)"

# fala de NPC com parentese colado numa palavra destacada, como "({sim})", quebrava o console (o jogador nao via nada)
CONSOLE="$DEST/modules/game_console/console.lua"
if [ -f "$CONSOLE" ]; then
	python3 - "$CONSOLE" <<'PYEOF'
import sys
f = sys.argv[1]
t = open(f, encoding="utf-8", errors="surrogateescape").read()
velho = 'processedText = processedText:gsub("{" .. textContent .. "}", plainText)'
novo = 'processedText = processedText:gsub("{" .. textContent:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0") .. "}", (plainText:gsub("%%", "%%%%")))'
if velho in t:
    open(f, "w", encoding="utf-8", errors="surrogateescape").write(t.replace(velho, novo))
    print("   console: fala de NPC com parenteses corrigida")
PYEOF
fi

# Barra de acoes com os atalhos padrao do Tibia atual (o cliente so traz F1 e F2): barra 1 = F1..F12 e Shift+F1..F12,
# barra 2 = Ctrl+F1..F12, nos modos chat ligado e chat desligado, para todas as vocacoes
OPCOES="$DEST/modules/game_actionbar/json/cipsoft-default-options-minimal.json"
if [ -f "$OPCOES" ]; then
	python3 - "$OPCOES" <<'PYEOF'
import json, sys
f = sys.argv[1]
d = json.load(open(f, encoding="utf-8"))
teclas = []
for i in range(1, 13):
	teclas.append(("1.%d" % i, "F%d" % i))
	teclas.append(("1.%d" % (i + 12), "Shift+F%d" % i))
	teclas.append(("2.%d" % i, "Ctrl+F%d" % i))
lista = [{"actionsetting": {"action": "TriggerActionButton_" + b}, "keysequence": k} for b, k in teclas]
for perfil in d["hotkeyOptions"]["hotkeySets"].values():
	perfil["chatOn"] = [dict(x) for x in lista]
	perfil["chatOff"] = [dict(x) for x in lista]
json.dump(d, open(f, "w", encoding="utf-8"), indent=4)
print("   barra de acoes: atalhos padrao do Tibia atual (F1-F12, Shift+F1-F12, Ctrl+F1-F12)")
PYEOF
fi


echo ">> [5/5] Graficos do Tibia 15.25 (~100 MB)..."
G="$DEST/data/things/1525"
mkdir -p "$G"
if [ -f "$G/.commit" ] && [ "$(cat "$G/.commit")" = "$ASSETS_COMMIT" ]; then
	echo "   ja instalados, mantendo."
else
	if [ -n "${FOLGAOT_ASSETS_DIR:-}" ] && [ -f "$FOLGAOT_ASSETS_DIR/catalog-content.json" ]; then
		A="$FOLGAOT_ASSETS_DIR"
	else
		git init -q "$TMP/assets"
		git -C "$TMP/assets" remote add origin "$ASSETS_REPO"
		git -C "$TMP/assets" sparse-checkout set --no-cone 'assets/catalog-content.json' 'assets/appearances-*.dat' 'assets/staticdata-*.dat' 'assets/sprites-*.bmp.lzma'
		git -C "$TMP/assets" fetch -q --depth 1 --filter=blob:none origin "$ASSETS_COMMIT"
		git -C "$TMP/assets" checkout -q FETCH_HEAD
		A="$TMP/assets/assets"
	fi
	rm -rf "$G" && mkdir -p "$G"
	cp "$A"/catalog-content.json "$A"/appearances-*.dat "$A"/staticdata-*.dat "$A"/sprites-*.bmp.lzma "$G/"
	echo "$ASSETS_COMMIT" > "$G/.commit"
	echo "   $(ls "$G" | grep -c '^sprites-') folhas de sprites instaladas."
fi
# o items.otb do servidor e gerado deste mesmo appearances (tools/gerar_items_otb.py), com o id do servidor igual ao do
# cliente. O unico ajuste e o desenho proprio da LootFOC (item 53074): uma folha de sprites nova, sem mudar marcacoes.
python3 "$DIR/../tools/ajustar_appearances.py" "$G" desenho 53074 "$DIR/folgaot_sprites/mochila_lootfoc.png"
# piso proprio das ruas de Thais (item 479; o servidor troca o calcamento 870 por ele: data/scripts/sistemas/piso_thais.lua)
python3 "$DIR/../tools/ajustar_appearances.py" "$G" piso 479 4x4 $(for i in $(seq 1 16); do echo "$DIR/folgaot_sprites/piso_thais_$i.png"; done)
# os graficos antigos (8.60) nao sao mais usados, mas a pasta data/things/860 tem que existir: a tela de login so oferece
# as versoes que tem pasta ali; so com a 1525 ela escolhia o protocolo 15 e tentava entrar por HTTP ("Failed to connect")
rm -rf "$DEST/data/things/860"
mkdir -p "$DEST/data/things/860"
echo "FolgaOt: versao 8.60 (os graficos ficam em data/things/1525)" > "$DEST/data/things/860/LEIAME.txt"

VERSAO_FOLGAOT="$(git -c safe.directory='*' -C "$DIR/.." log -1 --format='%h %cd' --date=format:'%d/%m/%Y %H:%M' 2>/dev/null || echo '?')"
echo "$VERSAO_FOLGAOT" > "$DEST/folgaot-versao.txt"

echo
echo "=============================================="
echo " OTClient do FolgaOt pronto em: $DEST"
echo " Versao do FolgaOt no cliente: $VERSAO_FOLGAOT (arquivo folgaot-versao.txt)"
case "$DEST" in
	/mnt/c/*) echo " No Windows: abra C:$(echo "${DEST#/mnt/c}" | tr '/' '\\')\\otclient_gl_x64.exe" ;;
esac
echo " (o Ubuntu com o servidor precisa estar aberto)"
echo "=============================================="
