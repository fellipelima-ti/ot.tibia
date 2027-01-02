# Roteiro de teste do FolgaOt (a cada atualização)

**1. Automático, na VPS (1 minuto).** O atualizador já roda isto no fim; para rodar de novo:

```bash
sudo bash /opt/folgaot/testar-vps.sh
```

Tudo precisa dar **OK**. Um **AVISO** não impede jogar, mas vale olhar. Uma **FALHA** precisa ser resolvida antes de chamar os jogadores.

**2. No jogo, no Windows (5 minutos).**

- [ ] O cliente abre, atualiza sozinho e toca a música da abertura
- [ ] Login com uma conta de teste; a lista de personagens aparece
- [ ] Andar pelo teclado e pelo clique no mapa
- [ ] Atacar um monstro: o contorno vermelho aparece nele e ele morre
- [ ] Loot: abrir o corpo, pegar itens (e o LootFOC/Quick Loot, se for VIP)
- [ ] Usar uma magia pela barra de ações e uma poção
- [ ] Abrir as janelas: Store, Prey, Bestiário, Bênçãos, Highscores, Task Board, Analytics
- [ ] Visual: bordas levemente escuras, sombras nos pés dos bonecos (Ctrl+Shift+V liga/desliga)
- [ ] Falar com um NPC (hi / trade) e comprar algo
- [ ] Sair (logout) e entrar de novo

**3. No celular (5 minutos).**

- [ ] O app abre, atualiza sozinho e entra na conta
- [ ] O mapa ocupa a tela toda, sem faixas azuis
- [ ] Andar segurando o analógico por 30 segundos **sem cair do jogo**
- [ ] Botões Use / Attack / Follow / Look funcionam; o Chat abre e fecha
- [ ] Atalhos: a poção de vida, a de mana e o ataque funcionam (segurar troca)
- [ ] O botão "Mais" da barra de cima mostra os outros botões

**4. No site (2 minutos).**

- [ ] A página inicial abre; o download do Windows e o do Android funcionam
- [ ] Criar uma conta e um personagem (o **Monk** aparece na lista)
- [ ] Rankings e página do personagem abrem
- [ ] Equipe: a página `?subtopic=erros` abre e mostra os erros que os clientes mandaram

Se algo falhar: mande print ou a mensagem de erro. Os erros do cliente também chegam sozinhos na página de erros do site.
