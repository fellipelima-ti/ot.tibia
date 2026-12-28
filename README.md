# FolgaOt

Servidor de Tibia **8.60** com o conteúdo do **Tibia atual** trazido para o protocolo 8.60.

Base: [TFS 1.5 Downgrades (Nekiro), branch 8.60](https://github.com/nekiro/TFS-1.5-Downgrades/tree/8.60).
Fonte do conteúdo atual: [Canary (opentibiabr)](https://github.com/opentibiabr/canary).

## Compilar e rodar (Linux)

```bash
sudo apt install build-essential cmake libluajit-5.1-dev libmysqlclient-dev libboost-system-dev libboost-iostreams-dev libpugixml-dev libcrypto++-dev libfmt-dev
mkdir -p build && cd build && cmake .. -DCMAKE_BUILD_TYPE=Release && make -j$(nproc) && cd ..
```

Banco de dados:

```bash
mysql -e "CREATE DATABASE folgaot"
mysql folgaot < schema.sql
```

Mapa (vai compactado para o Git, porque passa do limite de 100 MB do GitHub):

```bash
xz -dk data/world/otservbr.otbm.xz
```

Copie `config.lua.dist` para `config.lua`, ponha usuário, senha e nome do banco e rode `./build/tfs`.
O mapa global usa uns 4 GB de memória RAM com o servidor ligado.
O `config.lua` não vai para o repositório (fica só na sua máquina ou VPS).

## Roteiro

Cada etapa é testada no servidor e no cliente antes de seguir.

1. **Base 8.60 rodando**: motor compilado (com a correção do GCC 13 em `src/lockfree.h`), banco e servidor no ar. ✅
2. **Itens do Tibia atual**: 42.107 itens no `items.otb` e 16.685 com nome e atributos no `items.xml`. ✅
   - **Regra do projeto: o id do item no servidor é igual ao id do cliente atual** (e ao do mapa e dos scripts do Canary).
     Não existe tabela de tradução, então servidor e cliente nunca se desencontram.
   - `tools/gerar_items_otb.py <appearances-*.dat>`: gera o otb a partir das marcações do `appearances.dat` do Tibia 15.25
     ([dudantas/tibia-client](https://github.com/dudantas/tibia-client), commit `eb9a6fc`, branch version-15.25).
   - `tools/gerar_items_xml.py <canary/data/items/items.xml>`: copia nomes e atributos do Canary, só com o que o TFS 1.5 entende,
     e lista o que ficou para portar depois (imbuement slots, augments, wrap...).
   - Os scripts que vieram com o TFS 8.60 (`data/actions`, `data/movements`, `data/weapons`, monstros, NPCs) e o mapa de exemplo
     ainda usam os ids antigos: eles são trocados pelo conteúdo do Canary nas etapas 3 a 7.
3. **Mapa**: o mapa global do Tibia atual (Canary), com 31 cidades, 993 casas e os spawns, carregando em uns 7 segundos. ✅
   - `tools/preparar_mapa.py <otservbr.otbm do Canary>`: como os itens já usam o id do cliente, só o cabeçalho muda.
   - `tools/converter_spawns.py <canary/data-otservbr-global/world>`: junta os spawns de monstros e NPCs no formato do TFS.
   - O motor agora pula, com aviso, os dados novos que o Canary guarda no piso (zonas) e itens que o items.otb não conhece
     (no mapa inteiro só 1 item ficou de fora).
   - As constantes de itens do motor (moedas, campos, depot, corpos, anéis mágicos...) passaram para os ids do Tibia atual.
   - Os monstros e NPCs dos spawns só aparecem depois da etapa 4.
4. **Monstros e NPCs**: 1.656 monstros e bosses e 1.028 NPCs do Canary, com os diálogos e as lojas. ✅
   - Monstros: os scripts do Canary (`data/scripts/monsters`) rodam direto no TFS 1.5, que usa o mesmo formato.
     `data/scripts/lib/register_monster_type.lua` aceita o que o Canary escreve diferente (loot pelo nome, `speedChange`)
     e `mType.onSpawn` funciona pelo evento de spawn do TFS (`data/scripts/canary_monstros.lua`).
   - Magias próprias dos monstros em `data/scripts/spells/monster` e as áreas de magia do Canary em `data/scripts/lib/areas_canary.lua`.
   - A pasta `data/scripts/monsters` carrega por último (`src/script.cpp`), depois de todas as magias que os monstros usam.
   - Tabelas de startup do Canary (baús de quest, portas, alavancas, teleports, placas) em `data/lib/canary/startup`, aplicadas no boot pelo `map_attributes_loader.lua`.
   - Mapas extras do Canary (world changes e quests) em `data/world/world_changes` e `data/world/quest`.
   - Server save em `data/scripts/sistemas/server_save.lua`; ele também dispara os eventos `onSave` dos scripts do Canary (`onPeriodChange` é disparado por `eventos_globais_canary.lua`).
   - NPCs: `tools/importar_npcs_canary.py <pasta do canary>` grava um .xml por NPC e roda o script do Canary pela camada
     `data/npc/lib/canary_compat.lua` (lojas na janela de troca, interação com vários jogadores).
   - `Storage.*` do Canary em `data/lib/canary/storages.lua` (mesmos números do Canary, para as quests das próximas etapas).
   - Três bugs do motor original que os scripts do Canary expunham (corrompiam a memória e derrubavam o servidor):
     registro de actions/movements mexia num objeto já apagado; magia de monstro que falhava era apagada duas vezes;
     condição que não é de dano era tratada como de dano.
   - Ficam para as próximas etapas: sistemas que alguns monstros usam (Soul War, zonas, Hazard/feras primais,
     condições "fear" e "root" do Tibia atual) e os eventos de morte de quests (tasks, Spike, Warzones...).
5. **Magias e vocações**: 235 magias e runas do Tibia atual, armas e equipamentos com as regras do Canary, e o Monk. ✅
   - Magias e runas do Canary em `data/scripts/spells/jogador` (o TFS 1.5 usa o mesmo formato); os sons e o tipo de magia
     do Monk ficam sem efeito (`data/scripts/lib/canary_magias.lua`).
   - As magias de velocidade (utani hur, utani gran hur, charge, swift foot, sharpshooter, paralyze) usam a fórmula do 8.60:
     a do Canary é calibrada para o motor novo e dava velocidade demais.
   - `tools/gerar_armas_movimentos.py <canary/data/items/items.xml>`: gera `weapons.xml` (653 armas: varinhas e rods com
     dano e mana, level e vocação das armas, munição que gasta) e `movements.xml` (1.300 equipamentos com level e vocação,
     45 campos de fogo/veneno/energia).
   - Vocações: as 8 do 8.60 e o Monk / Exalted Monk (ids 9 e 10), no formato do TFS.
   - Ainda sem efeito: grupos de cooldown novos do Tibia atual (focus, virtue, ultimate strikes...) e as magias
     Mentor Other e Sharpshooter, que dependem deles.
6. **Quests**: os scripts de quests, ações, movimentos e eventos do Canary (1.291 arquivos) e o quest log. ✅
   - Scripts em `data/scripts/canary/base` (genéricos: portas, alavancas, corda, pá, comida...) e `data/scripts/canary/global`
     (quests e o mapa global). As ações antigas do 8.60 saíram.
   - `tools/importar_libs_canary.py <pasta do canary>`: traz as bibliotecas Lua do Canary para `data/lib/canary` e gera
     `carregar.lua`, que só **acrescenta**: funções e constantes que o TFS já tem continuam as do TFS.
   - Compatibilidade em `data/lib/canary/compat_canary.lua`: `systemTime`, `logger`, `Action:position` (ação ligada a uma posição
     do mapa: 143 alavancas e baús), tipos de mensagem do Tibia atual, bênçãos 7 e 8, `Zone` básica; e o `KV` do Canary
     (`data/lib/canary/kv.lua`, guardado no banco na tabela `kv_ot`).
   - Um erro num script de login aparece no log, mas não desconecta o jogador (`data/lib/compat/compat.lua`).
   - `lua5.1 tools/gerar_quest_log.lua <canary/data-otservbr-global/lib/core/quests/catalog>`: gera `data/XML/quests.xml`
     (51 quests, 455 missões).
   - Correção no motor: um segundo `register()` no mesmo evento usava memória liberada.
   - Ficam para a etapa 7 as funções de sistemas que o TFS não tem (store inbox, bênçãos novas, Soul Pit, Forja, zonas de
     verdade, treino offline...): os scripts que dependem delas carregam, mas essas partes ainda não funcionam.
7. **Sistemas do Tibia atual**: Prey, Bestiário, Bosstiary, Imbuements, Forja, Daily Reward, Market. ✅ (por comandos; as janelas vêm na etapa 8)
   - ✅ Funções de jogador, vocação e NPC do Canary que o TFS não tem (`data/lib/canary/compat_jogador.lua`): promoção,
     montarias e pontos de tarefa guardados no KV, e "não tem" para o que o 8.60 não tem (store inbox, ícones, familiar...).
   - ✅ Bestiário, pontos de charm e Bosstiary (`data/scripts/sistemas/bestiario.lua`): mortes contadas para todos que causaram
     dano, desbloqueio de detalhes, pontos de charm ao completar e níveis de boss (Prowess, Expertise, Mastery) com os números
     do Canary. Comandos `!bestiario [monstro]` e `!bosstiary [boss]`. Os efeitos dos charms e as janelas vêm depois.
   - ✅ Ganchos de dano entre jogador e monstro (`data/scripts/lib/sistema_dano.lua` e `data/scripts/sistemas/combate.lua`),
     usados pelos charms, Prey e imbuements.
   - ✅ Charms (`data/scripts/sistemas/charms.lua`): Wound, Enflame, Poison, Freeze, Zap, Curse, Divine Wrath (10% de chance
     de 5% da vida do monstro no elemento), Dodge e Parry. Desbloqueio com pontos de charm, só em monstro com bestiário
     completo. Comando `!charm`.
   - ✅ Prey (`data/scripts/sistemas/prey.lua`): 3 espaços (o 3º só premium), lista de 9 monstros, bônus de dano, defesa,
     experiência ou loot de 5% a 40%, 2 horas de jogo fora de zona de proteção. Comando `!prey`.
   - ✅ Imbuements (`data/scripts/sistemas/imbuements.lua`, dados gerados por `tools/gerar_imbuements.py`): os 72 do Canary,
     nos 583 itens que aceitam, com materiais, ouro, chance e proteção; skills, magic level, leech, crítico, velocidade,
     dano elemental da arma e proteção elemental; 20 horas de uso. Perto de um imbuing shrine: `!imbuir`.
     Ainda sem efeito: capacidade e Paralysis Deflection.
   - ✅ Correções no `items.xml` gerado: o lugar de vestir que o Canary guarda no bloco "moveevent" (707 itens: armaduras,
     capacetes, mochilas, anéis...) e o valor das moedas, que o Canary guarda no C++.
   - Configurações do Canary que o TFS não tem voltam o padrão do Canary (`CONFIG_CANARY` em `compat_canary.lua`).
   - ✅ Forja (`data/scripts/sistemas/forja.lua`; classificação dos itens gerada por `tools/gerar_forja.py` do appearances.dat):
     tiers 0 a 10 conforme a classificação, fusão (50%) e transferência com dust, exalted cores e os preços do Canary;
     Onslaught na arma e Ruse na armadura; dust ao matar monstros; tier aparece no look. Comando `!forja`.
     Ainda sem efeito: Momentum, Transcendence e Amplification.
   - ✅ Daily Reward (`data/scripts/sistemas/recompensa_diaria.lua`): 7 dias em sequência (ouro, poções da vocação, 1 hora de
     +50% de experiência, exalted core); pular um dia recomeça. Comando `!diario`.
   - ✅ Market (`data/scripts/sistemas/mercado.lua`): ofertas de venda no banco, compra com ouro da mochila e do banco,
     vendedor recebe no banco mesmo desligado, taxa de 2%. Comando `!mercado`. Ainda não escolhe qual unidade do item sai
     da mochila (um item com imbuement ou tier pode ir junto) e não tem ofertas de compra.
8. **Cliente**: OTClient com os gráficos do Tibia atual falando o protocolo 8.60. (em andamento)
   - ✅ OTClient Redemption 4.2 com o patch `cliente/otclient/folgaot-graficos15.patch` (carrega os gráficos do Tibia 15.25
     no protocolo 8.60). O workflow `.github/workflows/cliente-otclient.yml` compila o `.exe` para Windows (e um binário
     Linux para testes) e publica no Release `cliente-otclient` deste repositório.
   - ✅ `sudo ./cliente/montar-cliente.sh [PASTA] [IP] [PORTA]` (Ubuntu/WSL): baixa o `.exe`, as pastas do OTClient, os
     gráficos do Tibia 15.25 (sem nenhum ajuste: os ids já batem com o servidor) e põe o `init.lua` e o mod `folgaot`.
   - ✅ Efeitos do Tibia atual: o cliente se identifica como sistema 21 (`cliente/mods/folgaot`) e o servidor manda os efeitos
     mágicos em 2 bytes; as listas completas de efeitos (184) e projéteis (58) do Canary estão no motor e no Lua.
     Um cliente 8.60 comum continua entrando (recebe um efeito parecido no lugar dos novos).
   - ✅ Janelas dos sistemas (cliente/mods/folgaot_*, servidor data/scripts/sistemas/janela_*.lua): conversam por opcodes
     estendidos com mensagens JSON (as grandes vão em partes). As ações passam pelos mesmos comandos de texto (!charm,
     !prey, !forja...), então as regras ficam num lugar só.
     - **Cyclopedia oficial** do cliente ligada ao nosso Bestiário: classes, monstros, detalhes (vida, xp, loot, locais),
       Charms (desbloquear, pôr e tirar) e Bosstiary.
     - **Prey** no estilo oficial: 3 espaços, lista de 9 criaturas, bônus com estrelas, trocar lista ou bônus por gold.
     - **Exaltation Forge**: itens equipados, tier, preço e o que falta para fundir ou transferir.
     - **Imbuement**: abre ao usar um imbuing shrine; pôr e tirar imbuements com os materiais e o custo de cada nível.
     - **Mercado**: buscar e comprar ofertas, vender o que está na mochila, retirar as suas ofertas.
     - **Recompensa diária**: os 7 dias da sequência; abre sozinha ao entrar quando a recompensa está esperando.
   - ✅ **Montarias**: o sistema de montaria do TFS foi religado (o 8.60 não tinha) com as 236 montarias do Tibia atual
     (data/XML/mounts.xml do Canary). Só o cliente do FolgaOt recebe e desenha montarias (lista na janela de roupa,
     Ctrl+R ou !montar); um cliente 8.60 comum continua igual. Não se monta em protection zone e quem entra montado
     desce. As montarias vêm das quests do Canary (player:addMount) e do comando da equipe /montaria; !montarias lista
     as suas.
9. **Site** ✅: MyAAC 1.9.7 com o tema do FolgaOt (`site/templates/folgaot`). `sudo ./instalar-site.sh` instala nginx,
   PHP e o MyAAC, copia o tema e gera as imagens e os nomes dos itens a partir dos gráficos do Tibia 15.25
   (`tools/gerar_imagens_site.py`: o id do item no servidor é o mesmo do cliente). Na primeira vez, termine no navegador
   (`/install`: Server path = a pasta do servidor, Client = 8.60) e rode o `./instalar-site.sh` de novo para fixar o tema.
   - Do MyAAC: criar conta e personagem, gerenciar conta, personagens (com o equipamento desenhado), quem está online,
     ranking de level e skills, últimas mortes, casas, guilds, notícias.
   - Do FolgaOt: Sistemas, Comandos, Regras, Baixar cliente, **Rankings** (bestiário, bosses e guilds, lidos do KV do
     servidor) e **Mercado** (as ofertas do jogo, com busca e imagens).
   - **Monstros** (busca, classe, bosses, detalhe com vida, experiência, fraquezas, onde encontrar e loot com imagens) e
     **Magias e runas** (filtro por vocação e tipo): os dados saem dos scripts do Canary (`tools/extrair_site.lua`, roda os
     scripts com o lua5.1 e guarda o que cada um registra) e as imagens dos monstros dos gráficos do Tibia 15.25, com as
     cores de cada roupa (`tools/gerar_imagens_site.py`). O `instalar-site.sh` gera tudo.
   - **Magias** com o ícone de cada magia e uma prévia animada (o personagem lança a magia num monstro, com o efeito, o
     projétil e a área reais): `python3 tools/gerar_magias.py <data/things/1525 do cliente> <data/images/game/spells/spell-icons-32x32.png> <modules/gamelib/spells.lua>`
     (os dois últimos do OTClient) grava `site/magias`, que vai no repositório e o `instalar-site.sh` copia para o site.
   - **Confirmação de email ao criar conta**: `sudo ./configurar-email.sh` (na VPS) liga o envio **sem senha nenhuma**: o próprio servidor envia (postfix só para envio, ouvindo só na VPS) como `no-reply@seudominio`, com assinatura DKIM, e mostra 3 registros TXT para o DNS (SPF, DKIM, DMARC) para não cair no spam (`--dns` mostra de novo; `--testar email` manda um teste; `--status`). A conta nova recebe um link de confirmação; sem confirmar, não entra no site nem no jogo (`IOLoginData::emailNaoConfirmado`; contas da equipe passam); quem confirma ganha 10 FOC. Também liga email único por conta, sem o truque do "+", boas-vindas e bloqueio de IP após 5 senhas erradas. Contas antigas ficam confirmadas. Se o provedor da VPS bloquear a porta 25: `--smtp` (serviço de envio com chave própria).
   - **Domínio com HTTPS**: `sudo ./configurar-dominio.sh seudominio.com` (na VPS) confere se o DNS (registro A do domínio e do www) aponta para a VPS, põe o domínio no nginx, pede o certificado do Let's Encrypt (certbot, renova sozinho, http vai para https) e republica o cliente com o endereço novo.
   - **Site em português**: as páginas padrão do MyAAC (notícias, personagem, online, ranking, casas, guilds, equipe, últimas mortes, conta, rodapé) passam por `site/templates/folgaot/traducao.php` (dicionário de frases + datas no formato dd/mm/aaaa), ligado no `template.php`. Informações do servidor e estágios de experiência foram reescritas (`site/paginas-sistema/`, lidas do `config.lua`, copiadas pelo `instalar-site.sh`).
   - **Decoração da equipe fica fixa**: tudo que um GM/CM/god põe no chão do mapa (arrastando, ou com `/i` quando não cabe na mochila) ganha a marca de decoração fixa (action id 47611): jogador comum não move, não pega e não empurra. Fica salvo na tabela `folgaot_decoracoes` e volta ao lugar quando o servidor liga (também escapa da limpeza do server save). A equipe mexe normalmente; pegar de volta para a mochila desfaz. `!decoracao` mostra quantas há (`data/scripts/sistemas/decoracao_gm.lua`).
   - **Piso de Thais**: as ruas de Thais usam um calçamento próprio (item 479, 16 desenhos em `cliente/folgaot_sprites/piso_thais_*.png`, grade 4x4); o servidor troca o 870 pelo 479 ao ligar (`data/scripts/sistemas/piso_thais.lua`).
   - **Monstro e boss do dia**: `data/scripts/sistemas/boosted.lua` sorteia todo dia um monstro (dobro de experiência e de loot) e um boss (sorteio extra de recompensa por participante); aviso no login, `!boosted` e cards na página inicial do site.
   - **Calendário de eventos** (`data/scripts/sistemas/calendario.lua`, horário de Brasília): sábado e domingo +50% de experiência, terça skills em dobro, quarta loot em dobro, invasões todo dia às 15h e às 21h (tema de monstros por dia, cidade alternando, 4 ondas e um chefe). `!eventos` no jogo, "Próximos eventos" na página inicial; equipe: `/invasao [cidade]`.
   - **Raids e chefes raros**: as 64 raids do Tibia (Canary, `data/raids`) rodam no sistema de raids do servidor; e `data/scripts/sistemas/chefes_raros.lua` faz 27 bosses que não tinham raid nem quest aparecerem de tempos em tempos numa hunt de monstros parecidos (somem em 2 h). Equipe: `/chefe [nome]`. Viagens conferidas: as 54 rotas de barco/tapete levam a pisos válidos.
   - **Wheel of Destiny fase 3**: recarga menor nas magias melhoradas (grau 1/2, valores da roda do cliente) e os especiais de cada vocação: Battle Instinct e Battle Healing (knight), Positional Tactics e Ballistic Mastery (paladin), Runic Mastery e Focus Mastery (sorcerer), Healing Link e Runic Mastery (druid). Corrigido também: o nome da magia se perdia depois do `spell:register()`, e as melhorias de magia das fases 1 e 2 não tinham efeito.
   - **Site**: países do cadastro em português (`site/paginas-sistema/countries.conf.php`, copiado para `system/`); notícia única avisando quem tem cliente antigo para baixar o novo.
   - **Teleportes sem destino (11)**: a varredura do mapa (`tools/varrer_mapa.cpp`) acha teleportes do mapa do Canary apontando para áreas que não existem (17066-17072,16897,7; 30880,32520,8; 30948,32592,8; 33082,31045,6; 33744,31065,8; 33790,31106,9; 33807,31090,9; 33708,32375,15; 33733,32359,15; 33979,32055,8; 33966,32129,8). Sem action id nem script: pisar neles não faz nada. Ficaram como estão até alguém da equipe definir o destino.
   - **Soul Pit e Animus Mastery**: vencer o Soul Pit de uma criatura (scripts do Canary) desbloqueia o domínio dela: +10% de experiência contra ela e +0,1% de experiência geral por domínio (até +4%). Salvo no personagem; `!animus` lista; aparece no Bestiário do cliente (`data/scripts/sistemas/animus.lua`).
   - **Guerras de guild no jogo**: o líder usa `!guerra declarar Guild, frags` (10 a 500), `aceitar`, `recusar`, `cancelar` e `render`; a guerra vale na hora para quem está online (`player:recarregarGuerras()` em C++); cada morte entre as guilds conta frag, com placar no jogo, e quem chega ao limite vence (`data/scripts/sistemas/guerras.lua`). Página **Guerras e PvP** no site: guerras ativas, terminadas e ranking de frags de 30 dias. O `death.lua` do Canary foi desligado (duplicava o registro de morte e quebrava na coluna `frags_limit`, criada pela migração 35).
   - **Janelas oficiais de Bênçãos e Highscores no cliente**: o mod `cliente/mods/folgaot_janelas` liga as janelas do OTClient (`modules/game_blessing`, `modules/game_highscore`, com a trava de versão liberada) ao servidor pelo opcode 221 (`data/scripts/sistemas/janelas_oficiais.lua`). Bênçãos: as 8 bênçãos, redução de experiência e chance de perder mochila/itens com as mesmas contas do servidor, histórico das bênçãos recebidas e botão do inventário cinza/dourado/verde. Highscores: experiência, magic level, skills, pontos de charm e de boss, filtro de vocação, 20 por página e "Show Own Rank".
   - **Analytics oficial com dados do servidor**: o Hunting/Loot/Supply/Impact/Input Analyser e o Drop Tracker do cliente recebem, pelo opcode 222, um lote por segundo de `data/scripts/sistemas/tracker_hunt.lua`: dano causado e recebido com elemento (ganchos de `combate.lua`), cura, mortes com o drop, loot pego do corpo (arrastado ou pelo autoloot) e suprimentos (poções e comida pelo `updateSupplyTracker` do Canary; cargas de runa e munição contadas no C++ e lidas com `player:pegarSuprimentos()`). Os preços vêm dos dados de NPC dos gráficos do Tibia 15.25.
   - **Quick Loot oficial**: a janela do cliente (`modules/game_quickloot`, botão no menu do topo) usa as listas do autoloot, guardadas no servidor (`data/scripts/sistemas/quick_loot.lua`, opcode 223): "Accepted" pega só os itens da lista, "Skipped" pega tudo menos eles (até 100 itens). Pegar o loot na mão vale para todos: botão direito no corpo > "Loot corpse", ou Alt+Q para os corpos em volta (respeita o dono do corpo e a party). O autoloot automático continua só para VIP e só liga o modo "Skipped" se o jogador escolher na janela. A coleta do autoloot virou `AUTOLOOT_OT.coletar` em `vip_lootfoc.lua`.
   - **Task Board oficial** (`data/scripts/sistemas/quadro_tarefas.lua`, opcode 224; janela `modules/game_taskboard`, botão "Task Hunt"): **Daily/Bounty**: 3 monstros pela dificuldade (Beginner a Master), raridade normal/prata/ouro, prêmio de experiência (metade do que os abates dão, com o estágio do level), pontos de bounty e ficha de troca; trocar custa 1 ficha (2 grátis por dia, até 10); talismã comprado com pontos de bounty, valendo contra o monstro da tarefa ativa (dano, roubo de vida, loot extra, abate em dobro no bestiário). **Weekly** (renova na segunda): 6 tarefas de matar (uma "qualquer criatura") e 6 de entregar itens de criaturas; cada uma dá experiência, pontos de tarefa e 1 soulseal. **Shop**: a loja das tarefas de caça, com os mesmos pontos. **Preferred List**: até 5 espaços (o 1º grátis, os outros por 300/600/900/1.200 pontos de bounty), cada um com um monstro preferido (sai 6x mais nas ofertas) e um indesejado (nunca sai); mudar custa 10 pontos de bounty. **Soulseals** (`!soulseal`): a janela oficial lista os monstros com soul core; lutar custa soulseals (10 por estrela de dificuldade) e dá a soul core, usada no obelisco do Soul Pit. **Multiplicador da semana**: pontos e soulseals de cada tarefa semanal ×1 (até a 4ª), ×2 (5ª-8ª), ×3 (9ª-12ª).
   - **Experiência acima de 2,1 bilhões no cliente**: o protocolo 8.60 manda a experiência em 32 bits (o painel travava em 2.147.483.647 e passaria a mostrar número errado acima de 4,29 bilhões). O cliente novo pede 64 bits pelo opcode 225; o servidor responde e só então passa a mandar 64 bits para esse jogador (`player:ligarExperiencia64()`). Clientes antigos continuam com 32 bits.
   - **Treino e ferramentas na Store**: categoria **Treino** com as exercise weapons (sword, axe, club, bow, rod, wand, shield e wraps do Monk) comum/durable/lasting (500/1.800/14.400 cargas; 8/25/180 FOC); bonecos de treino (Exercise, Demon, Ferumbras e Monk Exercise Dummy) nos upgrades da casa; ferramentas multiuso (Sneaky Stabber of Eliteness, Squeezing Gear of Girlpower, Whacking Driller of Fate, 20 FOC) em Utilidades. O mapa já tem 14 exercise dummies comuns.
10. **VPS** ✅: instalação e atualização automática numa VPS Ubuntu 22.04/24.04 (8 GB de RAM; o servidor usa uns 4 GB).
    Na VPS, como root:
    ```bash
    curl -fsSL https://raw.githubusercontent.com/fellipelima-ti/ot.tibia/claude/jolly-cerf-yen2gz/preparar-vps.sh | bash
    ```
    - `preparar-vps.sh`: atualiza o Ubuntu, fuso de São Paulo, swap, baixa o FolgaOt em `/opt/folgaot`, firewall (SSH,
      7171, 7172, 80, 443), fail2ban, backup diário do banco em `/opt/backups` (7 dias) e roda os scripts abaixo.
      Rodar de novo **atualiza** tudo (código, servidor, site e cliente) sem apagar o banco.
    - `install.sh`: dependências, compila, cria o banco `folgaot` (senha aleatória no config.lua), o config.lua com o
      IP da VPS e o serviço `folgaot` (liga sozinho e reinicia se cair). Console: `journalctl -u folgaot -f`.
    - `instalar-site.sh`: o site (etapa 9). `publicar-cliente.sh`: monta o cliente apontado para a VPS e publica no site
      o `FolgaOt.zip` e o `FolgaOt-Instalador.exe` (página Baixar cliente).
    - **Atualização automática do cliente**: o cliente publicado pergunta ao site (`atualizar_cliente.php`) ao abrir,
      baixa só os arquivos que mudaram (de `/cliente_atual/`) e reinicia sozinho.
    - `criar-conta.sh conta "Nome" vocacao [--admin]` (pede a senha na tela) e `virar-gm.sh "Nome"` para a equipe.
    - FolgaCoins (FOC), a moeda do FolgaOt antigo: fica na conta (`accounts.coins`). `!coins` mostra o saldo e o God usa `/coins Nome, 100` (negativo tira). As "tibia coins" dos scripts do Canary são a mesma FOC.
    - Store de FOC (`data/scripts/sistemas/store_foc.lua`, janela `cliente/modules/game_shop`, botão "Store shop" do cliente): serviços (XP Boost, bênçãos, teleporte), poções, runas, 88 outfits do Tibia atual, utilidades e montarias. O GM muda preços com `/preco nome, valor`. Itens de casa (decorações, móveis, caixa de correio, santuários, casks/kegs e camas) vêm num kit: use dentro da casa para montar e `!embrulhar` para guardar (`data/scripts/sistemas/kits_casa.lua`, lista em `data/scripts/lib/store_casa.lua`). Coringas de Prey (5 por 5 FOC): 1 troca o bônus e renova as 2 horas, 5 escolhem qualquer monstro, e dá para renovar sozinho (`!prey auto <espaço> bonus|travar|nada`).
    - **Roda do Destino (Wheel of Destiny)** (`data/scripts/sistemas/roda_destino.lua`): do level 51, promovido, 1 ponto por level nas 36 fatias, pela janela oficial do cliente (botão Wheel of Destiny; ponte em `cliente/mods/folgaot_wheel`, opcode 218, e `cliente/modules/game_wheel/wheel.lua` deixa a janela ligada no 8.60). Só muda em zona de proteção. Valem: vida, mana e capacidade por ponto conforme a vocação, mitigação (0,03% por ponto), +1 skill da vocação e roubo de vida (0,75%) e de mana (0,25%) nas fatias cheias. **Revelação** (valores do Canary): domínio com 250/500/1000 pontos chega ao estágio 1/2/3, dá +4/+9/+20 de dano e a habilidade do domínio: Gift of Life (sobrevive a um golpe fatal e cura 20/25/30% da vida; recarga 30/20/10 h), as magias de revelação de cada vocação (Executioner's Throw, Divine Grenade, Great Death Beam, Spiritual Outburst, Divine Empowerment, Ice/Terra Burst e os Avatares, aprendidas e esquecidas pelo estágio; o Avatar dá 5/10/15% menos dano recebido e mais dano) e as passivas que as magias do Canary perguntam (`revelationStageWOD`, `instantSkillWOD`). **Magias melhoradas**: fatias "spell" cheias dão grau 1 e 2 às magias da vocação (dano, roubo de vida/mana da magia, mana mais barata, alvo extra, área e duração). **Gemas** (`data/scripts/sistemas/roda_gemas.lua`, Gem Atelier e Fragment Workshop da janela oficial): as gemas de cada vocação caem dos monstros (lesser de 1.000+ de experiência, a normal de 6.000+) e dos bosses com recompensa; revelar (gema + 125 mil / 1 kk / 6 kk) sorteia domínio e modificadores (1 básico, 2 básicos, 2 + supremo); trocar de domínio, travar, destruir (fragmentos) e equipar uma por domínio (Apply). Os modificadores valem com os vessels do domínio cheios (1/2/3) e sobem de grau no Workshop com fragmentos e gold. Efeitos gerados do Canary (`python3 tools/gerar_gemas_roda.py <canary>` grava `data/lib/folgaot/roda_gemas.lua`): resistências, vida, mana, capacidade, mitigação, esquiva, roubo de vida/mana, crítico, Revelation Mastery e dano das magias. Ainda sem efeito: redução de recarga das magias, cura das magias e os perks especiais (Battle Instinct...). `!roda` mostra o resumo; `!roda zerar` zera.
    - **Supply Stash** (`data/scripts/sistemas/supply_stash.lua`): depósito sem limite de itens empilháveis comuns (poções, runas, produtos de criatura; sem moedas). Clique direito num item: "Guardar no Supply Stash" ou "Guardar todos deste tipo" (de qualquer lugar); abrir e retirar em zona de proteção, pela janela oficial do cliente (botão Supply Stash ou o objeto do stash no depot; ponte em `cliente/mods/folgaot_stash`, opcode 219, e `cliente/modules/game_stash` liga a janela no 8.60). `!stash` lista o que tem guardado.
    - **Hirelings** (`data/scripts/sistemas/hirelings.lua`, NPC `data/npc/scripts/hireling.lua`): a lâmpada (item 29432) sai na Store de FOC (Itens FolgaOt, 250 FOC); usada dentro da sua casa, olhando para um piso livre, chama o ajudante (até 2 por casa). Ele é banqueiro (`saldo`, `depositar`, `sacar`), vende poções, runas e os pratos gourmet do Canary (`trade`) e compra o loot como o Mercador (`vender loot` / `vender mochila`). Volta sozinho quando o servidor liga; `!hireling` lista, `!hireling recolher` guarda na lâmpada e `!hireling roupa <nome>` troca a roupa. Se a casa mudar de dono, a lâmpada vai para o depot do antigo dono.
    - **Recompensa dos bosses** (como o Reward Chest do Tibia atual, `data/scripts/sistemas/recompensa_boss.lua`): os 350+ bosses com `rewardBoss` nos arquivos do Canary não soltam loot no corpo; cada jogador que causou dano recebe o próprio sorteio (mais chance para quem deu mais dano; o bônus de loot do Prey dá um segundo sorteio), numa mochila "recompensa de <boss>" na LootFOC ou, sem ela, no depot da cidade. Sem stamina (14 h ou menos), nada.
    - **Tasks e Mercador de Loot** (como no FolgaOt antigo):
      - `!task` (tasks fixas por level, uma por vez; `!task dragons`, `!task cancelar`) e `!task diaria` (sorteada entre as 4 mais altas do seu level, paga 1,5x e +5 FOC): `data/scripts/sistemas/tasks.lua`;
      - `!missao` (missão do dia: mate N de um monstro do seu level; `!missao coletar` dá experiência, gold no banco e 1 coringa de prey; 7 dias seguidos = +5 FOC; `!missao trocar`, a 1ª grátis): `missao_diaria.lua`;
      - tarefas de caça (3 espaços, o 3º só VIP; pontos trocados na loja de tarefas por coringas, poções e crystal coins), nas abas Tarefas e Loja de tarefas da janela do Prey (opcode 211) ou `!tarefa`: `tarefas_caca.lua`;
      - todo jogador que causou dano conta o abate (`abates.lua`);
      - **Mercador de Loot** perto do templo de cada cidade (o servidor cria ao ligar): `vender loot` (tudo da LootFOC), `vender mochila` e `preco <item>`, com o dinheiro no banco. Os preços são o maior valor que algum NPC paga (`python3 tools/gerar_precos_loot.py` gera `data/lib/folgaot/precos_loot.lua`).
    - VIP (`accounts.vip_ate`, 30 dias = 30 FOC, 90 dias = 80 FOC): +30% de experiência de monstros, barco e tapete grátis, autoloot e recompensa diária (`!vip`, `!vip comprar 30`, `!vip recompensa`; o GM usa `/vip Nome, dias`). LootFOC (450 FOC): bolsa que não pesa, com 1.017 espaços, que recebe o `!autoloot`. Ela fica presa no personagem, num lugar próprio do inventário (`CONST_SLOT_LOOTFOC`, slot 11): não dá para mover, trocar nem perder ao morrer, e no cliente o ícone dela aparece embaixo do botão de PvP só para quem comprou (clique para abrir; `cliente/mods/folgaot_lootfoc`). A LootFOC comprada antes vai sozinha para esse lugar no login. Tudo em `data/scripts/sistemas/vip_lootfoc.lua`; o peso zero e os 255 espaços ficam no C++ (`LOOTFOC_ACTIONID`). O desenho próprio (item 53074) é posto nos gráficos do cliente pelo `montar-cliente.sh` (`tools/ajustar_appearances.py desenho 53074 cliente/folgaot_sprites/mochila_lootfoc.png`).

## Depois do roteiro

- ✅ **Suporte**: chamados para a equipe no jogo (janela Suporte do cliente, `cliente/mods/folgaot_ticket`, ou `!ticket
  <mensagem>` / `!tickets`) e no site (página Suporte). Os dois usam as mesmas tabelas (`folgaot_tickets` e
  `folgaot_ticket_msgs`, criadas ao ligar o servidor). A equipe (grupo com acesso no jogo, conta tipo 3+ no site) vê
  todos os chamados abertos, responde e fecha; o jogador recebe aviso no jogo, inclusive ao entrar.
- ✅ **Assistente (o bot do FolgaOt, o único permitido)**: `cliente/mods/folgaot_assistente` (Ctrl+J). Cura, combate com
  **rotação de magias** (cada magia com a sua recarga, tirada da lista de magias do cliente; pula as que estão
  recarregando, sem mana ou acima do level; a recarga só conta quando a magia sai de verdade), suporte, anel e amuleto,
  amigos, cavebot (pontos gravados ou auto explore: caça sozinho) e outros. Os botões **Montar rotação** e **Montar cura**
  preenchem as listas com as magias da vocação e do level. A vocação vem do servidor (opcode 210,
  `data/scripts/sistemas/vocacao_cliente.lua`), e a barra de atalhos mostra a recarga das magias e runas.
  - **Jeito de atacar de cada vocação** (aba Cavebot): knight e monk vão para cima do monstro; paladin e magos ficam a
    3-4 sqm e saem de perto quando o monstro encosta. O botão **Montar ataque da vocação** monta a rotação como cada
    vocação caça no Tibia atual: as áreas grandes (exevo gran mas, exori gran) só com 3 ou mais monstros, as outras áreas
    com 2, a runa de área dos magos (Great Fireball / Avalanche) com 2, as magias no alvo e a Sudden Death no alvo.
    Runa que o jogador não tem é pulada.
  - **Cavebot**: no fim dos pontos, rota em círculo recomeça e rota de ida volta pelos pontos; ponto inalcançável é
    pulado; o auto explore volta pelo caminho no fim da cave sem parar.
- ✅ **Cliente como o do FolgaOt antigo**: instalador para Windows (`FolgaOt-Instalador.exe`, NSIS,
  `cliente/instalador/folgaot.nsi`, gerado pelo `publicar-cliente.sh`: instala sem pedir administrador, atalho na área de
  trabalho e no menu Iniciar) e a **abertura** com o logo do FolgaOt e o emblema girando enquanto o cliente carrega
  (`cliente/init.lua`, imagens em `cliente/data/images`), com a atualização automática. O `montar-cliente.sh` também põe
  os módulos do OTClient que o FolgaOt muda (`cliente/modules`: Cyclopedia no 8.60, FPS e ping no canto) e tira o bot do
  OTClient (`game_bot`): o único bot é o Assistente.
- ✅ **Ritmo das hunts**: experiência por estágios (levels 1-50: 200x, 51-100: 140x, 101-200: 80x, 201-300: 48x,
  301+: 32x; `experienceStages` no config.lua), skills 6x, magic level 6x, loot 2x, respawn normal. Na VPS o `install.sh`
  troca os estágios de fábrica do TFS e os antigos do FolgaOt pelos atuais, e skills e magic level de 3x para 6x (se você já mudou os seus, ele não mexe).
- ✅ **Aviso a cada level** (`data/scripts/sistemas/aviso_level.lua`): parabéns, as magias e runas novas da vocação
  (`data/lib/folgaot/magias_level.lua`, gerada por `python3 tools/gerar_magias_level.py` a partir da página de Magias),
  as tasks liberadas e lembretes (vocação no 8, promoção no 20, dicas). Sem novidade, diz qual é a próxima magia.
- ✅ **Recargas das magias como no Tibia atual** (`src/spells.cpp`, `Player::magiaRecarregando`): cada magia tem a sua
  recarga e o grupo (ataque, cura, suporte) só trava pelo `groupCooldown` (2 s). O 8.60 usava uma exaustão só para todas
  as magias de ataque, com a duração da magia lançada: depois de um `utori kor` (30 s) o knight ficava 30 s sem atacar.
