#!/usr/bin/env bash
# FolgaOt - autoteste da VPS: confere sozinho se esta tudo no ar depois de uma atualizacao.
#
# Rode na VPS (o preparar-vps.sh tambem roda no fim):  sudo bash /opt/folgaot/testar-vps.sh
# Mostra OK / AVISO / FALHA para cada item e, no fim, quantas falhas teve. Nao muda nada.
set -uo pipefail

DIR="${FOLGAOT_DIR:-/opt/folgaot}"
SITE="${FOLGAOT_SITE_DIR:-/var/www/folgaot}"
SERVICO="folgaot"
FALHAS=0
AVISOS=0

ok()    { printf '  \033[32mOK\033[0m     %s\n' "$*"; }
aviso() { printf '  \033[33mAVISO\033[0m  %s\n' "$*"; AVISOS=$((AVISOS + 1)); }
falha() { printf '  \033[31mFALHA\033[0m  %s\n' "$*"; FALHAS=$((FALHAS + 1)); }

echo "== Servidor do jogo"
if systemctl is-active --quiet "$SERVICO" 2> /dev/null; then
	ok "servico $SERVICO ligado"
else
	falha "servico $SERVICO desligado (veja: journalctl -u $SERVICO -n 100)"
fi
for porta in 7171 7172; do
	if ss -ltn 2> /dev/null | grep -q ":$porta "; then
		ok "porta $porta aberta"
	else
		falha "porta $porta fechada (o servidor ainda esta carregando o mapa? espere 1-2 min e rode de novo)"
	fi
done
# erros de script desde que o servidor ligou (so os ultimos 30 min do console)
ERROS="$(journalctl -u "$SERVICO" --since '-30 min' --no-pager 2> /dev/null | grep -ciE 'lua script error|\[error|attempt to (index|call|compare|perform)')"
if ! journalctl -u "$SERVICO" -n 1 --no-pager > /dev/null 2>&1; then
	aviso "nao deu para ler o console do servidor (journalctl)"
elif [ "${ERROS:-0}" = "0" ]; then
	ok "nenhum erro de script no console (30 min)"
else
	aviso "$ERROS linhas de erro no console nos ultimos 30 min; as primeiras:"
	journalctl -u "$SERVICO" --since '-30 min' --no-pager 2> /dev/null | grep -iE 'lua script error|\[error|attempt to' | head -5 | sed 's/^/           /'
fi
VERSAO="$(git -C "$DIR" log -1 --format='%h %cd' --date=format:'%d/%m %H:%M' 2> /dev/null)"
[ -n "$VERSAO" ] && ok "versao instalada: $VERSAO"

echo "== Banco de dados"
DB="$(grep -oP '^mysqlDatabase\s*=\s*"\K[^"]*' "$DIR/config.lua" 2> /dev/null)"
DB="${DB:-folgaot}"
if mysql -N -e "SELECT 1" "$DB" > /dev/null 2>&1; then
	ok "banco $DB responde"
	JOG="$(mysql -N -e "SELECT COUNT(*) FROM players WHERE group_id = 1 AND name NOT LIKE '% Sample'" "$DB" 2> /dev/null)"
	ok "${JOG:-0} personagens de jogadores"
	for t in folgaot_tickets myaac_settings; do
		if [ -n "$(mysql -N -e "SHOW TABLES LIKE '$t'" "$DB" 2> /dev/null)" ]; then ok "tabela $t"; else aviso "tabela $t nao existe ainda"; fi
	done
	if [ -z "$(mysql -N -e "SELECT id FROM players WHERE name = 'Monk Sample'" "$DB" 2> /dev/null)" ]; then
		aviso "sem o Monk Sample (o cadastro do site nao cria Monk): rode o instalar-site.sh"
	else
		ok "Monk Sample existe (cadastro do Monk no site)"
	fi
else
	falha "banco $DB nao responde"
fi

echo "== Site"
DOM="$(grep -oP 'server_name\s+\K[^ ;]+' /etc/nginx/sites-available/folgaot 2> /dev/null | grep -v '^_$' | head -1)"
if [ -n "$DOM" ] && [ -d "/etc/letsencrypt/live/$DOM" ]; then
	BASE="https://$DOM"
	CURL=(curl -sk --max-time 15 --resolve "$DOM:443:127.0.0.1")
else
	BASE="http://127.0.0.1"
	CURL=(curl -s --max-time 15)
fi
codigo() { "${CURL[@]}" -o /dev/null -w '%{http_code}' "$@"; }
for pag in "/" "/?subtopic=baixar" "/?subtopic=sistemas" "/?subtopic=rankings"; do
	c="$(codigo "$BASE$pag")"
	if [ "$c" = "200" ]; then ok "pagina $pag ($c)"; else falha "pagina $pag respondeu $c"; fi
done
RESP="$("${CURL[@]}" -X POST -d '{"platform":"WIN32-WGL"}' "$BASE/atualizar_cliente.php")"
if echo "$RESP" | grep -q '"files"'; then
	ok "atualizacao automatica do cliente responde ($(echo "$RESP" | grep -o '"[^"]*":"[0-9a-f]\{8\}"' | wc -l) arquivos)"
else
	falha "atualizacao automatica do cliente nao responde direito: $(echo "$RESP" | head -c 120)"
fi
c="$(codigo "$BASE/relatar_erro.php")"
if [ "$c" = "405" ]; then ok "relatorio de erros do cliente no ar"; else aviso "relatar_erro.php respondeu $c (esperado 405 num GET)"; fi
if [ -n "$(mysql -N -e "SHOW TABLES LIKE 'folgaot_erros_cliente'" "$DB" 2> /dev/null)" ]; then
	N="$(mysql -N -e "SELECT COUNT(*) FROM folgaot_erros_cliente WHERE resolvido = 0" "$DB" 2> /dev/null)"
	if [ "${N:-0}" = "0" ]; then ok "nenhum erro de cliente aberto"; else aviso "$N erros de cliente abertos: veja $BASE/?subtopic=erros"; fi
fi

echo "== Downloads"
for f in FolgaOt.zip FolgaOt.apk; do
	if [ -s "$SITE/downloads/$f" ]; then
		ok "$f ($(du -h "$SITE/downloads/$f" | cut -f1), $(date -r "$SITE/downloads/$f" '+%d/%m %H:%M'))"
	else
		aviso "$f nao esta em $SITE/downloads"
	fi
done
if [ -s "$SITE/downloads/apk-versao.txt" ]; then
	REL="$(curl -sfL --max-time 20 https://github.com/fellipelima-ti/ot.tibia/releases/download/cliente-android/FolgaOt-versao.txt | tr -d '[:space:]')"
	LOC="$(tr -d '[:space:]' < "$SITE/downloads/apk-versao.txt")"
	if [ -n "$REL" ] && [ "$REL" != "$LOC" ]; then
		aviso "APK do site ($LOC) e mais velho que o do GitHub ($REL): rode ./publicar-cliente.sh"
	else
		ok "APK do site na versao $LOC"
	fi
fi

echo "== Maquina"
USO="$(df -P / | awk 'NR==2 {gsub("%",""); print $5}')"
if [ "$USO" -lt 85 ]; then ok "disco em ${USO}%"; else falha "disco em ${USO}% (limpe /opt/backups ou logs)"; fi
MEM="$(free -m | awk '/^Mem:/ {printf "%d", $7}')"
if [ "$MEM" -gt 500 ]; then ok "memoria livre: ${MEM} MB"; else aviso "pouca memoria livre: ${MEM} MB"; fi
ULT="$(ls -t /opt/backups/folgaot-*.sql.gz 2> /dev/null | head -1)"
if [ -n "$ULT" ] && [ -n "$(find "$ULT" -mtime -2)" ]; then
	ok "backup do banco recente: $(basename "$ULT") ($(du -h "$ULT" | cut -f1))"
else
	falha "sem backup do banco nos ultimos 2 dias em /opt/backups"
fi
if [ -x /etc/cron.daily/folgaot-backup-fora ] && [ -f /etc/folgaot/backup-fora.conf ]; then
	ok "copia do backup para fora da VPS configurada"
else
	aviso "backup so existe dentro da VPS (configure a copia para fora: bash $DIR/configurar-backup-fora.sh)"
fi

echo
if [ "$FALHAS" = "0" ]; then
	printf '\033[32mTudo certo\033[0m (%d avisos). Agora teste no jogo: %s/ROTEIRO_DE_TESTE.md\n' "$AVISOS" "$DIR"
else
	printf '\033[31m%d falhas\033[0m e %d avisos: veja acima.\n' "$FALHAS" "$AVISOS"
fi
exit "$FALHAS"
