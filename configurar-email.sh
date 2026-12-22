#!/usr/bin/env bash
# FolgaOt - liga o envio de emails do site (SMTP) e a confirmacao de email ao criar conta.
# Uso (na VPS, como root, na pasta do servidor):  sudo ./configurar-email.sh
#   Pergunta o servidor SMTP, a porta, o usuario, o email de envio e a senha (digitada escondida, nao aparece na tela).
#   Os dados ficam em /etc/folgaot/email.conf (so o root le) e vao para as configuracoes do site (MyAAC).
#   Com isso: a conta nova recebe um link de confirmacao; sem confirmar, nao entra no site nem no jogo; quem confirma
#   ganha FolgaCoins de presente. As contas que ja existiam ficam confirmadas (ninguem e trancado).
#   sudo ./configurar-email.sh --aplicar    reaplica o que ja esta em /etc/folgaot/email.conf (o instalar-site.sh usa)
#   sudo ./configurar-email.sh --desligar   desliga a confirmacao (os emails continuam saindo)
#   sudo ./configurar-email.sh --status     mostra se o envio e a confirmacao estao ligados (sem mostrar a senha)
#   sudo ./configurar-email.sh --testar seu@email.com   manda um email de teste e mostra o erro, se houver
# Gmail: use uma "senha de app" (Conta Google > Seguranca > Verificacao em duas etapas > Senhas de app), nao a senha normal.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
CONF=/etc/folgaot/email.conf
PRESENTE_FOC="${FOLGAOT_FOC_CONFIRMAR:-10}"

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
	local site="${FOLGAOT_SITE_DIR:-/var/www/folgaot}"
	find "$site/system/cache" -mindepth 1 -type f ! -name index.html ! -name .htaccess -delete 2> /dev/null || true
	for servico in $(systemctl list-units --type=service --no-legend 'php*-fpm*' 2> /dev/null | awk '{print $1}'); do
		systemctl restart "$servico" 2> /dev/null || true
	done
}

if [ "${1:-}" = "--status" ]; then
	echo "Arquivo de configuracao: $( [ -f "$CONF" ] && echo "$CONF (existe)" || echo "nao existe (rode sudo ./configurar-email.sh)" )"
	mysql -N "$DB_NOME" -e "SELECT CONCAT(\`key\`, ' = ', IF(\`key\` = 'smtp_pass', IF(value = '', '(vazia)', '(definida)'), value)) FROM myaac_settings
		WHERE name = 'core' AND \`key\` IN ('mail_enabled', 'mail_option', 'mail_address', 'smtp_host', 'smtp_port', 'smtp_auth', 'smtp_user', 'smtp_pass', 'smtp_security', 'account_mail_verify')"
	exit 0
fi

if [ "${1:-}" = "--testar" ]; then
	# envia um email de teste com os dados de /etc/folgaot/email.conf e mostra o erro (sem mostrar a senha)
	DESTINO="${2:-}"
	[ -z "$DESTINO" ] && read -r -p "Mandar o email de teste para: " DESTINO
	if [ ! -f "$CONF" ]; then
		echo "Sem $CONF: rode sudo ./configurar-email.sh primeiro."
		exit 1
	fi
	# shellcheck disable=SC1090
	. "$CONF"
	SITE_DIR="${FOLGAOT_SITE_DIR:-/var/www/folgaot}"
	echo "Porta $SMTP_PORTA em $SMTP_HOST: $(timeout 5 bash -c "</dev/tcp/$SMTP_HOST/$SMTP_PORTA" 2> /dev/null && echo aberta || echo "FECHADA (o provedor da VPS bloqueia; tente a porta 465 ou peca para liberar)")"
	SITE_DIR="$SITE_DIR" SMTP_HOST="$SMTP_HOST" SMTP_PORTA="$SMTP_PORTA" SMTP_USUARIO="$SMTP_USUARIO" SMTP_REMETENTE="$SMTP_REMETENTE" \
	SMTP_SENHA="$SMTP_SENHA" DESTINO="$DESTINO" php <<'PHPTESTE'
<?php
require getenv('SITE_DIR') . '/vendor/autoload.php';
$m = new PHPMailer\PHPMailer\PHPMailer(true);
try {
	$m->isSMTP();
	$m->Host = getenv('SMTP_HOST');
	$m->Port = (int)getenv('SMTP_PORTA');
	$m->SMTPAuth = true;
	$m->Username = getenv('SMTP_USUARIO');
	$m->Password = getenv('SMTP_SENHA');
	$m->SMTPSecure = getenv('SMTP_PORTA') == '465' ? 'ssl' : 'tls';
	$m->CharSet = 'UTF-8';
	$m->setFrom(getenv('SMTP_REMETENTE'), 'FolgaOt');
	$m->addAddress(getenv('DESTINO'));
	$m->Subject = 'Teste de email do FolgaOt';
	$m->Body = 'Se voce recebeu este email, o envio do site do FolgaOt esta funcionando.';
	$m->send();
	echo "Email de teste enviado para " . getenv('DESTINO') . ". Veja a caixa de entrada e o spam.\n";
} catch (Exception $e) {
	echo "Nao enviou: " . $m->ErrorInfo . "\n";
	if (stripos($m->ErrorInfo, 'authenticate') !== false) {
		echo "Dica (Gmail): use uma senha de app de 16 letras (com a verificacao em duas etapas ligada), nao a senha normal.\n";
	}
}
PHPTESTE
	exit 0
fi

if [ "${1:-}" = "--desligar" ]; then
	definir account_mail_verify false
	limpar_cache
	echo "Confirmacao de email desligada."
	exit 0
fi

if [ "${1:-}" != "--aplicar" ]; then
	echo "Dados do servidor de email (SMTP). Enter mantem o valor entre colchetes."
	ANT_HOST="smtp.gmail.com"; ANT_PORTA="587"; ANT_USUARIO=""; ANT_REMETENTE=""
	if [ -f "$CONF" ]; then
		# shellcheck disable=SC1090
		. "$CONF"
		ANT_HOST="$SMTP_HOST"; ANT_PORTA="$SMTP_PORTA"; ANT_USUARIO="$SMTP_USUARIO"; ANT_REMETENTE="$SMTP_REMETENTE"
	fi
	# um email digitado no lugar do servidor (erro comum) volta para o padrao do Gmail
	case "$ANT_HOST" in *@*) ANT_HOST="smtp.gmail.com" ;; esac
	while true; do
		read -r -p "Servidor SMTP (para Gmail: smtp.gmail.com) [$ANT_HOST]: " SMTP_HOST; SMTP_HOST="${SMTP_HOST:-$ANT_HOST}"
		case "$SMTP_HOST" in
			*@*) echo "   Isso e um email. Aqui vai o servidor: para Gmail, smtp.gmail.com (ou so aperte Enter)." ;;
			*) break ;;
		esac
	done
	read -r -p "Porta (587 = TLS, 465 = SSL) [$ANT_PORTA]: " SMTP_PORTA; SMTP_PORTA="${SMTP_PORTA:-$ANT_PORTA}"
	read -r -p "Usuario (o email que envia) [$ANT_USUARIO]: " SMTP_USUARIO; SMTP_USUARIO="${SMTP_USUARIO:-$ANT_USUARIO}"
	read -r -p "Email que aparece como remetente [${ANT_REMETENTE:-$SMTP_USUARIO}]: " SMTP_REMETENTE
	SMTP_REMETENTE="${SMTP_REMETENTE:-${ANT_REMETENTE:-$SMTP_USUARIO}}"
	if [ "$SMTP_HOST" = "smtp.gmail.com" ] && [ "$SMTP_REMETENTE" != "$SMTP_USUARIO" ]; then
		echo "   Gmail so envia como a propria conta do login: o remetente passa a ser $SMTP_USUARIO."
		SMTP_REMETENTE="$SMTP_USUARIO"
	fi
	read -r -s -p "Senha do email (Gmail: a senha de app de 16 letras da conta $SMTP_USUARIO; nao aparece enquanto digita; Enter mantem a atual): " SMTP_SENHA_NOVA; echo
	SMTP_SENHA_NOVA="${SMTP_SENHA_NOVA// /}"  # a senha de app do Google aparece com espacos; sem eles tambem vale
	if [ -n "$SMTP_SENHA_NOVA" ]; then
		SMTP_SENHA="$SMTP_SENHA_NOVA"
	elif [ -z "${SMTP_SENHA:-}" ]; then
		echo "Falta a senha."
		exit 1
	fi
	mkdir -p /etc/folgaot
	umask 077
	{
		printf 'SMTP_HOST=%q\n' "$SMTP_HOST"
		printf 'SMTP_PORTA=%q\n' "$SMTP_PORTA"
		printf 'SMTP_USUARIO=%q\n' "$SMTP_USUARIO"
		printf 'SMTP_REMETENTE=%q\n' "$SMTP_REMETENTE"
		printf 'SMTP_SENHA=%q\n' "$SMTP_SENHA"
	} > "$CONF"
	chmod 600 "$CONF"
	chown root:root "$CONF"
fi

if [ ! -f "$CONF" ]; then
	echo "Sem $CONF: rode sudo ./configurar-email.sh para configurar."
	exit 0
fi
# shellcheck disable=SC1090
. "$CONF"
SEGURANCA=2  # TLS
[ "$SMTP_PORTA" = "465" ] && SEGURANCA=1  # SSL

JA_LIGADO="$(mysql -N "$DB_NOME" -e "SELECT value FROM myaac_settings WHERE name = 'core' AND \`key\` = 'account_mail_verify'" 2> /dev/null || true)"

definir mail_enabled true
definir mail_option 1
definir mail_address "$SMTP_REMETENTE"
definir smtp_host "$SMTP_HOST"
definir smtp_port "$SMTP_PORTA"
definir smtp_auth true
definir smtp_user "$SMTP_USUARIO"
definir smtp_pass "$SMTP_SENHA"
definir smtp_security "$SEGURANCA"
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
echo "Pronto: emails pelo $SMTP_HOST ($SMTP_USUARIO) e confirmacao de email ligada (presente: $PRESENTE_FOC FOC)."
echo "Teste: crie uma conta nova no site com um email seu e veja se o link chega (olhe o spam)."
