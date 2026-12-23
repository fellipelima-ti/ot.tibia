#!/usr/bin/env bash
# FolgaOt - instalador para Ubuntu 22.04 / 24.04
# Uso (dentro da pasta do servidor):  sudo ./install.sh [IP_PUBLICO]
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
SERVICO="folgaot"
USUARIO="otserver"
DB_NOME="folgaot"
DB_USER="folgaot"

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode como root: sudo ./install.sh"
	exit 1
fi

case "$DIR" in
	/root*|/home/*)
		echo "ERRO: o servidor esta em $DIR."
		echo "O usuario '$USUARIO' nao consegue ler essa pasta. Mova para /opt:"
		echo "  sudo mv \"$DIR\" /opt/folgaot && cd /opt/folgaot && sudo ./install.sh"
		exit 1 ;;
esac

# horario de Brasilia (agenda de eventos, eventos da semana, server save e o site usam o relogio da VPS)
timedatectl set-timezone America/Sao_Paulo 2> /dev/null || true

echo ">> [1/6] Instalando dependencias..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq build-essential cmake git curl xz-utils \
	libluajit-5.1-dev libmysqlclient-dev libpugixml-dev libcrypto++-dev libfmt-dev libgmp-dev \
	libboost-system-dev libboost-iostreams-dev libboost-filesystem-dev libboost-date-time-dev \
	mariadb-server
systemctl enable --now mariadb

# O mapa fica comprimido no GitHub (o arquivo inteiro passa de 100 MB). Descomprime quando o .xz e mais novo.
MAPA="$DIR/data/world/otservbr.otbm"
if [ -f "$MAPA.xz" ] && { [ ! -f "$MAPA" ] || [ "$MAPA.xz" -nt "$MAPA" ]; }; then
	echo ">> Descomprimindo o mapa (uns 20 segundos)..."
	xz -dkf "$MAPA.xz"
	touch "$MAPA"
fi

echo ">> [2/6] Compilando o servidor (pode levar alguns minutos)..."
mkdir -p "$DIR/build"
cd "$DIR/build"
cmake .. -DCMAKE_BUILD_TYPE=Release > /dev/null
make -j"$(nproc)"
# Copia com outro nome e renomeia: funciona mesmo com o servidor ligado ("Text file busy")
cp tfs "$DIR/tfs.novo"
mv -f "$DIR/tfs.novo" "$DIR/tfs"
cd "$DIR"

echo ">> [3/6] Configurando o banco de dados..."
if [ -f "$DIR/config.lua" ]; then
	DB_PASS="$(grep -oP '^mysqlPass = "\K[^"]*' "$DIR/config.lua")"
	echo "   config.lua ja existe, mantendo a senha atual do banco."
else
	DB_PASS="$(openssl rand -hex 16)"
fi
mysql -e "CREATE DATABASE IF NOT EXISTS \`$DB_NOME\`;
CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS';
ALTER USER '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS';
GRANT ALL PRIVILEGES ON \`$DB_NOME\`.* TO '$DB_USER'@'localhost';
FLUSH PRIVILEGES;"
TABELAS="$(mysql -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$DB_NOME';")"
if [ "$TABELAS" = "0" ]; then
	mysql "$DB_NOME" < "$DIR/schema.sql"
	echo "   Schema importado."
else
	echo "   Banco ja tem tabelas, nada foi apagado."
fi

echo ">> [4/6] Gerando config.lua..."
IP="${1:-}"
if [ -z "$IP" ]; then
	IP="$(curl -4 -s --max-time 5 https://api.ipify.org || true)"
fi
if [ -z "$IP" ]; then
	IP="$(hostname -I | awk '{print $1}')"
fi
if [ ! -f "$DIR/config.lua" ]; then
	sed -e "s/^mysqlPass = .*/mysqlPass = \"$DB_PASS\"/" \
	    -e "s/^ip = .*/ip = \"$IP\"/" \
	    "$DIR/config.lua.dist" > "$DIR/config.lua"
else
	sed -i "s/^ip = .*/ip = \"$IP\"/" "$DIR/config.lua"
	# estagios de experiencia: se o config.lua ainda tem um padrao antigo, passa para os do FolgaOt (config.lua.dist)
	python3 - "$DIR/config.lua" "$DIR/config.lua.dist" <<'PYESTAGIOS'
import re, sys
cfg, dist = sys.argv[1], sys.argv[2]
s, d = open(cfg).read(), open(dist).read()
padrao = re.compile(r"experienceStages = \{.*?\n\}", re.S)
atual, novo = padrao.search(s), padrao.search(d)
# estagios que ja foram os padrao (o de fabrica do TFS e os antigos do FolgaOt): trocam pelos do config.lua.dist;
# se o dono mudou os estagios na mao, ficam como estao
def padrao_antigo(t):
	return ("multiplier = 7 }" in t and "minlevel = 101, multiplier = 3 }" in t) or \
		("maxlevel = 50, multiplier = 50 }" in t and "minlevel = 301, multiplier = 8 }" in t) or \
		("maxlevel = 50, multiplier = 100 }" in t and "minlevel = 301, multiplier = 16 }" in t)
if atual and novo and atual.group(0) != novo.group(0) and padrao_antigo(atual.group(0)):
	s = s[:atual.start()] + novo.group(0) + s[atual.end():]
	open(cfg, "w").write(s)
	print("   estagios de experiencia do FolgaOt aplicados no config.lua")
# skills e magic level: se ainda estao no padrao antigo do FolgaOt (3x), passam para os do config.lua.dist
for chave in ("rateSkill", "rateMagic"):
	m_atual = re.search(r"^%s = (\d+)$" % chave, s, re.M)
	m_novo = re.search(r"^%s = (\d+)$" % chave, d, re.M)
	if m_atual and m_novo and m_atual.group(1) == "3" and m_novo.group(1) != "3":
		s = s[:m_atual.start()] + m_novo.group(0) + s[m_atual.end():]
		open(cfg, "w").write(s)
		print("   %s = %s no config.lua" % (chave, m_novo.group(1)))
PYESTAGIOS
fi
chmod 640 "$DIR/config.lua"
echo "   IP do servidor: $IP"

echo ">> [5/6] Criando usuario '$USUARIO' e o servico systemd..."
id "$USUARIO" > /dev/null 2>&1 || useradd --system --home-dir "$DIR" --shell /usr/sbin/nologin "$USUARIO"
chown -R "$USUARIO:$USUARIO" "$DIR"
# A pasta passa a ser do usuario do servico: libera o "sudo git pull" (root) nela
git config --global --get-all safe.directory 2>/dev/null | grep -qxF "$DIR" || git config --global --add safe.directory "$DIR"
cat > /etc/systemd/system/$SERVICO.service <<EOF
[Unit]
Description=FolgaOt (TFS 1.5 8.60)
After=network.target mariadb.service
Requires=mariadb.service

[Service]
Type=simple
User=$USUARIO
WorkingDirectory=$DIR
ExecStart=$DIR/tfs
Restart=always
RestartSec=10
LimitCORE=infinity

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable $SERVICO > /dev/null 2>&1
systemctl restart $SERVICO

echo ">> [6/6] Liberando as portas 7171 e 7172 no firewall..."
if command -v ufw > /dev/null && ufw status | grep -q "Status: active"; then
	ufw allow 7171/tcp
	ufw allow 7172/tcp
else
	echo "   UFW inativo. Se a sua hospedagem tiver firewall no painel, libere 7171 e 7172 TCP la."
fi

echo
echo "=============================================="
echo " FolgaOt instalado e rodando!"
echo " IP para o cliente: $IP  (porta 7171)"
echo " Ver o console:  journalctl -u $SERVICO -f"
echo " Reiniciar:      systemctl restart $SERVICO"
echo " Criar conta:    sudo ./criar-conta.sh conta \"Nome Do Char\" knight  (pede a senha)"
echo "=============================================="
