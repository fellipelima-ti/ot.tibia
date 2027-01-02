#!/usr/bin/env bash
# FolgaOt - protecao basica da VPS contra inundacao de conexoes (o preparar-vps.sh roda sozinho).
#
#  1) kernel: SYN cookies e filas maiores (aguenta SYN flood pequeno sem travar o login)
#  2) firewall (ufw): cada IP pode abrir no maximo 40 conexoes NOVAS por minuto nas portas 7171/7172 (o jogo normal
#     abre 2 por login; folgado para varios jogadores no mesmo IP, comum em internet de celular/CGNAT)
# Isto NAO segura um DDoS de verdade (esse enche o link antes de chegar aqui): para isso, veja CONEXAO_E_DDOS.md.
# Rodar de novo nao duplica nada.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode com sudo: sudo bash $0"
	exit 1
fi

cat > /etc/sysctl.d/99-folgaot.conf <<'CONF'
# FolgaOt: protecao contra inundacao de conexoes
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_max_syn_backlog = 4096
net.ipv4.tcp_synack_retries = 3
net.core.somaxconn = 1024
net.core.netdev_max_backlog = 4096
CONF
sysctl -q --system > /dev/null 2>&1 || sysctl -q -p /etc/sysctl.d/99-folgaot.conf > /dev/null 2>&1 || true
echo ">> kernel: SYN cookies e filas ajustados"

REGRAS=/etc/ufw/before.rules
if [ -f "$REGRAS" ]; then
	if ! grep -q 'FolgaOt inicio' "$REGRAS"; then
		cp "$REGRAS" "$REGRAS.antes-folgaot"
		# entra no fim da tabela filter (antes do primeiro COMMIT)
		awk 'BEGIN{feito=0} /^COMMIT/ && !feito {
			print "# FolgaOt inicio: limite de conexoes novas por IP nas portas do jogo"
			print "-A ufw-before-input -p tcp -m multiport --dports 7171,7172 -m conntrack --ctstate NEW -m hashlimit --hashlimit-above 40/minute --hashlimit-burst 30 --hashlimit-mode srcip --hashlimit-name folgaot_conn -j DROP"
			print "# FolgaOt fim"
			feito=1 }
			{ print }' "$REGRAS.antes-folgaot" > "$REGRAS"
	fi
	if ufw status 2> /dev/null | grep -q 'Status: active'; then
		if ufw reload > /dev/null 2>&1; then
			echo ">> firewall: limite de conexoes por IP nas portas 7171/7172 ligado"
		else
			echo "   AVISO: o ufw nao aceitou a regra; voltando as regras de antes"
			cp "$REGRAS.antes-folgaot" "$REGRAS" && ufw reload > /dev/null 2>&1 || true
		fi
	else
		echo "   (ufw desligado: a regra entra quando ele for ligado)"
	fi
else
	echo "   AVISO: ufw nao encontrado; so o ajuste do kernel foi feito"
fi
