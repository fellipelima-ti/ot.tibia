# Conexão e proteção contra DDoS do FolgaOt

## O que já está feito na VPS

O atualizador (`preparar-vps.sh`) já aplica três proteções:

- **Firewall:** só ficam abertas as portas 22 (SSH), 7171 e 7172 (jogo), 80 e 443 (site).
- **fail2ban:** bloqueia quem tenta adivinhar a senha do SSH.
- **`configurar-protecao.sh`:**
  - o kernel aguenta uma inundação pequena de pedidos de conexão (SYN cookies);
  - cada IP pode abrir no máximo 40 conexões novas por minuto nas portas do jogo. Isso é folgado: um login normal abre 2, e vários jogadores no mesmo IP (internet de celular) continuam entrando.
- **No próprio servidor do jogo:** quem manda mais de 25 pacotes por segundo é desconectado (proteção contra flood).

Essas proteções seguram abuso de **um** IP. Um **DDoS de verdade** vem de milhares de máquinas e entope a internet da VPS antes de chegar nela; contra isso, nada instalado dentro da VPS resolve.

## O que muda de verdade

**1. Tirar o servidor de conexão doméstica**

O IP atual parece ser de uma operadora de internet residencial. Na prática, isso costuma dar:

- ping que oscila e upload limitado;
- IP que pode mudar;
- nenhuma proteção contra DDoS;
- contrato que muitas vezes não permite servidor.

Uma VPS num datacenter em São Paulo costuma dar ping de 5 a 40 ms para a maior parte do Brasil.

**2. Escolher hospedagem com anti-DDoS incluso**

Ao comparar planos, confira:

- **Datacenter no Brasil** (São Paulo), para o ping ser baixo.
- **Proteção DDoS incluída e sempre ligada**, não "sob demanda". De preferência com filtro para jogos (TCP), não só para sites.
- **8 GB de RAM ou mais:** o mapa inteiro do FolgaOt usa uns 4 GB.
- **IP fixo** e possibilidade de trocar de IP se ele for atacado.
- Algumas empresas vendem VPS específicas para servidores de jogos ("game VPS"). Procure avaliações de donos de OT antes de contratar.

**3. Esconder o IP real**

- O site pode ficar atrás da Cloudflare (grátis), que esconde o IP e segura ataques ao site.
- A Cloudflare grátis **não** passa a porta do jogo: por isso o cliente conecta direto no IP. Para esconder também a porta do jogo, existem proxies TCP para jogos, pagos. Vale quando o servidor já tiver movimento.
- Não divulgue o IP em lugar nenhum, só o domínio. O cliente pega o endereço sozinho pelo site.

**4. Se estiver sendo atacado agora**

1. Confira se é ataque: o servidor fica no ar, mas ninguém conecta, e o `testar-vps.sh` mostra as portas abertas.
2. Fale com o suporte da hospedagem; nas que têm anti-DDoS, o filtro liga sozinho.
3. Se o IP estiver marcado, troque o IP e atualize o cliente. O `publicar-cliente.sh` grava o IP novo no site, e o PC e o celular pegam o novo endereço pela atualização automática. O celular antigo precisa do APK novo, que é gerado sozinho.

## Mudando de VPS

Tudo é reinstalado com um comando na VPS nova:

```bash
curl -fsSL https://raw.githubusercontent.com/fellipelima-ti/ot.tibia/claude/jolly-cerf-yen2gz/preparar-vps.sh | bash
```

Depois, restaure o backup do banco (o `configurar-backup-fora.sh` mostra o comando) e aponte o domínio para o IP novo.
