#!/usr/bin/env bash
# FolgaOt - liga o envio de emails do site e a confirmacao de email ao criar conta.
# Uso (na VPS, como root, na pasta do servidor):  sudo ./configurar-email.sh [dominio]
#   Sem senha nenhuma: o proprio servidor envia os emails (postfix so para envio, ouvindo so na propria VPS), com o
#   remetente no-reply@SEUDOMINIO e assinatura DKIM. No fim mostra 3 registros TXT para por no DNS do dominio (SPF, DKIM
#   e DMARC): com eles os emails nao caem no spam. O dominio vem do HTTPS do site (configurar-dominio.sh) ou do argumento.
#   Com isso: a conta nova recebe um link de confirmacao; sem confirmar, nao entra no site nem no jogo; quem confirma
#   ganha FolgaCoins de presente. As contas que ja existiam ficam confirmadas (ninguem e trancado).
#   sudo ./configurar-email.sh --aplicar    reaplica o que ja esta em /etc/folgaot/email.conf (o instalar-site.sh usa)
#   sudo ./configurar-email.sh --status     mostra o modo, o remetente e se a confirmacao esta ligada
#   sudo ./configurar-email.sh --testar seu@email.com   manda um email de teste e mostra o erro, se houver
#   sudo ./configurar-email.sh --dns        mostra de novo os registros do DNS
#   sudo ./configurar-email.sh --desligar   desliga a confirmacao de email
#   sudo ./configurar-email.sh --smtp       alternativa so se o provedor da VPS bloquear a porta 25: envia por um
#                                           servico de email (SMTP) com usuario e chave desse servico
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
CONF=/etc/folgaot/email.conf
SITE_DIR="${FOLGAOT_SITE_DIR:-/var/www/folgaot}"
PRESENTE_FOC="${FOLGAOT_FOC_CONFIRMAR:-10}"
SELETOR=folgaot

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode como root: sudo ./configurar-email.sh"
	exit 1
fi
DB_NOME="$(grep -oP '^mysqlDatabase = "\K[^"]*' "$DIR/config.lua")"
sql() { mysql --default-character-set=utf8mb4 "$DB_NOME" -e "$1"; }
esc() { printf "%s" "$1" | sed -e 's/\\/\\\\/g' -e "s/'/''/g"; }

if [ -z "$(mysql -N -e "SHOW TABLES FROM \`$DB_NOME\` LIKE 'myaac_settings';" 2> /dev/null)" ]; then
	echo "O site ainda nao foi instalado (rode o instalar-site.sh e termine o /install no navegador)."
	exit 1
fi

definir() { # definir chave valor
	sql "DELETE FROM myaac_settings WHERE name = 'core' AND \`key\` = '$(esc "$1")';
INSERT INTO myaac_settings (name, \`key\`, value) VALUES ('core', '$(esc "$1")', '$(esc "$2")');"
}

# o MyAAC guarda as configuracoes em cache (arquivos em system/cache, por 10 min): apaga e reinicia o PHP do site
limpar_cache() {
	find "$SITE_DIR/system/cache" -mindepth 1 -type f ! -name index.html ! -name .htaccess -delete 2> /dev/null || true
	for servico in $(systemctl list-units --type=service --no-legend 'php*-fpm*' 2> /dev/null | awk '{print $1}'); do
		systemctl restart "$servico" 2> /dev/null || true
	done
}

gravar_conf() { # gravar_conf CHAVE=valor ...
	mkdir -p /etc/folgaot
	umask 077
	: > "$CONF"
	for par in "$@"; do
		printf '%s=%q\n' "${par%%=*}" "${par#*=}" >> "$CONF"
	done
	chmod 600 "$CONF"
	chown root:root "$CONF"
}

ip_da_vps() { curl -4 -s --max-time 5 https://api.ipify.org || hostname -I | awk '{print $1}'; }

porta25() {
	timeout 5 bash -c '</dev/tcp/gmail-smtp-in.l.google.com/25' 2> /dev/null && echo "aberta (ok)" \
		|| echo "FECHADA: o provedor da VPS bloqueia o envio direto; peca ao suporte para liberar a porta 25 (ou use --smtp)"
}

mostrar_dns() { # mostrar_dns dominio
	local dominio="$1" chave
	chave="$(tr -d '\n' < "/etc/opendkim/keys/$dominio/$SELETOR.txt" 2> /dev/null | grep -oP '"\K[^"]+' | tr -d '\n' || true)"
	echo
	echo "=============================================="
	echo " Registros para o DNS de $dominio (no painel onde voce comprou o dominio):"
	echo
	echo " 1) SPF   - tipo TXT, nome @"
	echo "    v=spf1 ip4:$(ip_da_vps) ~all"
	echo
	echo " 2) DKIM  - tipo TXT, nome $SELETOR._domainkey"
	echo "    ${chave:-(chave nao encontrada: rode sudo ./configurar-email.sh de novo)}"
	echo
	echo " 3) DMARC - tipo TXT, nome _dmarc"
	echo "    v=DMARC1; p=none"
	echo
	echo " Se ja existir um TXT com v=spf1 no @, junte os dois num so (um dominio tem um SPF so)."
	echo " Tambem ajuda: no painel da VPS, ponha o DNS reverso (PTR) do IP como $dominio."
	echo "=============================================="
}

dominio_do_site() {
	grep -oP 'server_name\s+\K[^ ;]+' /etc/nginx/sites-available/folgaot 2> /dev/null | grep -v '^_$' | head -1 || true
}

case "${1:-}" in
	--status)
		if [ -f "$CONF" ]; then
			# shellcheck disable=SC1090
			. "$CONF"
			echo "Modo: ${MODO:-smtp}   Remetente: ${REMETENTE:-${SMTP_REMETENTE:-?}}"
		else
			echo "Email ainda nao configurado (rode sudo ./configurar-email.sh)."
		fi
		mysql -N "$DB_NOME" -e "SELECT CONCAT(\`key\`, ' = ', IF(\`key\` = 'smtp_pass', IF(value = '', '(vazia)', '(definida)'), value)) FROM myaac_settings
			WHERE name = 'core' AND \`key\` IN ('mail_enabled', 'mail_address', 'smtp_host', 'smtp_port', 'smtp_auth', 'smtp_pass', 'account_mail_verify')"
		exit 0
		;;
	--dns)
		DOM="${2:-}"
		if [ -z "$DOM" ] && [ -f "$CONF" ]; then
			# shellcheck disable=SC1090
			. "$CONF"; DOM="${DOMINIO:-}"
		fi
		mostrar_dns "${DOM:-$(dominio_do_site)}"
		exit 0
		;;
	--desligar)
		definir account_mail_verify false
		limpar_cache
		echo "Confirmacao de email desligada."
		exit 0
		;;
	--testar)
		DESTINO="${2:-}"
		[ -z "$DESTINO" ] && read -r -p "Mandar o email de teste para: " DESTINO
		[ -f "$CONF" ] || { echo "Sem $CONF: rode sudo ./configurar-email.sh primeiro."; exit 1; }
		# shellcheck disable=SC1090
		. "$CONF"
		if [ "${MODO:-smtp}" = "local" ]; then
			echo "Porta 25 para fora (envio direto): $(porta25)"
			HOST=127.0.0.1; PORTA=25; USUARIO=""; SENHA=""; DE="$REMETENTE"
		else
			HOST="$SMTP_HOST"; PORTA="$SMTP_PORTA"; USUARIO="$SMTP_USUARIO"; SENHA="$SMTP_SENHA"; DE="$SMTP_REMETENTE"
			echo "Porta $PORTA em $HOST: $(timeout 5 bash -c "</dev/tcp/$HOST/$PORTA" 2> /dev/null && echo aberta || echo FECHADA)"
		fi
		SITE_DIR="$SITE_DIR" HOST="$HOST" PORTA="$PORTA" USUARIO="$USUARIO" SENHA="$SENHA" DE="$DE" DESTINO="$DESTINO" php <<'PHPTESTE'
<?php
require getenv('SITE_DIR') . '/vendor/autoload.php';
$m = new PHPMailer\PHPMailer\PHPMailer(true);
try {
	$m->isSMTP();
	$m->Host = getenv('HOST');
	$m->Port = (int)getenv('PORTA');
	if (getenv('USUARIO') !== '') {
		$m->SMTPAuth = true;
		$m->Username = getenv('USUARIO');
		$m->Password = getenv('SENHA');
		$m->SMTPSecure = getenv('PORTA') == '465' ? 'ssl' : 'tls';
	} else {
		$m->SMTPAuth = false;
		$m->SMTPAutoTLS = false;
	}
	$m->CharSet = 'UTF-8';
	$m->setFrom(getenv('DE'), 'FolgaOt');
	$m->addAddress(getenv('DESTINO'));
	$m->Subject = 'Teste de email do FolgaOt';
	$m->Body = 'Se voce recebeu este email, o envio do site do FolgaOt esta funcionando.';
	$m->send();
	echo "Email de teste entregue ao servidor de envio para " . getenv('DESTINO') . ". Veja a caixa de entrada e o spam.\n";
} catch (Exception $e) {
	echo "Nao enviou: " . $m->ErrorInfo . "\n";
}
PHPTESTE
		if [ "${MODO:-smtp}" = "local" ]; then
			sleep 4
			echo "Resultado da entrega (postfix):"
			journalctl -u postfix@- -u postfix --since "-2 min" --no-pager 2> /dev/null | grep -E "status=|reject|error" | tail -3 | sed -e 's/^/   /' || true
		fi
		exit 0
		;;
esac

if [ "${1:-}" = "--smtp" ]; then
	echo "Envio por um servico de email (SMTP). Use um servico de envio (ex.: Brevo, SendGrid, Mailgun) com uma chave"
	echo "propria para isso; nao use a senha da sua conta pessoal. A chave e digitada escondida e fica so nesta VPS."
	read -r -p "Servidor SMTP do servico: " SMTP_HOST
	read -r -p "Porta (587 = TLS, 465 = SSL) [587]: " SMTP_PORTA; SMTP_PORTA="${SMTP_PORTA:-587}"
	read -r -p "Usuario do servico: " SMTP_USUARIO
	read -r -p "Remetente (ex.: no-reply@seudominio): " SMTP_REMETENTE
	read -r -s -p "Chave do servico (nao aparece enquanto digita): " SMTP_SENHA; echo
	gravar_conf MODO=smtp SMTP_HOST="$SMTP_HOST" SMTP_PORTA="$SMTP_PORTA" SMTP_USUARIO="$SMTP_USUARIO" \
		SMTP_REMETENTE="$SMTP_REMETENTE" SMTP_SENHA="$SMTP_SENHA"
elif [ "${1:-}" != "--aplicar" ]; then
	# ---------------------------------------------------------------- envio pelo proprio servidor (sem senha)
	DOMINIO="${1:-$(dominio_do_site)}"
	if [ -z "$DOMINIO" ]; then
		read -r -p "Dominio do site (ex.: folgaot.com.br): " DOMINIO
	fi
	DOMINIO="$(echo "$DOMINIO" | tr 'A-Z' 'a-z' | sed -e 's#^https\?://##' -e 's#^www\.##' -e 's#/.*##')"
	REMETENTE="no-reply@$DOMINIO"
	echo ">> Instalando o envio de email (postfix so para envio, ouvindo so na propria VPS) e a assinatura DKIM..."
	export DEBIAN_FRONTEND=noninteractive
	echo "postfix postfix/main_mailer_type select Internet Site" | debconf-set-selections
	echo "postfix postfix/mailname string $DOMINIO" | debconf-set-selections
	apt-get install -y -qq postfix opendkim opendkim-tools > /dev/null
	echo "$DOMINIO" > /etc/mailname
	postconf -e "myhostname = $DOMINIO" "mydomain = $DOMINIO" "myorigin = \$mydomain" \
		"inet_interfaces = loopback-only" "inet_protocols = ipv4" "mydestination = localhost" \
		"relayhost =" "smtp_tls_security_level = may" \
		"milter_default_action = accept" "milter_protocol = 6" \
		"smtpd_milters = inet:127.0.0.1:8891" "non_smtpd_milters = inet:127.0.0.1:8891"
	# DKIM: chave do dominio (gera so uma vez)
	mkdir -p "/etc/opendkim/keys/$DOMINIO"
	if [ ! -f "/etc/opendkim/keys/$DOMINIO/$SELETOR.private" ]; then
		opendkim-genkey -b 2048 -d "$DOMINIO" -D "/etc/opendkim/keys/$DOMINIO" -s "$SELETOR" > /dev/null 2>&1
	fi
	chown -R opendkim:opendkim /etc/opendkim
	chmod 700 "/etc/opendkim/keys/$DOMINIO"
	echo "$SELETOR._domainkey.$DOMINIO $DOMINIO:$SELETOR:/etc/opendkim/keys/$DOMINIO/$SELETOR.private" > /etc/opendkim/KeyTable
	echo "*@$DOMINIO $SELETOR._domainkey.$DOMINIO" > /etc/opendkim/SigningTable
	printf '127.0.0.1\nlocalhost\n' > /etc/opendkim/TrustedHosts
	cat > /etc/opendkim.conf <<EOF
Syslog yes
UMask 007
Mode sv
Canonicalization relaxed/simple
KeyTable /etc/opendkim/KeyTable
SigningTable refile:/etc/opendkim/SigningTable
ExternalIgnoreList /etc/opendkim/TrustedHosts
InternalHosts /etc/opendkim/TrustedHosts
Socket inet:8891@127.0.0.1
PidFile /run/opendkim/opendkim.pid
UserID opendkim
EOF
	systemctl enable opendkim postfix > /dev/null 2>&1 || true
	systemctl restart opendkim postfix
	# guarda o modo sem senha nenhuma (substitui a configuracao antiga, que tinha senha)
	gravar_conf MODO=local DOMINIO="$DOMINIO" REMETENTE="$REMETENTE"
	echo "   Porta 25 para fora: $(porta25)"
fi

[ -f "$CONF" ] || { echo "Sem $CONF: rode sudo ./configurar-email.sh para configurar."; exit 0; }
# shellcheck disable=SC1090
. "$CONF"

JA_LIGADO="$(mysql -N "$DB_NOME" -e "SELECT value FROM myaac_settings WHERE name = 'core' AND \`key\` = 'account_mail_verify'" 2> /dev/null || true)"

definir mail_enabled true
definir mail_option 1
if [ "${MODO:-smtp}" = "local" ]; then
	definir mail_address "$REMETENTE"
	definir smtp_host 127.0.0.1
	definir smtp_port 25
	definir smtp_auth false
	definir smtp_user ""
	definir smtp_pass ""
	definir smtp_security 0
else
	SEGURANCA=2  # TLS
	[ "$SMTP_PORTA" = "465" ] && SEGURANCA=1  # SSL
	definir mail_address "$SMTP_REMETENTE"
	definir smtp_host "$SMTP_HOST"
	definir smtp_port "$SMTP_PORTA"
	definir smtp_auth true
	definir smtp_user "$SMTP_USUARIO"
	definir smtp_pass "$SMTP_SENHA"
	definir smtp_security "$SEGURANCA"
fi
definir smtp_debug false
# conta nova: confirma o email; email unico por conta, sem truques com "+"; boas-vindas por email
definir account_mail_verify true
definir account_mail_unique true
definir account_mail_block_plus_sign true
definir account_welcome_mail true
definir account_mail_change 2
# presente por confirmar o email (FolgaCoins = accounts.coins)
definir account_mail_confirmed_reward true
definir account_mail_confirmed_reward_coins "$PRESENTE_FOC"
# senha errada demais no site: bloqueia o IP por um tempo
definir account_login_ipban_protection true
definir account_login_attempts_limit 5
definir account_login_ban_time 30

if [ "$JA_LIGADO" != "true" ]; then
	# primeira vez: as contas que ja existiam ficam confirmadas (ninguem fica trancado fora do jogo)
	sql "UPDATE accounts SET email_verified = 1 WHERE email_verified = 0;"
	echo "As contas que ja existiam foram marcadas como confirmadas."
fi
limpar_cache

if [ "${MODO:-smtp}" = "local" ]; then
	echo "Pronto: o site envia os emails como $REMETENTE, sem senha nenhuma; confirmacao de email ligada (presente: $PRESENTE_FOC FOC)."
	[ "${1:-}" != "--aplicar" ] && mostrar_dns "$DOMINIO"
else
	echo "Pronto: emails pelo $SMTP_HOST e confirmacao de email ligada (presente: $PRESENTE_FOC FOC)."
fi
echo "Teste: sudo ./configurar-email.sh --testar seu@email.com"
