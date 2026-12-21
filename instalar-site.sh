#!/usr/bin/env bash
# FolgaOt - instala o site (MyAAC): criar conta e personagem, ranking, quem esta online, noticias, Mercado e Rankings.
# Uso (na pasta do servidor, com o banco ja criado e o config.lua pronto):  sudo ./instalar-site.sh
# Na primeira vez, termine no navegador (http://SEU_IP/install) e rode ./instalar-site.sh de novo: ele fixa o tema.
#
# Graficos para as imagens dos itens: baixa os do Tibia 15.25 (os mesmos do cliente). Para usar uma pasta ja baixada:
#   FOLGAOT_ASSETS_DIR=/caminho/assets sudo -E ./instalar-site.sh
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
SITE="${FOLGAOT_SITE_DIR:-/var/www/folgaot}"
VERSAO="1.9.7"
ASSETS_REPO="https://github.com/dudantas/tibia-client"
ASSETS_COMMIT="eb9a6fc8722ff8e0250e687b56bbfc42c8bd67bb"  # branch version-15.25 (a mesma do cliente/montar-cliente.sh)

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode como root: sudo ./instalar-site.sh"
	exit 1
fi
if [ ! -f "$DIR/config.lua" ]; then
	echo "Falta o config.lua do servidor (copie o config.lua.dist e ponha os dados do banco)."
	exit 1
fi

limpar_cache_site() {
	find "$1/system/cache" -mindepth 1 -type f ! -name index.html ! -name .htaccess -delete 2> /dev/null || true
	mkdir -p "$1/system/cache/twig" "$1/system/cache/signatures" 2> /dev/null || true
	chown -R www-data:www-data "$1/system/cache" 2> /dev/null || true
}

echo ">> [1/6] Instalando nginx, PHP e o Python com PIL (imagens dos itens)..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq nginx php-fpm php-mysql php-xml php-gd php-zip php-curl php-mbstring php-bcmath unzip curl git python3 python3-pil lua5.1
PHPV="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"

echo ">> [2/6] MyAAC $VERSAO..."
if [ ! -f "$SITE/index.php" ]; then
	TMP="$(mktemp -d)"
	curl -sSfL -o "$TMP/myaac.zip" "https://github.com/slawkens/myaac/releases/download/v$VERSAO/myaac-$VERSAO.zip"
	unzip -q "$TMP/myaac.zip" -d "$TMP"
	mkdir -p "$(dirname "$SITE")"
	mv "$TMP/myaac-$VERSAO" "$SITE"
	rm -rf "$TMP"
else
	echo "   $SITE ja existe, mantendo."
fi
# o assistente de instalacao so aceita os IPs de install/ip.txt: este PC, o Windows (WSL) e quem esta no SSH
if [ -d "$SITE/install" ]; then
	{
		echo "127.0.0.1"
		echo "::1"
		ip route 2> /dev/null | awk '/^default/ {print $3}'
		[ -n "${SSH_CLIENT:-}" ] && echo "${SSH_CLIENT%% *}"
		true
	} | sort -u > "$SITE/install/ip.txt"
fi

echo ">> [3/6] Tema e paginas do FolgaOt..."
mkdir -p "$SITE/templates/folgaot"
# botoes e icones genericos vem do tema kathrine do MyAAC
cp -rn "$SITE/templates/kathrine/images" "$SITE/templates/folgaot/" 2> /dev/null || true
cp -r "$DIR/site/templates/folgaot/." "$SITE/templates/folgaot/"
cp "$DIR/site/icone/favicon.png" "$SITE/images/folgaot-icone.png"
cp "$DIR/site/icone/favicon.ico" "$DIR/site/icone/apple-touch-icon.png" "$SITE/"
# textos de "conta criada" e "personagem criado" em portugues e com o nome do servidor
python3 - "$SITE/system/pages/account/create.php" "$SITE/system/src/CreateCharacter.php" <<'PYTEXTOS' || echo "   AVISO: nao consegui traduzir os textos de conta criada"
import sys
trocas = {
	sys.argv[1]: [
		("$title = 'Create Account';", "$title = 'Criar conta';"),
		("'title' => 'Account Created',", "'title' => 'Conta criada',"),
		(" See you in Tibia!<br/><br/>';", " Nos vemos no ' . configLua('serverName') . '!<br/><br/>';"),
	],
	sys.argv[2]: [
		("'title' => 'Character Created',", "'title' => 'Personagem criado',"),
		("Please select the outfit when you log in for the first time.", "Escolha a roupa dele quando entrar no jogo pela primeira vez."),
	],
}
for arq, lista in trocas.items():
	try:
		s = open(arq, encoding='utf-8').read()
	except OSError:
		continue
	novo = s
	for velho, bom in lista:
		novo = novo.replace(velho, bom)
	if novo != s:
		open(arq, 'w', encoding='utf-8').write(novo)
PYTEXTOS

echo ">> [4/6] Monstros e magias (paginas do site) e imagens dos itens e monstros (graficos do Tibia 15.25)..."
mkdir -p "$SITE/folgaot-dados"
(cd "$DIR" && lua5.1 tools/extrair_site.lua "$SITE/folgaot-dados/site.json")
# pagina Magias: icones e previas animadas gerados por tools/gerar_magias.py (site/magias, no repositorio)
if [ -d "$DIR/site/magias" ]; then
	rm -rf "$SITE/folgaot-magias"
	cp -r "$DIR/site/magias" "$SITE/folgaot-magias"
	chown -R www-data:www-data "$SITE/folgaot-magias" 2> /dev/null || true
fi
MARCA="$SITE/images/items/.commit"
# as imagens sao refeitas quando mudam os graficos ou a lista de monstros
ASSINATURA="$ASSETS_COMMIT $(md5sum "$SITE/folgaot-dados/site.json" | cut -c1-12)"
if [ -f "$MARCA" ] && [ "$(cat "$MARCA")" = "$ASSINATURA" ] && [ -f "$SITE/folgaot-itens/itens.json" ] && [ -d "$SITE/images/monstros" ]; then
	echo "   ja geradas, mantendo."
else
	TMPG="$(mktemp -d)"
	if [ -n "${FOLGAOT_ASSETS_DIR:-}" ] && [ -f "$FOLGAOT_ASSETS_DIR/catalog-content.json" ]; then
		A="$FOLGAOT_ASSETS_DIR"
	else
		git init -q "$TMPG/assets"
		git -C "$TMPG/assets" remote add origin "$ASSETS_REPO"
		git -C "$TMPG/assets" sparse-checkout set --no-cone 'assets/catalog-content.json' 'assets/appearances-*.dat' 'assets/sprites-*.bmp.lzma'
		git -C "$TMPG/assets" fetch -q --depth 1 --filter=blob:none origin "$ASSETS_COMMIT"
		git -C "$TMPG/assets" checkout -q FETCH_HEAD
		A="$TMPG/assets/assets"
	fi
	(cd "$DIR" && python3 tools/gerar_imagens_site.py "$A" "$TMPG/saida" "$SITE/folgaot-dados/site.json")
	rm -rf "$SITE/images/items" "$SITE/images/monstros" "$SITE/folgaot-itens"
	mv "$TMPG/saida/items" "$SITE/images/items"
	mv "$TMPG/saida/monstros" "$SITE/images/monstros"
	mkdir -p "$SITE/folgaot-itens"
	mv "$TMPG/saida/itens.json" "$SITE/folgaot-itens/itens.json"
	echo "$ASSINATURA" > "$MARCA"
	rm -rf "$TMPG"
fi
chown -R www-data:www-data "$SITE"

echo ">> [5/6] nginx..."
# o site le o config.lua do servidor (banco de dados)
chmod o+x "$DIR"
chmod o+r "$DIR/config.lua"
if grep -q "managed by Certbot" /etc/nginx/sites-available/folgaot 2> /dev/null; then
	echo "   nginx com HTTPS (dominio) ja configurado, mantendo."
else
	cat > /etc/nginx/sites-available/folgaot <<EOF
server {
	listen 80 default_server;
	root $SITE;
	index index.php;
	server_name _;
	client_max_body_size 10M;

	# protege logs, cache e configuracoes do MyAAC
	location ~ /system { deny all; }
	location ~ \.(ht|md|dist|sql)$ { deny all; }
	location ~ /\.git { deny all; }

	location / {
		try_files \$uri \$uri/ /index.php?\$query_string;
	}

	location ~ \.php$ {
		include snippets/fastcgi-php.conf;
		fastcgi_read_timeout 240;
		fastcgi_pass unix:/run/php/php$PHPV-fpm.sock;
	}
}
EOF
fi
ln -sf /etc/nginx/sites-available/folgaot /etc/nginx/sites-enabled/folgaot
rm -f /etc/nginx/sites-enabled/default
nginx -t
systemctl enable "php$PHPV-fpm" nginx > /dev/null 2>&1 || true
systemctl restart "php$PHPV-fpm"
systemctl restart nginx
if command -v ufw > /dev/null 2>&1 && ufw status | grep -q "Status: active"; then
	ufw allow 80/tcp > /dev/null
fi

echo ">> [6/6] Configuracoes do site..."
DB_NOME="$(grep -oP '^mysqlDatabase = "\K[^"]*' "$DIR/config.lua")"
PRONTO=0
if [ -n "$(mysql -N -e "SHOW TABLES FROM \`$DB_NOME\` LIKE 'myaac_settings';" 2> /dev/null)" ]; then
	# so o tema do FolgaOt, fuso do Brasil, as imagens dos itens geradas acima e as cidades do mapa (personagem novo em Thais)
	mysql --default-character-set=utf8mb4 "$DB_NOME" -e "DELETE FROM myaac_settings WHERE name = 'core' AND \`key\` IN ('template', 'template_allow_change', 'date_timezone',
	'account_countries_most_popular', 'meta_favicon', 'item_images_url', 'item_images_extension', 'character_towns', 'towns');
INSERT INTO myaac_settings (name, \`key\`, value) VALUES ('core', 'template', 'folgaot'), ('core', 'template_allow_change', 'false'),
('core', 'date_timezone', 'America/Sao_Paulo'), ('core', 'account_countries_most_popular', 'br,pt,us'),
('core', 'meta_favicon', '/images/folgaot-icone.png'), ('core', 'item_images_url', '/images/items/'), ('core', 'item_images_extension', '.png'),
('core', 'character_towns', '8'), ('core', 'towns', '0=Sem cidade\n1=Dawnport Tutorial\n2=Dawnport\n3=Rookgaard\n4=Island of Destiny\n5=Ab''Dendriel\n6=Carlin\n7=Kazordoon\n8=Thais\n9=Venore\n10=Ankrahmun\n11=Edron\n12=Farmine\n13=Darashia\n14=Liberty Bay\n15=Port Hope\n16=Svargrond\n17=Yalahar\n18=Gray Beach\n19=Krailos\n20=Rathleton\n21=Roshamuul\n22=Issavi\n24=Cobra Bastion\n25=Bounac\n26=Feyrist\n33=Blue Valley');"
	# troca as noticias de exemplo do MyAAC (so se ainda forem as de exemplo)
	mysql --default-character-set=utf8mb4 "$DB_NOME" -e "UPDATE myaac_news SET title = 'Bem-vindo ao FolgaOt!', body = '<p>O FolgaOt está no ar: o Tibia atual no protocolo 8.60. Crie sua conta, baixe o cliente na página <b>Baixar cliente</b> e venha jogar.</p><p>Veja o que tem de novo em <b>FolgaOt &raquo; Sistemas do FolgaOt</b>.</p>' WHERE type = 1 AND body LIKE '%MyAAC is just READY%';
DELETE FROM myaac_news WHERE type = 2 AND body LIKE '%my-aac.org%';"
	# menu Biblioteca: Monstros e Magias (sites instalados antes delas)
	for PAG in "monstros:Monstros" "magias:Magias"; do
		LINK="${PAG%%:*}"; NOME="${PAG#*:}"
		if [ -z "$(mysql "$DB_NOME" -N -e "SELECT id FROM myaac_menu WHERE template = 'folgaot' AND link = '$LINK'")" ]; then
			mysql --default-character-set=utf8mb4 "$DB_NOME" -e "INSERT INTO myaac_menu (template, name, link, blank, color, category, ordering, enabled)
				SELECT 'folgaot', '$NOME', '$LINK', 0, '', category, ordering, 1 FROM myaac_menu WHERE template = 'folgaot' AND link = 'ots-info' LIMIT 1;"
		fi
	done
	# menu Conta: pagina Suporte (sites instalados antes dela; os menus ficam no banco desde a primeira instalacao)
	if [ -z "$(mysql "$DB_NOME" -N -e "SELECT id FROM myaac_menu WHERE template = 'folgaot' AND link = 'suporte'")" ]; then
		mysql --default-character-set=utf8mb4 "$DB_NOME" -e "INSERT INTO myaac_menu (template, name, link, blank, color, category, ordering, enabled)
			SELECT 'folgaot', 'Suporte', 'suporte', 0, '', category, ordering, 1 FROM myaac_menu WHERE template = 'folgaot' AND link = 'account/manage' LIMIT 1;"
	fi
	rm -rf "$SITE/templates/tibiacom"
	PRONTO=1
fi
limpar_cache_site "$SITE"

echo
echo "=============================================="
if [ "$PRONTO" = "1" ]; then
	echo " Site do FolgaOt atualizado!"
else
	echo " Site instalado! Termine no navegador:"
	if [ -n "${SSH_CLIENT:-}" ]; then
		echo "   http://$(curl -4 -s --max-time 5 https://api.ipify.org || hostname -I | awk '{print $1}')/install"
	else
		echo "   http://localhost/install"
	fi
	echo " No passo de configuracao: Server path = $DIR, Client = 8.60 (o banco e lido do config.lua)."
	echo " Depois do assistente, rode ./instalar-site.sh de novo: ele fixa o tema do FolgaOt."
fi
echo "=============================================="
