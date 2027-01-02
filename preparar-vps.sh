#!/usr/bin/env bash
# FolgaOt - prepara uma VPS nova (Ubuntu 22.04 / 24.04) e deixa o servidor e o site no ar.
#
# Na VPS, logado como root (ssh root@IP_DA_VPS), rode:
#   curl -fsSL https://raw.githubusercontent.com/fellipelima-ti/ot.tibia/claude/jolly-cerf-yen2gz/preparar-vps.sh | bash
#
# Faz tudo:
#  1) atualiza o Ubuntu, fuso horario de Sao Paulo e memoria extra (swap) de seguranca
#  2) baixa o FolgaOt em /opt/folgaot (ou atualiza, se ja existir)
#  3) roda o install.sh (servidor + banco + servico que liga sozinho) com o IP publico da VPS
#  4) roda o instalar-site.sh (site MyAAC no nginx) e publica o cliente para download no site
#  5) firewall: so SSH, 7171, 7172, 80 e 443; fail2ban contra tentativas de senha no SSH
#  6) backup diario do banco em /opt/backups (guarda 7 dias)
# Pode rodar de novo para atualizar: nada do banco e apagado.
set -euo pipefail

REPO="https://github.com/fellipelima-ti/ot.tibia"
BRANCH="claude/jolly-cerf-yen2gz"
DIR="/opt/folgaot"

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode como root (entre com: ssh root@IP_DA_VPS)."
	exit 1
fi

echo ">> [1/6] Atualizando o Ubuntu..."
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
apt-get update -qq
apt-get upgrade -y -qq > /dev/null
apt-get install -y -qq git curl xz-utils ufw fail2ban > /dev/null
timedatectl set-timezone America/Sao_Paulo 2> /dev/null || true
# swap de 4 GB: evita o servidor cair se a memoria apertar (o mapa inteiro usa uns 4 GB)
if [ "$(swapon --show --noheadings | wc -l)" = "0" ]; then
	fallocate -l 4G /swapfile && chmod 600 /swapfile && mkswap /swapfile > /dev/null && swapon /swapfile
	grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
	echo "   swap de 4 GB criado."
fi
MEM_GB="$(free -g | awk '/^Mem:/ {print $2}')"
if [ "$MEM_GB" -lt 7 ]; then
	echo "   AVISO: a VPS tem ${MEM_GB} GB de RAM. Com o mapa inteiro o servidor usa uns 4 GB; o ideal e 8 GB."
fi

# FolgaOt antigo (otserver-860, servico "helblazer" em /opt/helblazer) na mesma VPS: ele usa as portas 7171/7172 e o
# site em /var/www/folgaot. Desliga o servico antigo (os arquivos e o banco dele ficam como estao) e guarda o site antigo.
if systemctl list-unit-files 2> /dev/null | grep -q '^helblazer\.service'; then
	echo "   FolgaOt antigo encontrado: desligando o servico helblazer (arquivos em /opt/helblazer e banco ficam guardados)."
	systemctl disable --now helblazer > /dev/null 2>&1 || true
fi
if [ -f /var/www/folgaot/config.local.php ] && grep -q "/opt/helblazer" /var/www/folgaot/config.local.php; then
	ANTIGO="/var/www/folgaot-antigo-$(date +%F-%H%M)"
	mv /var/www/folgaot "$ANTIGO"
	echo "   Site antigo guardado em $ANTIGO (o site novo vai para /var/www/folgaot)."
fi

echo ">> [2/6] Baixando o FolgaOt em $DIR..."
git config --global --get-all safe.directory 2>/dev/null | grep -qxF "$DIR" || git config --global --add safe.directory "$DIR"
if [ -d "$DIR/.git" ]; then
	git -C "$DIR" fetch -q origin "$BRANCH"
	git -C "$DIR" checkout -q -B "$BRANCH" "origin/$BRANCH"
else
	git clone -q -b "$BRANCH" "$REPO" "$DIR"
fi

IP="$(curl -4 -s --max-time 5 https://api.ipify.org || hostname -I | awk '{print $1}')"

echo ">> [3/6] Instalando o servidor (compila; leva alguns minutos)..."
# firewall antes do install.sh: assim ele ja libera 7171 e 7172
ufw allow OpenSSH > /dev/null
ufw allow 7171/tcp > /dev/null
ufw allow 7172/tcp > /dev/null
ufw allow 80/tcp > /dev/null
ufw allow 443/tcp > /dev/null
ufw --force enable > /dev/null
cd "$DIR"
./install.sh "$IP"

echo ">> [4/6] Instalando o site..."
./instalar-site.sh

echo "   publicando o cliente para download no site..."
./publicar-cliente.sh "$IP" || echo "   (nao deu para publicar o cliente agora; rode depois: ./publicar-cliente.sh $IP)"

echo ">> [5/6] Protecao do SSH (fail2ban) e contra inundacao de conexoes..."
systemctl enable --now fail2ban > /dev/null 2>&1 || true
bash "$DIR/configurar-protecao.sh" || echo "   (protecao de conexoes nao aplicada; rode depois: bash $DIR/configurar-protecao.sh)"

echo ">> [6/6] Backup diario do banco..."
mkdir -p /opt/backups
chmod 700 /opt/backups
cat > /etc/cron.daily/folgaot-backup <<'EOF'
#!/bin/sh
# FolgaOt: copia do banco todo dia, guarda 7 dias
mysqldump --single-transaction folgaot | gzip > /opt/backups/folgaot-$(date +%F).sql.gz
find /opt/backups -name 'folgaot-*.sql.gz' -mtime +7 -delete
EOF
chmod 755 /etc/cron.daily/folgaot-backup
/etc/cron.daily/folgaot-backup

echo ">> Autoteste (espera o servidor terminar de carregar o mapa)..."
for i in $(seq 1 36); do ss -ltn 2> /dev/null | grep -q ':7171 ' && break; sleep 5; done
bash "$DIR/testar-vps.sh" || true

echo
echo "=============================================="
echo " FolgaOt no ar na VPS!"
echo " IP do servidor: $IP (porta 7171)"
echo " Site: http://$IP  (termine em http://$IP/install)"
echo " Cliente para os jogadores: no site, pagina Baixar cliente (/downloads/FolgaOt.zip)"
echo " Console do servidor: journalctl -u folgaot -f"
echo " Backups do banco:    /opt/backups"
echo " Atualizar no futuro: rode este mesmo comando de novo."
echo " Testar tudo:         bash $DIR/testar-vps.sh  (e o roteiro: $DIR/ROTEIRO_DE_TESTE.md)"
echo " Backup fora da VPS:  bash $DIR/configurar-backup-fora.sh"
echo " Avisos no Discord:   bash $DIR/configurar-discord.sh"
echo "=============================================="
