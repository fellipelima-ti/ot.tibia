#!/usr/bin/env bash
# FolgaOt - copia o backup diario do banco para fora da VPS (Google Drive, Dropbox, OneDrive, Backblaze...).
# Se a VPS morrer, o backup de /opt/backups morre junto; com isto fica uma copia na sua nuvem.
#
# Rode na VPS, como root:  sudo bash /opt/folgaot/configurar-backup-fora.sh
#  1) instala o rclone
#  2) se ainda nao tiver, abre o assistente do rclone para voce conectar a sua nuvem (o login e feito por voce,
#     no navegador; a senha nunca passa por este script). Dica para Google Drive: escolha "drive", deixe
#     client_id/secret em branco, scope 1, e em "Use web browser" responda n: ele mostra um comando para rodar no
#     seu computador (que tem navegador) e voce cola o resultado de volta.
#  3) liga a copia diaria (logo depois do backup das 6h) e guarda 30 dias na nuvem
# Rodar de novo: so testa e mostra o que ja esta na nuvem.
set -euo pipefail

CONF=/etc/folgaot/backup-fora.conf
PASTA_NUVEM="FolgaOt-backups"

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode com sudo: sudo bash $0"
	exit 1
fi
mkdir -p /etc/folgaot
chmod 700 /etc/folgaot

if ! command -v rclone > /dev/null; then
	echo ">> Instalando o rclone..."
	apt-get install -y -qq rclone > /dev/null 2>&1 || curl -fsSL https://rclone.org/install.sh | bash > /dev/null
fi

REMOTO=""
[ -f "$CONF" ] && REMOTO="$(grep -oP '^REMOTO=\K.*' "$CONF" || true)"
if [ -z "$REMOTO" ] || ! rclone listremotes | grep -qx "$REMOTO:"; then
	if [ -z "$(rclone listremotes)" ]; then
		echo
		echo ">> Nenhuma nuvem conectada ainda. Vai abrir o assistente do rclone:"
		echo "   n (new remote) -> nome: nuvem -> escolha o servico (ex.: drive) -> siga as perguntas."
		echo
		rclone config
	fi
	REMOTO="$(rclone listremotes | head -1 | tr -d ':')"
	if [ -z "$REMOTO" ]; then
		echo "Nenhuma nuvem configurada. Rode de novo quando quiser."
		exit 1
	fi
	echo "REMOTO=$REMOTO" > "$CONF"
	chmod 600 "$CONF"
fi
echo ">> Nuvem: $REMOTO (pasta $PASTA_NUVEM)"

cat > /etc/cron.daily/folgaot-backup-fora <<EOF
#!/bin/sh
# FolgaOt: copia os backups recentes do banco para a nuvem ($REMOTO:$PASTA_NUVEM) e guarda 30 dias la
rclone copy /opt/backups "$REMOTO:$PASTA_NUVEM" --max-age 48h --include 'folgaot-*.sql.gz' -q
rclone delete "$REMOTO:$PASTA_NUVEM" --min-age 30d --include 'folgaot-*.sql.gz' -q
EOF
chmod 755 /etc/cron.daily/folgaot-backup-fora

echo ">> Enviando os backups de agora..."
/etc/cron.daily/folgaot-backup-fora
echo ">> Na nuvem agora:"
rclone ls "$REMOTO:$PASTA_NUVEM" | tail -10
echo
echo "Pronto: todo dia o backup novo vai para $REMOTO:$PASTA_NUVEM (guarda 30 dias)."
echo "Para restaurar: rclone copy $REMOTO:$PASTA_NUVEM/folgaot-AAAA-MM-DD.sql.gz /tmp/ && zcat /tmp/folgaot-*.sql.gz | mysql folgaot"
