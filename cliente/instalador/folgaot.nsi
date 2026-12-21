; FolgaOt - instalador do cliente para Windows (gerado pelo publicar-cliente.sh com o makensis do NSIS)
; Uso: makensis -DORIGEM=/pasta/do/cliente/montado -DSAIDA=/caminho/FolgaOt-Instalador.exe -DVERSAO="abc123" folgaot.nsi
;
; - Instala na pasta do usuario (%LOCALAPPDATA%\FolgaOt), sem pedir administrador: assim a atualizacao automatica
;   do cliente consegue trocar os arquivos e o .exe sozinha toda vez que o jogador abre o jogo.
; - Cria atalho na area de trabalho e no menu Iniciar, registra o desinstalador e abre o jogo no fim.
; - Rodar o instalador de novo atualiza por cima (as configuracoes do jogador ficam em %APPDATA% e nao sao apagadas).

Unicode true
SetCompressor /SOLID lzma
RequestExecutionLevel user

!include "MUI2.nsh"

!ifndef VERSAO
	!define VERSAO "1"
!endif

Name "FolgaOt"
OutFile "${SAIDA}"
InstallDir "$LOCALAPPDATA\FolgaOt"
InstallDirRegKey HKCU "Software\FolgaOt" "Pasta"
BrandingText "FolgaOt"

!define MUI_ICON "folgaot.ico"
!define MUI_UNICON "folgaot.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "Bem-vindo ao FolgaOt"
!define MUI_WELCOMEPAGE_TEXT "Este assistente instala o cliente do FolgaOt no seu computador.$\r$\n$\r$\nDepois de instalado, o jogo se atualiza sozinho toda vez que voce abrir.$\r$\n$\r$\nClique em Avancar para continuar."
!define MUI_FINISHPAGE_RUN "$INSTDIR\otclient_gl_x64.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Abrir o FolgaOt agora"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "PortugueseBR"

Section "FolgaOt"
	SetOutPath "$INSTDIR"
	; fecha o jogo se estiver aberto (senao o .exe nao pode ser trocado)
	nsExec::Exec 'taskkill /F /IM otclient_gl_x64.exe'
	File /r "${ORIGEM}\*.*"
	File "folgaot.ico"

	CreateShortCut "$DESKTOP\FolgaOt.lnk" "$INSTDIR\otclient_gl_x64.exe" "" "$INSTDIR\folgaot.ico"
	CreateDirectory "$SMPROGRAMS\FolgaOt"
	CreateShortCut "$SMPROGRAMS\FolgaOt\FolgaOt.lnk" "$INSTDIR\otclient_gl_x64.exe" "" "$INSTDIR\folgaot.ico"
	CreateShortCut "$SMPROGRAMS\FolgaOt\Desinstalar FolgaOt.lnk" "$INSTDIR\Desinstalar.exe"

	WriteUninstaller "$INSTDIR\Desinstalar.exe"
	WriteRegStr HKCU "Software\FolgaOt" "Pasta" "$INSTDIR"
	!define CHAVE "Software\Microsoft\Windows\CurrentVersion\Uninstall\FolgaOt"
	WriteRegStr HKCU "${CHAVE}" "DisplayName" "FolgaOt"
	WriteRegStr HKCU "${CHAVE}" "DisplayVersion" "${VERSAO}"
	WriteRegStr HKCU "${CHAVE}" "Publisher" "FolgaOt"
	WriteRegStr HKCU "${CHAVE}" "DisplayIcon" "$INSTDIR\folgaot.ico"
	WriteRegStr HKCU "${CHAVE}" "InstallLocation" "$INSTDIR"
	WriteRegStr HKCU "${CHAVE}" "UninstallString" '"$INSTDIR\Desinstalar.exe"'
	WriteRegDWORD HKCU "${CHAVE}" "NoModify" 1
	WriteRegDWORD HKCU "${CHAVE}" "NoRepair" 1
SectionEnd

Section "Uninstall"
	nsExec::Exec 'taskkill /F /IM otclient_gl_x64.exe'
	Delete "$DESKTOP\FolgaOt.lnk"
	RMDir /r "$SMPROGRAMS\FolgaOt"
	RMDir /r "$INSTDIR"
	DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\FolgaOt"
	DeleteRegKey HKCU "Software\FolgaOt"
SectionEnd
