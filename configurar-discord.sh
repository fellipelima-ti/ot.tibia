#!/usr/bin/env bash
# FolgaOt - liga os avisos automaticos no Discord (boss derrotado, level alto, invasao, evento, corrida ao level).
#
# No Discord: configuracoes do canal > Integracoes > Webhooks > Novo webhook > Copiar URL.
# Na VPS, como root:  sudo bash /opt/folgaot/configurar-discord.sh
# A URL e digitada escondida aqui e fica em /etc/folgaot/discord_webhook (so o root e o usuario do servidor leem).
# Nao mande a URL para ninguem: quem tem a URL posta no seu canal.
# Para desligar: sudo rm /etc/folgaot/discord_webhook
set -euo pipefail
USUARIO="otserver"
ARQ=/etc/folgaot/discord_webhook

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode com sudo: sudo bash $0"
	exit 1
fi
mkdir -p /etc/folgaot
chmod 755 /etc/folgaot
if [ -s "$ARQ" ]; then
	echo "Ja existe um webhook salvo. Enter para manter, ou cole uma URL nova."
fi
read -r -s -p "URL do webhook do Discord (nao aparece na tela): " URL
echo
if [ -n "$URL" ]; then
	case "$URL" in
		https://discord.com/api/webhooks/*|https://discordapp.com/api/webhooks/*) ;;
		*) echo "Isso nao parece uma URL de webhook do Discord."; exit 1 ;;
	esac
	umask 027
	printf '%s' "$URL" > "$ARQ"
fi
[ -s "$ARQ" ] || { echo "Nenhum webhook salvo."; exit 1; }
chown root:"$USUARIO" "$ARQ" 2> /dev/null || true
chmod 640 "$ARQ"
if curl -s -m 10 -o /dev/null -w '%{http_code}' -H 'Content-Type: application/json' \
		-d '{"username":"FolgaOt","content":"Avisos do FolgaOt ligados neste canal!"}' "$(cat "$ARQ")" | grep -q '^20'; then
	echo "Pronto: mandei uma mensagem de teste no canal. O servidor passa a avisar sozinho (sem reiniciar)."
else
	echo "AVISO: o Discord nao aceitou a mensagem de teste. Confira a URL e rode de novo."
fi
