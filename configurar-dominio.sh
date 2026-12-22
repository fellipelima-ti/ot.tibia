#!/usr/bin/env bash
# FolgaOt - liga o dominio no site, com HTTPS gratis (Let's Encrypt / certbot).
# Uso (na VPS, como root, na pasta do servidor):  sudo ./configurar-dominio.sh seudominio.com
#   1) confere se o dominio (e o www) aponta para o IP desta VPS (registro A no painel onde voce comprou o dominio);
#   2) poe o dominio no nginx e pede o certificado HTTPS (renova sozinho); o http passa a ir para o https;
#   3) atualiza o endereco do site no cliente (atualizacao automatica) e no MyAAC.
# Pede um email so para os avisos do Let's Encrypt (vencimento do certificado); ele fica so na VPS.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
SITE_CONF=/etc/nginx/sites-available/folgaot
DOMINIO="${1:-}"

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode como root: sudo ./configurar-dominio.sh seudominio.com"
	exit 1
fi
if [ -z "$DOMINIO" ]; then
	read -r -p "Dominio do site (ex.: folgaot.com.br, sem http e sem www): " DOMINIO
fi
DOMINIO="$(echo "$DOMINIO" | tr 'A-Z' 'a-z' | sed -e 's#^https\?://##' -e 's#^www\.##' -e 's#/.*##')"
if [ ! -f "$SITE_CONF" ]; then
	echo "O site ainda nao foi instalado (rode o preparar-vps.sh ou o instalar-site.sh)."
	exit 1
fi

echo ">> [1/4] Conferindo o DNS..."
IP="$(curl -4 -s --max-time 5 https://api.ipify.org || hostname -I | awk '{print $1}')"
apt-get install -y -qq dnsutils > /dev/null 2>&1 || true
ip_de() { dig +short A "$1" @1.1.1.1 2> /dev/null | grep -E '^[0-9.]+$' | tail -1; }
IP_DOM="$(ip_de "$DOMINIO")"
IP_WWW="$(ip_de "www.$DOMINIO")"
echo "   IP desta VPS:      $IP"
echo "   $DOMINIO aponta para:     ${IP_DOM:-(nada)}"
echo "   www.$DOMINIO aponta para: ${IP_WWW:-(nada)}"
if [ "$IP_DOM" != "$IP" ]; then
	echo
	echo "O dominio ainda nao aponta para esta VPS. No painel onde voce comprou o dominio (DNS), crie:"
	echo "   registro A   nome @    valor $IP"
	echo "   registro A   nome www  valor $IP"
	echo "Apague outros registros A/AAAA do @ e do www. A mudanca pode levar de alguns minutos a algumas horas."
	echo "Depois rode de novo: sudo ./configurar-dominio.sh $DOMINIO"
	exit 1
fi
NOMES=("-d" "$DOMINIO")
SERVER_NAMES="$DOMINIO"
if [ "$IP_WWW" = "$IP" ]; then
	NOMES+=("-d" "www.$DOMINIO")
	SERVER_NAMES="$DOMINIO www.$DOMINIO"
else
	echo "   (o www nao aponta para a VPS: o certificado sai so para $DOMINIO)"
fi

echo ">> [2/4] nginx com o dominio..."
if ! grep -q "managed by Certbot" "$SITE_CONF"; then
	sed -i "s/server_name .*;/server_name $SERVER_NAMES;/" "$SITE_CONF"
fi
nginx -t
systemctl reload nginx

echo ">> [3/4] Certificado HTTPS (Let's Encrypt)..."
apt-get install -y -qq certbot python3-certbot-nginx > /dev/null
read -r -p "Email para avisos do Let's Encrypt (vencimento do certificado): " EMAIL_LE
certbot --nginx --non-interactive --agree-tos --redirect -m "$EMAIL_LE" "${NOMES[@]}"
# o IP sozinho continua abrindo o site (http): o certbot deixa so o dominio no https
systemctl reload nginx

echo ">> [4/4] Endereco do site no cliente e no MyAAC..."
DB_NOME="$(grep -oP '^mysqlDatabase = "\K[^"]*' "$DIR/config.lua")"
if [ -n "$(mysql -N -e "SHOW TABLES FROM \`$DB_NOME\` LIKE 'myaac_settings';" 2> /dev/null)" ]; then
	find /var/www/folgaot/system/cache -mindepth 1 -type f ! -name index.html ! -name .htaccess -delete 2> /dev/null || true
fi
if [ -x "$DIR/publicar-cliente.sh" ]; then
	SITE_URL="https://$DOMINIO" "$DIR/publicar-cliente.sh" > /dev/null 2>&1 || echo "   (nao consegui republicar o cliente agora; rode o preparar-vps.sh depois)"
fi

echo
echo "Pronto: https://$DOMINIO (o certificado renova sozinho)."
echo "Se o navegador ainda mostrar o erro antigo, limpe o cache ou teste numa janela anonima."
