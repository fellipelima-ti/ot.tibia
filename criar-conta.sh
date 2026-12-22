#!/usr/bin/env bash
# FolgaOt - cria uma conta com um personagem.
# Uso: sudo ./criar-conta.sh <conta> "<Nome do Char>" <vocacao> [--admin]
#   a senha e pedida na tela (nao aparece e nao fica no historico do terminal)
#   vocacao: sorcerer | druid | paladin | knight
#   --admin: cria a conta como God (acesso a comandos de GM)
# (o jeito antigo, com a senha no comando, ainda funciona: <conta> <senha> "<Nome>" <vocacao> [--admin])
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
USO="Uso: sudo $0 <conta> \"<Nome do Char>\" <sorcerer|druid|paladin|knight> [--admin]"
eh_vocacao() { case "$(echo "${1:-}" | tr '[:upper:]' '[:lower:]')" in sorcerer|druid|paladin|knight) return 0 ;; esac; return 1; }

if [ $# -ge 3 ] && eh_vocacao "$3"; then
	CONTA="$1"; NOME="$2"; VOC_NOME="$(echo "$3" | tr '[:upper:]' '[:lower:]')"; ADMIN="${4:-}"
	if [ ! -t 0 ]; then
		echo "Rode direto no terminal: a senha e pedida na tela."; exit 1
	fi
	read -r -s -p "Senha da conta '$CONTA': " SENHA; echo
	read -r -s -p "Repita a senha: " SENHA2; echo
	if [ "$SENHA" != "$SENHA2" ]; then
		echo "As senhas nao conferem."; exit 1
	fi
elif [ $# -ge 4 ]; then
	CONTA="$1"; SENHA="$2"; NOME="$3"; VOC_NOME="$(echo "$4" | tr '[:upper:]' '[:lower:]')"; ADMIN="${5:-}"
else
	echo "$USO"
	exit 1
fi

case "$VOC_NOME" in
	sorcerer) VOC=1; HP=185; MANA=90; CAP=470 ;;
	druid)    VOC=2; HP=185; MANA=90; CAP=470 ;;
	paladin)  VOC=3; HP=185; MANA=90; CAP=470 ;;
	knight)   VOC=4; HP=185; MANA=90; CAP=470 ;;
	*) echo "Vocacao invalida: use sorcerer, druid, paladin ou knight"; exit 1 ;;
esac

if ! [[ "$CONTA" =~ ^[A-Za-z0-9]{3,32}$ ]]; then
	echo "Nome da conta: 3 a 32 letras/numeros, sem espacos."; exit 1
fi
if ! [[ "$NOME" =~ ^[A-Za-z][A-Za-z\ ]{1,28}[A-Za-z]$ ]]; then
	echo "Nome do char: so letras e espacos (3 a 30 caracteres)."; exit 1
fi
if [ ${#SENHA} -lt 6 ]; then
	echo "A senha precisa ter pelo menos 6 caracteres."; exit 1
fi

cfg() { grep -oP "^$1 = \"\K[^\"]*" "$DIR/config.lua"; }
DB="$(cfg mysqlDatabase)"; USER="$(cfg mysqlUser)"; PASS="$(cfg mysqlPass)"

TIPO=1; GRUPO=1
if [ "$ADMIN" = "--admin" ]; then TIPO=6; GRUPO=6; fi

# Escapa aspas simples para o SQL
esc() { printf "%s" "$1" | sed -e 's/\\/\\\\/g' -e "s/'/''/g"; }

sql() { MYSQL_PWD="$PASS" mysql -u "$USER" "$DB" -N -e "$1"; }

if ! sql "SELECT 1" > /dev/null 2>&1; then
	echo "Nao consegui entrar no banco '$DB' com o usuario do config.lua. O servidor foi instalado (./install.sh)?"
	exit 1
fi

if [ -n "$(sql "SELECT id FROM players WHERE name = '$(esc "$NOME")'")" ]; then
	echo "Ja existe um personagem chamado '$NOME'. Escolha outro nome."
	exit 1
fi

CONTA_ID="$(sql "SELECT id FROM accounts WHERE name = '$(esc "$CONTA")'")"
if [ -n "$CONTA_ID" ]; then
	# conta ja existe: so cria o personagem nela, se a senha for a mesma
	CERTA="$(sql "SELECT id FROM accounts WHERE id = $CONTA_ID AND password = SHA1('$(esc "$SENHA")')")"
	if [ -z "$CERTA" ]; then
		echo "A conta '$CONTA' ja existe e a senha nao confere."
		echo "Use outro nome de conta, ou a senha certa dessa conta para criar o personagem nela."
		exit 1
	fi
	[ "$ADMIN" = "--admin" ] && sql "UPDATE accounts SET type = 6 WHERE id = $CONTA_ID"
	CONTA_SQL="$CONTA_ID"
	CRIAR_CONTA=""
else
	CRIAR_CONTA="INSERT INTO accounts (name, password, type, creation) VALUES ('$(esc "$CONTA")', SHA1('$(esc "$SENHA")'), $TIPO, UNIX_TIMESTAMP());"
	CONTA_SQL="LAST_INSERT_ID()"
fi

MYSQL_PWD="$PASS" mysql -u "$USER" "$DB" <<SQL
START TRANSACTION;
$CRIAR_CONTA
INSERT INTO players (name, group_id, account_id, level, vocation, health, healthmax, experience,
	mana, manamax, cap, town_id, posx, posy, posz, looktype, lookhead, lookbody, looklegs, lookfeet, sex, conditions)
	VALUES ('$(esc "$NOME")', $GRUPO, $CONTA_SQL, 8, $VOC, $HP, $HP, 4200,
	$MANA, $MANA, $CAP, 8, 0, 0, 0, 128, 78, 69, 58, 76, 1, '');
COMMIT;
SQL
# conta criada pela equipe ja sai com o email confirmado (o jogo exige a confirmacao quando o site liga ela)
MYSQL_PWD="$PASS" mysql -u "$USER" "$DB" -e "UPDATE accounts a JOIN players p ON p.account_id = a.id SET a.email_verified = 1 WHERE p.name = '$(esc "$NOME")'" 2> /dev/null || true

if [ -n "$CONTA_ID" ]; then
	echo "Personagem '$NOME' ($VOC_NOME, level 8, em Thais) criado na conta '$CONTA' que ja existia."
else
	echo "Conta '$CONTA' criada com o personagem '$NOME' ($VOC_NOME, level 8, em Thais)."
fi
[ "$ADMIN" = "--admin" ] && echo "Conta de ADMIN (God): entre no jogo e teste /goto Thais."
exit 0
