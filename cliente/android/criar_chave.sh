#!/bin/bash
# FolgaOt - cria a chave de assinatura fixa do app Android (para o APK novo instalar por cima do antigo).
#
# Rode na VPS, como root:  sudo bash cliente/android/criar_chave.sh
# A chave e a senha ficam em /etc/folgaot/android (so o root le). Depois e so copiar os 4 valores que o script
# mostra para o GitHub: Settings > Secrets and variables > Actions > New repository secret.
# A senha e gerada aqui e nao precisa ser digitada nem enviada a ninguem.
# Guarde a pasta /etc/folgaot/android: sem ela, um app novo vai precisar ser desinstalado e instalado de novo.
set -euo pipefail

PASTA=/etc/folgaot/android
ALIAS=folgaot

if [ "$(id -u)" -ne 0 ]; then
	echo "Rode com sudo: sudo bash $0"
	exit 1
fi

if [ -f "$PASTA/folgaot.keystore" ]; then
	echo "A chave ja existe em $PASTA (nao vou criar outra: o app perderia a atualizacao por cima)."
else
	if ! command -v keytool > /dev/null; then
		echo ">> Instalando o Java (keytool)..."
		apt-get install -y -qq openjdk-17-jre-headless > /dev/null 2>&1 || {
			apt-get update -qq > /dev/null && apt-get install -y -qq openjdk-17-jre-headless > /dev/null
		}
	fi
	mkdir -p "$PASTA"
	chmod 700 "$PASTA"
	umask 077
	openssl rand -base64 24 | tr -d '/+=\n' > "$PASTA/senha.txt"
	SENHA="$(cat "$PASTA/senha.txt")"
	keytool -genkeypair -v -keystore "$PASTA/folgaot.keystore" -storetype PKCS12 -alias "$ALIAS" \
		-keyalg RSA -keysize 4096 -validity 36500 -storepass "$SENHA" -keypass "$SENHA" \
		-dname "CN=FolgaOt, O=FolgaOt, C=BR" > /dev/null 2>&1
	base64 -w 0 "$PASTA/folgaot.keystore" > "$PASTA/keystore.base64"
	echo ">> Chave criada em $PASTA (guarde uma copia dessa pasta num lugar seguro)."
fi

cat <<EOF

==============================================================================
 Agora crie 4 Secrets no GitHub do ot.tibia:
   Settings > Secrets and variables > Actions > New repository secret

   Nome: FOLGAOT_KEYSTORE_BASE64   Valor: o texto que este comando mostra
         sudo cat $PASTA/keystore.base64
   Nome: FOLGAOT_KEYSTORE_PASSWORD Valor: o texto que este comando mostra
         sudo cat $PASTA/senha.txt
   Nome: FOLGAOT_KEY_ALIAS         Valor: $ALIAS
   Nome: FOLGAOT_KEY_PASSWORD      Valor: o mesmo da FOLGAOT_KEYSTORE_PASSWORD

 Copie do terminal direto para o GitHub (nao mande esses valores para ninguem).
 Depois rode o workflow "Cliente Android FolgaOt" de novo (ou mude algo em cliente/).
==============================================================================
EOF
