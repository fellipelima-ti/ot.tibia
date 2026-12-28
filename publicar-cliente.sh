#!/usr/bin/env bash
# FolgaOt - monta o OTClient do FolgaOt e publica para download no site (pagina "Baixar cliente").
# Uso na VPS, como root (depois do install.sh e do instalar-site.sh):
#   cd /opt/folgaot && ./publicar-cliente.sh [IP_OU_DOMINIO_DO_JOGO]
# Sem parametro usa o IP do config.lua. O arquivo fica em https://SEU_SITE/downloads/FolgaOt.zip
# Rode de novo sempre que mudar algo do cliente (o zip antigo e trocado).
# Atualizacao automatica: tambem publica os arquivos soltos em /cliente_atual e a lista em /atualizar_cliente.php.
# Quem ja tem o cliente (montado por este script) baixa so o que mudou ao abrir e o cliente reinicia sozinho.
# Com dominio e HTTPS: SITE_URL=https://seu.dominio ./publicar-cliente.sh IP_OU_DOMINIO
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
SITE="/var/www/folgaot"
PASTA="$SITE/downloads"

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode como root."
	exit 1
fi
if [ ! -d "$SITE" ]; then
	echo "O site ainda nao esta instalado. Rode antes: ./instalar-site.sh"
	exit 1
fi

HOST="${1:-}"
if [ -z "$HOST" ]; then
	HOST="$(grep -oP '^ip = "\K[^"]*' "$DIR/config.lua" 2> /dev/null || true)"
fi
if [ -z "$HOST" ] || [ "$HOST" = "127.0.0.1" ]; then
	echo "Diga o IP (ou dominio) que os jogadores usam: ./publicar-cliente.sh IP_DA_VPS"
	exit 1
fi

PORTA="$(grep -oP '^loginProtocolPort = \K[0-9]+' "$DIR/config.lua" 2> /dev/null || echo 7171)"

apt-get install -y -qq zip > /dev/null

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# endereco do site para a atualizacao automatica. Com HTTPS (certbot) o nginx so responde pelo dominio (pelo IP da 404):
# entao usa https://dominio do certbot. Sem certbot: http://HOST. Para forcar outro: SITE_URL=https://seu.dominio
if [ -z "${SITE_URL:-}" ] && grep -q "managed by Certbot" /etc/nginx/sites-available/folgaot 2> /dev/null; then
	DOMINIO="$(grep -oP '^\s*server_name\s+\K[^;_ ][^; ]*' /etc/nginx/sites-available/folgaot | head -1)"
	[ -n "$DOMINIO" ] && SITE_URL="https://$DOMINIO"
fi
SITE_URL="${SITE_URL:-http://$HOST}"
SITE_URL="${SITE_URL%/}"
echo ">> Montando o cliente apontado para $HOST (atualizacao automatica por $SITE_URL)..."
FOLGAOT_ATUALIZADOR="$SITE_URL/atualizar_cliente.php" "$DIR/cliente/montar-cliente.sh" "$TMP/FolgaOt" "$HOST" "$PORTA"

echo ">> Publicando os arquivos para a atualizacao automatica (quem ja tem o cliente so baixa o que mudou)..."
apt-get install -y -qq rsync > /dev/null
mkdir -p "$SITE/cliente_atual"
rsync -a --delete "$TMP/FolgaOt/" "$SITE/cliente_atual/"
python3 - "$SITE/cliente_atual" "$SITE/cliente_atual.json.novo" <<'PYLISTA'
import json, os, sys, zlib
raiz, saida = sys.argv[1], sys.argv[2]
def crc(caminho):
	c = 0
	with open(caminho, 'rb') as f:
		for bloco in iter(lambda: f.read(1 << 20), b''):
			c = zlib.crc32(bloco, c)
	return format(c & 0xFFFFFFFF, 'x')
arquivos = {}
for base in ('init.lua', 'data', 'modules', 'mods'):
	p = os.path.join(raiz, base)
	if os.path.isfile(p):
		arquivos['/' + base] = crc(p)
	for d, _, fs in os.walk(p):
		for f in fs:
			c = os.path.join(d, f)
			arquivos['/' + os.path.relpath(c, raiz).replace(os.sep, '/')] = crc(c)
m = {'files': arquivos}
exe = os.path.join(raiz, 'otclient_gl_x64.exe')
if os.path.isfile(exe):
	m['binary'] = {'file': '/otclient_gl_x64.exe', 'checksum': crc(exe)}
json.dump(m, open(saida, 'w'))
print('   %d arquivos na lista de atualizacao' % len(arquivos))
PYLISTA
mv -f "$SITE/cliente_atual.json.novo" "$SITE/cliente_atual.json"
cp "$DIR/site/atualizar_cliente.php" "$SITE/atualizar_cliente.php"
# o nginx do site bloqueia .json, .md e caminhos com /system (protecao do MyAAC), e o cliente tem arquivos assim:
# a pasta cliente_atual passa antes dessas regras (vale tambem para o site ja configurado com HTTPS pelo certbot)
NGINX=/etc/nginx/sites-available/folgaot
if [ -f "$NGINX" ] && ! grep -q "cliente_atual" "$NGINX"; then
	cp "$NGINX" "$NGINX.antes-cliente"
	sed -i -E 's#^([[:space:]]*)index index\.php;#\1index index.php;\n\1location ^~ /cliente_atual/ { try_files $uri =404; }#' "$NGINX"
	if nginx -t > /dev/null 2>&1; then
		systemctl reload nginx
		echo "   nginx: pasta cliente_atual liberada para a atualizacao automatica"
	else
		cp "$NGINX.antes-cliente" "$NGINX"
		echo "   AVISO: nao consegui ajustar o nginx (config restaurada). A atualizacao automatica pode falhar em arquivos .json."
	fi
fi
chown -R www-data:www-data "$SITE/cliente_atual" "$SITE/cliente_atual.json" "$SITE/atualizar_cliente.php"
# Com HTTPS (certbot) o nginx so responde pelo dominio: pelo IP dava 404. Clientes instalados antes do dominio guardam
# o endereco de atualizacao pelo IP (http://IP/atualizar_cliente.php) e paravam de se atualizar sem avisar. Este bloco
# responde pelo IP so a atualizacao do cliente e os downloads; o resto vai para o https://dominio.
if [ -n "${DOMINIO:-}" ]; then
	IP_VPS="$(curl -4 -s --max-time 5 https://api.ipify.org || hostname -I | awk '{print $1}')"
	SOCK="$(ls /run/php/php*-fpm.sock 2> /dev/null | head -1)"
	if [ -n "$IP_VPS" ] && [ -n "$SOCK" ]; then
		cat > /etc/nginx/sites-available/folgaot-ip <<NGINXIP
# FolgaOt (publicar-cliente.sh): atualizacao do cliente pelo IP, para clientes antigos; o resto vai para o dominio
server {
	listen 80;
	server_name $IP_VPS;
	root $SITE;
	location = /atualizar_cliente.php {
		include snippets/fastcgi-php.conf;
		fastcgi_pass unix:$SOCK;
	}
	location ^~ /cliente_atual/ { try_files \$uri =404; }
	location ^~ /downloads/ { try_files \$uri =404; }
	location / { return 301 https://$DOMINIO\$request_uri; }
}
NGINXIP
		ln -sf /etc/nginx/sites-available/folgaot-ip /etc/nginx/sites-enabled/folgaot-ip
		if nginx -t > /dev/null 2>&1; then
			systemctl reload nginx
			echo "   nginx: atualizacao do cliente tambem pelo IP ($IP_VPS), para clientes instalados antes do dominio"
		else
			rm -f /etc/nginx/sites-enabled/folgaot-ip
			echo "   AVISO: nao consegui liberar a atualizacao pelo IP (clientes antigos: baixar de novo no site)"
		fi
	fi
fi

echo ">> Gerando o instalador para Windows (FolgaOt-Instalador.exe)..."
apt-get install -y -qq nsis > /dev/null 2>&1 || { apt-get update -qq > /dev/null && apt-get install -y -qq nsis > /dev/null; }
VERSAO_INST="$(cut -d' ' -f1 "$TMP/FolgaOt/folgaot-versao.txt" 2> /dev/null || echo 1)"
(cd "$DIR/cliente/instalador" && makensis -V1 -DORIGEM="$TMP/FolgaOt" -DSAIDA="$TMP/FolgaOt-Instalador.exe" -DVERSAO="$VERSAO_INST" folgaot.nsi)

echo ">> Compactando..."
(cd "$TMP" && zip -qr -9 FolgaOt.zip FolgaOt)
mkdir -p "$PASTA"
mv -f "$TMP/FolgaOt.zip" "$PASTA/FolgaOt.zip.novo"
mv -f "$PASTA/FolgaOt.zip.novo" "$PASTA/FolgaOt.zip"
mv -f "$TMP/FolgaOt-Instalador.exe" "$PASTA/FolgaOt-Instalador.exe.novo"
mv -f "$PASTA/FolgaOt-Instalador.exe.novo" "$PASTA/FolgaOt-Instalador.exe"
cp "$TMP/FolgaOt/folgaot-versao.txt" "$PASTA/versao.txt"
echo "$HOST" > "$PASTA/host.txt"
echo "$PORTA" > "$PASTA/porta.txt"
# cliente para celular (Android): o APK sai do workflow "Cliente Android FolgaOt" no Release cliente-android do GitHub;
# uma copia fica no proprio site (/downloads/FolgaOt.apk). Se o GitHub nao responder, a pagina usa o link do GitHub.
APK_URL="https://github.com/fellipelima-ti/ot.tibia/releases/download/cliente-android/FolgaOt.apk"
if curl -sSfL --max-time 600 -o "$PASTA/FolgaOt.apk.novo" "$APK_URL"; then
	mv -f "$PASTA/FolgaOt.apk.novo" "$PASTA/FolgaOt.apk"
	curl -sSfL --max-time 60 -o "$PASTA/apk-versao.txt.novo" "${APK_URL%/*}/FolgaOt-versao.txt" \
		&& mv -f "$PASTA/apk-versao.txt.novo" "$PASTA/apk-versao.txt" || rm -f "$PASTA/apk-versao.txt.novo"
	echo "   cliente Android: /downloads/FolgaOt.apk ($(du -h "$PASTA/FolgaOt.apk" | cut -f1))"
else
	rm -f "$PASTA/FolgaOt.apk.novo"
	echo "   (APK do Android nao baixado agora; a pagina Baixar cliente aponta para o GitHub)"
fi
chown -R www-data:www-data "$PASTA"

# a pagina "Baixar cliente" do tema (caso o site tenha sido instalado antes dela mudar)
if [ -d "$SITE/templates/folgaot/pages" ]; then
	cp "$DIR/site/templates/folgaot/pages/baixar.php" "$SITE/templates/folgaot/pages/"
	chown www-data:www-data "$SITE/templates/folgaot/pages/baixar.php"
fi

TAM="$(du -h "$PASTA/FolgaOt.zip" | cut -f1)"
echo
echo "=============================================="
echo " Instalador ($(du -h "$PASTA/FolgaOt-Instalador.exe" | cut -f1)): /downloads/FolgaOt-Instalador.exe"
echo " Cliente em zip ($TAM): /downloads/FolgaOt.zip"
echo " Quem ja tem o cliente recebe tudo sozinho ao abrir o jogo (atualizacao automatica)."
echo " Pagina no site: Baixar cliente  (?subtopic=baixar)"
echo "=============================================="
