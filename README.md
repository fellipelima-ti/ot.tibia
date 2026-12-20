# OT Tibia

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
mysql -e "CREATE DATABASE ottibia"
mysql ottibia < schema.sql
```

Copie `config.lua.dist` para `config.lua`, ponha usuário, senha e nome do banco e rode `./build/tfs`.
O `config.lua` não vai para o repositório (fica só na sua máquina ou VPS).

## Roteiro

Cada etapa é testada no servidor e no cliente antes de seguir.

1. **Base 8.60 rodando**: motor compilado (com a correção do GCC 13 em `src/lockfree.h`), banco e servidor no ar. ✅
2. **Itens do Tibia atual**: estender o `items.otb`/`items.xml` com os itens novos, mapeando cada id do Canary para o 8.60.
3. **Mapa**: o mapa global do Tibia atual convertido para 8.60 (itens traduzidos, casas, spawns, templos).
4. **Monstros e NPCs**: monstros, bosses e NPCs do Canary convertidos para o formato do TFS 1.5.
5. **Magias e vocações**: magias do Tibia atual adaptadas ao 8.60.
6. **Quests**: quests do Canary portadas, com o quest log.
7. **Sistemas do Tibia atual**: Prey, Bestiário, Bosstiary, Imbuements, Forja, Daily Reward, Market.
8. **Cliente**: OTClient com os gráficos do Tibia atual falando o protocolo 8.60.
9. **Site**: contas, personagens, rankings.
10. **VPS**: instalação e atualização automática.
