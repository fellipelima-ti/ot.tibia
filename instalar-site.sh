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
# paginas do MyAAC reescritas para o FolgaOt (informacoes do servidor e estagios de experiencia, lidos do config.lua)
for f in "$DIR/site/paginas-sistema/"*.php; do
	case "$(basename "$f")" in
		countries.conf.php) cp "$f" "$SITE/system/countries.conf.php" ;; # paises em portugues no cadastro
		*) cp "$f" "$SITE/system/pages/" ;;
	esac
done
cp "$DIR/site/icone/favicon.png" "$SITE/images/folgaot-icone.png"
# relatorio de erros automatico do cliente (mod folgaot_erros); a equipe ve na pagina "erros" do site
cp "$DIR/site/relatar_erro.php" "$SITE/relatar_erro.php"
cp "$DIR/site/icone/favicon.ico" "$DIR/site/icone/apple-touch-icon.png" "$SITE/"
# Monk (9) e Exalted Monk (10): o MyAAC acha a vocacao promovida somando 4 (Sorcerer 1 -> 5); o Monk nao segue essa conta
python3 - "$SITE/system/pages/highscores.php" "$SITE/system/templates/highscores.html.twig" "$SITE/system/pages/online.php" \
	"$SITE/system/templates/online.html.twig" <<'PYMONK' || echo "   AVISO: nao consegui ajustar o Monk no ranking/online"
import sys
trocas = {
	sys.argv[1]: [
		("\t\t\t$add_vocs = [$id];\n", "\t\t\t$add_vocs = [$id];\n\t\t\tif ($id == 9 && isset($configVocations[10])) $add_vocs[] = 10; // Monk -> Exalted Monk\n"),
		("while (isset($configVocations[$i])) {", "while (isset($configVocations[$i]) && $i <= 8) {"),
	],
	sys.argv[2]: [("{% for i in 0..config.vocations_amount %}", "{% for i in (0..config.vocations_amount)|merge(config.vocations[9] is defined ? [9] : []) %}")],
	sys.argv[3]: [("$vocations[($player['vocation'] > $settingVocationsAmount ? $player['vocation'] - $settingVocationsAmount : $player['vocation'])]++;",
		"$vocations[((int)$player['vocation'] >= 9 ? 9 : ($player['vocation'] > $settingVocationsAmount ? $player['vocation'] - $settingVocationsAmount : $player['vocation']))]++;")],
	sys.argv[4]: [("{% for i in 1..config.vocations_amount %}", "{% for i in (1..config.vocations_amount)|merge(config.vocations[9] is defined ? [9] : []) %}")],
}
for arq, lista in trocas.items():
	t = open(arq, encoding='utf-8').read()
	for a, b in lista:
		if b in t:
			continue
		if a not in t:
			print('   AVISO: trecho nao encontrado em ' + arq)
			continue
		t = t.replace(a, b)
	open(arq, 'w', encoding='utf-8').write(t)
PYMONK
# textos de "conta criada" e "personagem criado" em portugues e com o nome do servidor
python3 - "$SITE/system/pages/account/create.php" "$SITE/system/src/CreateCharacter.php" "$SITE/system/pages/account/login.php" \
	"$SITE/system/pages/account/confirm-email.php" "$SITE/system/pages/account/resend-email-verify.php" \
	"$SITE/plugins/email-confirmed-reward/reward.php" "$SITE/system/pages/account/manage.php" "$SITE/system/pages/account/base.php" "$SITE/system/pages/characters.php" <<'PYTEXTOS' || echo "   AVISO: nao consegui traduzir os textos de conta criada"
import sys
trocas = {
	sys.argv[1]: [
		("$title = 'Create Account';", "$title = 'Criar conta';"),
		("'title' => 'Account Created',", "'title' => 'Conta criada',"),
		(" See you in Tibia!<br/><br/>';", " Nos vemos no ' . configLua('serverName') . '!<br/><br/>';"),
		("echo 'Your account has been created.<br/><br/>';", "echo 'Sua conta foi criada!<br/><br/>';"),
		("'Your account ' . $account_type . ' is <b>' . $tmp_account . '</b><br/>You will need the account ' . $account_type . ' and your password to play on ' . configLua('serverName') . '.\n\t\t\t\t\t\tPlease keep your account ' . $account_type . ' and password in a safe place and\n\t\t\t\t\t\tnever give your account ' . $account_type . ' or password to anybody.'",
		 "'Sua conta: <b>' . $tmp_account . '</b><br/>Voce vai precisar dela e da sua senha para jogar no ' . configLua('serverName') . '. Guarde as duas em lugar seguro e nunca passe para ninguem: a equipe nunca pede a sua senha.'"),
		("_mail($email, 'New account on ' . $config['lua']['serverName'], $body_html)", "_mail($email, 'Confirme sua conta no ' . $config['lua']['serverName'], $body_html)"),
		("_mail($email, 'Your account on ' . $config['lua']['serverName'], $mailBody)", "_mail($email, 'Sua conta no ' . $config['lua']['serverName'], $mailBody)"),
		('warning("Before you can login - you need to verify your E-Mail. The verification link has been sent to $email. If the message is not coming - remember to check the SPAM folder.");',
		 'warning("Falta confirmar o seu email: enviamos um link para <b>$email</b>. Abra o link para liberar a conta (no site e no jogo). Nao chegou? Olhe a pasta de spam ou peca outro link em <a href=\\"" . getLink(\'account/resend-email-verify\') . "\\">Reenviar confirmacao</a>.");'),
	],
	sys.argv[3]: [
		("$errors[] = 'Your account is not verified. Please verify your email address. If the message is not coming check the SPAM folder in your E-Mail client.<br/>' .\n\t\t\t\t'You can resend the Email here: <a href=\"' . $link . '\">' . $link . '</a>';",
		 "$errors[] = 'Sua conta ainda nao foi confirmada: abra o link que enviamos para o seu email (olhe tambem a pasta de spam).<br/>' .\n\t\t\t\t'Para receber outro link: <a href=\"' . $link . '\">Reenviar confirmacao</a>';"),
	],
	sys.argv[4]: [
		("$title = 'Confirm Email';", "$title = 'Confirmar email';"),
		('note("Wrong link or link has expired.");', 'note("Link invalido ou vencido. Peca outro em Reenviar confirmacao.");'),
		("success('You have now verified your e-mail, this will increase the security of your account. Thank you for doing this. You can now <a href=' . getLink('account/manage') . '>log in</a>.');",
		 "success('Email confirmado! Sua conta esta liberada no site e no jogo. Agora voce pode <a href=' . getLink('account/manage') . '>entrar</a>.');"),
		("error('Your account is already verified.');", "error('Esta conta ja estava confirmada.');"),
	],
	sys.argv[5]: [
		("$title = 'Resend Email';", "$title = 'Reenviar confirmacao';"),
		("configLua('serverName') . ' - Verify Account'", "configLua('serverName') . ' - Confirme sua conta'"),
		('$message = "If account with this email exists - you will become an email with verification link.";', '$message = "Se existir uma conta com esse email, enviamos um novo link de confirmacao.";'),
		('$message = "<br />If account with this email exists - you will become an email with verification link.";', '$message = "<br />Se existir uma conta com esse email, enviamos um novo link de confirmacao.";'),
	],
	sys.argv[6]: [
		("$rewardMessage = 'You received %d %s for confirming your E-Mail address.';", "$rewardMessage = 'Voce ganhou %d %s por confirmar o seu email.';"),
		("success(sprintf($rewardMessage, $rewardCoins, 'coins'));", "success(sprintf($rewardMessage, $rewardCoins, 'FolgaCoins'));"),
	],
	sys.argv[8]: [
		("$title = 'Login';", "$title = 'Entrar';"),
	],
	sys.argv[9]: [
		("""$equipment[$i] = '<img src="images/items/' . $equipment[$i] . '.gif" width="32" height="32" border="0" alt=" ' . $equipment[$i] . '" />';""",
		 """$equipment[$i] = '<span class="fo-slot-vazio" title="vazio"></span>';"""),
	],
	sys.argv[7]: [
		("$title = 'Account Management';", "$title = 'Minha conta';"),
	],
	sys.argv[2]: [
		("'title' => 'Character Created',", "'title' => 'Personagem criado',"),
		("'description' => 'The character <b>' . $name . '</b> has been created.<br/>", "'description' => 'O personagem <b>' . $name . '</b> foi criado.<br/>"),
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
	# o endereco do site no MyAAC tem que ser o https://dominio (senao estilo e imagens vem do http://IP e o navegador bloqueia)
	DOM_SITE="$(grep -oP 'server_name\s+\K[^ ;]+' /etc/nginx/sites-available/folgaot | grep -v '^_$' | head -1)"
	if [ -n "$DOM_SITE" ] && [ -f "$SITE/config.local.php" ]; then
		if grep -q "\$config\['site_url'\]" "$SITE/config.local.php"; then
			sed -i "s#^\$config\['site_url'\].*#\$config['site_url'] = 'https://$DOM_SITE';#" "$SITE/config.local.php"
		else
			echo "\$config['site_url'] = 'https://$DOM_SITE';" >> "$SITE/config.local.php"
		fi
	fi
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
	'account_countries_most_popular', 'online_datacenter', 'meta_description', 'meta_keywords', 'meta_favicon', 'item_images_url', 'item_images_extension', 'character_towns', 'towns',
	'vocations', 'character_samples');
INSERT INTO myaac_settings (name, \`key\`, value) VALUES ('core', 'template', 'folgaot'), ('core', 'template_allow_change', 'false'),
('core', 'date_timezone', 'America/Sao_Paulo'), ('core', 'account_countries_most_popular', 'br,pt,us'), ('core', 'online_datacenter', 'Brasil'),
('core', 'meta_description', 'FolgaOt: o Tibia atual no 8.60. Mapa, monstros, quests e sistemas do Tibia de hoje, com cliente próprio e Assistente.'),
('core', 'meta_keywords', 'folgaot, tibia, ot server, otserv, tibia 8.60, servidor de tibia, mmorpg'),
('core', 'meta_favicon', '/images/folgaot-icone.png'), ('core', 'item_images_url', '/images/items/'), ('core', 'item_images_extension', '.png'),
('core', 'vocations', 'None, Sorcerer, Druid, Paladin, Knight, Master Sorcerer, Elder Druid, Royal Paladin, Elite Knight, Monk, Exalted Monk'),
('core', 'character_samples', '1=Sorcerer Sample\n2=Druid Sample\n3=Paladin Sample\n4=Knight Sample\n9=Monk Sample'),
('core', 'character_towns', '8'), ('core', 'towns', '0=Sem cidade\n1=Dawnport Tutorial\n2=Dawnport\n3=Rookgaard\n4=Island of Destiny\n5=Ab''Dendriel\n6=Carlin\n7=Kazordoon\n8=Thais\n9=Venore\n10=Ankrahmun\n11=Edron\n12=Farmine\n13=Darashia\n14=Liberty Bay\n15=Port Hope\n16=Svargrond\n17=Yalahar\n18=Gray Beach\n19=Krailos\n20=Rathleton\n21=Roshamuul\n22=Issavi\n24=Cobra Bastion\n25=Bounac\n26=Feyrist\n33=Blue Valley');"
	# personagem-modelo do Monk (o cadastro copia dele): igual ao Knight Sample, com a vocacao 9
	mysql "$DB_NOME" -e "INSERT INTO players (name, group_id, account_id, level, vocation, health, healthmax, experience, lookbody, lookfeet,
	lookhead, looklegs, looktype, maglevel, mana, manamax, soul, town_id, posx, posy, posz, conditions, cap, sex)
SELECT 'Monk Sample', group_id, account_id, 8, 9, 185, 185, 4200, lookbody, lookfeet, lookhead, looklegs, 128, 0, 90, 90, 100, town_id,
	posx, posy, posz, conditions, 470, sex FROM players WHERE name = 'Knight Sample'
	AND NOT EXISTS (SELECT 1 FROM (SELECT id FROM players WHERE name = 'Monk Sample') m) LIMIT 1;" \
		|| echo "   AVISO: nao consegui criar o Monk Sample"
	# troca as noticias de exemplo do MyAAC (so se ainda forem as de exemplo)
	mysql --default-character-set=utf8mb4 "$DB_NOME" -e "UPDATE myaac_news SET title = 'Bem-vindo ao FolgaOt!', body = '<p>O FolgaOt está no ar: o Tibia atual no protocolo 8.60. Crie sua conta, baixe o cliente na página <b>Baixar cliente</b> e venha jogar.</p><p>Veja o que tem de novo em <b>FolgaOt &raquo; Sistemas do FolgaOt</b>.</p>' WHERE type = 1 AND body LIKE '%MyAAC is just READY%';
DELETE FROM myaac_news WHERE type = 2 AND body LIKE '%my-aac.org%';"
	# aviso (uma vez): cliente instalado antes do dominio com HTTPS precisa ser baixado de novo
	if [ -z "$(mysql "$DB_NOME" -N -e "SELECT id FROM myaac_news WHERE title = 'Baixe o cliente novo do FolgaOt' LIMIT 1")" ]; then
		mysql --default-character-set=utf8mb4 "$DB_NOME" -e "INSERT INTO myaac_news (title, body, type, date, category, player_id, last_modified_by, last_modified_date, comments, article_text, article_image, hide)
			VALUES ('Baixe o cliente novo do FolgaOt', '<p>Se o seu cliente fica parado em <b>Carregando...</b> na abertura, baixe o instalador de novo na página <b>Baixar cliente</b> e instale por cima (as suas configurações ficam guardadas). O cliente novo já vem com o piso de Thais, o aviso de level e a atualização automática pelo site.</p>', 1, UNIX_TIMESTAMP(), 1, 0, 0, UNIX_TIMESTAMP(), '', '', '', 0);" 2> /dev/null || true
	fi
	# menu Comunidade: Guerras e PvP (sites instalados antes dela)
	if [ -z "$(mysql "$DB_NOME" -N -e "SELECT id FROM myaac_menu WHERE template = 'folgaot' AND link = 'guerras'")" ]; then
		mysql --default-character-set=utf8mb4 "$DB_NOME" -e "INSERT INTO myaac_menu (template, name, link, blank, color, category, ordering, enabled)
			SELECT 'folgaot', 'Guerras e PvP', 'guerras', 0, '', category, ordering, 1 FROM myaac_menu WHERE template = 'folgaot' AND link = 'guilds' LIMIT 1;"
	fi
	# menu Biblioteca: Monstros e Magias (sites instalados antes delas)
	for PAG in "monstros:Monstros" "magias:Magias" "hunts:Números das hunts"; do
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
	# emails (SMTP) e confirmacao de email ao criar conta: o configurar-email.sh guarda os dados em /etc/folgaot/email.conf
	if [ -f /etc/folgaot/email.conf ]; then
		"$DIR/configurar-email.sh" --aplicar || true
	else
		echo "   Emails do site desligados: para ligar a confirmacao de email ao criar conta, rode sudo ./configurar-email.sh"
	fi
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
