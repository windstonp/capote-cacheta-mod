# Cacheta com cara de modo oficial: design

Data: 2026-12-11. Fase 2.

| Fase | Conteúdo | Estado |
|---|---|---|
| 1 | Offline com bots, jogável | Feita: branch `fase1-offline` |
| 2 | Igual a um modo oficial do Capote, estável | Este documento |
| Futuro | Baixar jogos antes de bater; arte, animação ou som novos (pak Blueprint); online | Fora deste documento |

Caminho técnico: **só UE4SS/Lua**. O usuário escolheu este caminho em 2026-12-11, depois de comparar com um mod Blueprint.

## Objetivo

Quem joga não percebe que é mod. Câmera, mão, teclas, HUD, sons, pausa e TV funcionam como nos modos do
Capote. Nenhuma peça de outro modo aparece. Uma partida inteira roda sem erro no log e sem travar.

## Critério "parece oficial"

Cada item é conferido no jogo na entrega (Tarefa 9 do plano):

1. **Nada de outro modo aparece**, em nenhum momento entre o JOGAR e a volta ao menu: balões, dicas ou textos do
   tutorial, cartas ou HUD do Truco, ou a palavra "tutorial".
2. **Câmera do seu assento:** a mesma do Truco e do Capote. Não existe câmera do mod.
3. **Cartas na mão:** cada personagem segura as próprias cartas, no tamanho das cartas do Truco.
   - Espaço faz o seu personagem olhar a mão, como no Truco.
   - Os bots seguram o leque de costas para você.
4. **Teclas dos modos de cartas do jogo:** setas escolhem, Enter confirma, Espaço mostra a mão e Esc pausa.
   O mouse também funciona.
5. **HUD:** os textos da Cacheta aparecem num HUD do jogo (Rive). Se nenhum servir, aparecem num HUD com a fonte
   do jogo. Não existe texto 3D solto na mesa.
6. **Sons:** os do próprio jogo ao embaralhar, distribuir e jogar uma carta.
7. **F10 e Esc:** F10 abre e fecha a TV do bar, como nos outros modos. Esc → `SAIR DA PARTIDA` volta ao menu.
8. **Nada pisca:** nenhum elemento aparece e some. Isso inclui a entrada na mesa: do carregamento vai direto para a
   mesa da Cacheta pronta.
9. **Estável:**
   - Uma partida inteira roda sem linha `erro` no `Cacheta.log` e sem dump.
   - Sair a qualquer momento para tudo, seja pela pausa, pelo fim da partida ou pelo jogo trocando de mapa.
   - Ao sair, não sobra carta nem texto no menu.

## Fora do escopo

- **Online e salas com amigos.**
- **5 e 6 jogadores.**
- **Animações, sons e arte 3D novos.** Ficam para um pak Blueprint numa fase futura.
- **XP, conquistas e estatísticas.**
- **Escolher as variantes de regra pelo menu.**
- **Baixar jogos antes de bater (futuro).** Descrição, para quando a funcionalidade entrar:
  - Na sua vez, você baixa na mesa jogos de 3 ou mais cartas antes de bater.
  - Você pode puxá-los de volta para a mão.
  - Isso tira da mão o que já está pronto, para o jogador focar nas cartas que faltam.
- **Controle (gamepad).** Entra nesta fase só se a investigação (Tarefa 1) mostrar que as teclas chegam pelas ações
  do próprio jogo, porque nesse caso o controle vem junto. Caso contrário, fica para depois.

## Regras

São as mesmas da fase 1 (`Scripts/cacheta/config.lua` e a seção "Regras" de
`2026-12-10-cacheta-offline-design.md`). Nada muda.

## Como aparece no jogo

- **Entrada:** bloco Cacheta → JOGAR → carregamento → fade do preto para a mesa do bar. Você aparece no seu
  assento, com 3 personagens.
  - O bloco tem imagem própria: um PNG em `assets/`, feito de uma captura da mesa da Cacheta.
- **Câmera:** a do seu assento. O mouse olha em volta como no Truco, se o Truco fizer isso (a Tarefa 1 confere).
- **Cartas:**
  - São as cartas do 21 da Bete (`BP_CardBeteJack_C`, as únicas com 8, 9 e 10), na escala das cartas do Truco.
  - Cada mão fica presa no socket da mão do personagem, no leque do jogo (`ACapoteTrucoDeck.HandFanConfig`), com
    até 10 cartas.
  - Monte, lixo e vira ficam nas âncoras do `ACapoteTrucoDeck` (`StackAnchor`, `DiscardAnchor`, `ViraAnchor`).
- **Sua mão:**
  - Começa organizada, com os jogos primeiro. Depois a ordem é sua: a carta comprada entra na ponta direita.
  - Shift + seta move a carta escolhida uma posição.
  - Arrastar com o mouse solta a carta no lugar de outra.
  - Dá para organizar a qualquer hora da rodada, inclusive na vez dos outros.
- **Sua vez de comprar:** as setas alternam entre monte e lixo (a pilha escolhida fica realçada) e Enter compra.
  Também dá para clicar na pilha.
- **Sua vez de descartar:**
  - As setas escolhem a carta, que sobe no leque, e Enter descarta.
  - Com o mouse, o 1º clique escolhe e o 2º descarta.
  - B bate.
- **Recusas têm aviso:** tentar descartar a carta que veio do lixo, ou apertar B sem batida, mostra um aviso no HUD.
- **Fim da rodada:** os jogos de quem bateu ficam abertos no centro por 3 s. Não dá para mexer nas cartas.
- **Fim da partida:** o vencedor aparece no HUD por 5 s e o jogo volta ao menu.
- **Pausa:** Esc abre o menu de pausa do jogo e a partida espera. Onde o menu diria "tutorial" ele diz "partida".
  `SAIR DA PARTIDA` volta ao menu.
- **TV:** F10 abre e fecha a TV do bar.
  - Enquanto o mod está carregado, ele tira o F10 das teclas do console do UE4SS. O console continua abrindo com
    Tab ou ~.
  - Assim o F10 volta a abrir a TV em todos os modos.

## Textos (cópia exata)

**Continuam da fase 1:**
- `Sua vez: compre do monte ou do lixo`
- `Vez de <nome>`
- `<nome> bateu! Os outros perdem 1 vida` / `… perdem 2 vidas` (quando é você: `Você bateu! …`)
- `<nome> saiu da mesa`
- `O monte acabou: o lixo foi embaralhado`
- `Rodada empatada: ninguém perde vida`
- `Você venceu a Cacheta!` / `<nome> venceu a Cacheta!`
- Assento: `<nome> · 1 vida` / `<nome> · <n> vidas`
- Sufixo da linha de status: `  ·  Coringa: <A|2..10|J|Q|K>`

**Trocados** (os da fase 1 falavam de clique duplo):
- `Sua vez: descarte uma carta`
- `Sua vez: descarte uma carta ou aperte B para bater`

**Novos:**
- `Essa carta veio do lixo: descarte outra`
- `Ainda não dá para bater`
- **Linha de dicas** (`SEP` = `  ·  `; a Tarefa 1 pode trocá-lo por `  -  ` se a fonte do HUD não tiver o `·`):
  - na compra: `Setas: escolher` SEP `Enter: comprar` SEP `Espaço: ver a mão`
  - no descarte: `Setas: escolher` SEP `Enter: descartar` SEP `Shift + setas: mover`, e mais SEP `B: bater` quando
    houver batida
  - fora da sua vez: `Shift + setas: mover` SEP `Espaço: ver a mão`
- **Menu de pausa:** cada texto com "tutorial" troca, nesta ordem:
  1. `DO TUTORIAL`→`DA PARTIDA`
  2. `do tutorial`→`da partida`
  3. `O TUTORIAL`→`A PARTIDA`
  4. `o tutorial`→`a partida`
  5. `TUTORIAL`→`PARTIDA`
  6. `Tutorial`→`Partida`
  7. `tutorial`→`partida`

  Por exemplo, `SAIR DO TUTORIAL` vira `SAIR DA PARTIDA`.

## Arquitetura

**Núcleo puro (testado no lupa).** Ganha:
- `handorder`: a ordem da sua mão.
- `handfan`: as posições do leque, calculadas a partir do `HandFanConfig` do jogo.
- `players`: o nome de reserva para assento sem nome.
- `logpath`: o caminho do log, derivado do próprio script.

E muda:
- `controls`: ganha cursor, pilhas, Enter, mover e arrastar.
- `texts`: ganha os textos novos e a troca da pausa.
- `director`: passa a avisar a View de `humanTurn`, `notice` e `seatsChanged`.

**Camada Unreal.** Tudo o que o mod procura no jogo (caminhos, nomes e números) fica em um só lugar,
`Scripts/cacheta/ue/gamerefs.lua`, para que uma atualização do Capote se ajuste num ponto só.

| Módulo | O que muda |
|---|---|
| `host` | Âncoras do deck, câmera do assento, fade de entrada, teclas do Truco desligadas na partida, saída por troca de mapa |
| `cardview` | Prende a carta ao socket do personagem; escala do Truco |
| `view` | Leque na mão, ordem, foco, sons |
| `input` | Ações por gancho ou por tecla, Espaço e arrastar |
| `hud` | HUD do jogo |
| `pausemenu` | Textos da pausa |
| `tv` | F10 |
| `menu` | Imagem própria do bloco |

**Sai:**
- a câmera fixa;
- os textos 3D;
- o F10 de sair;
- o vigia que esconde o Truco a cada 0,5 s (passa a esconder uma vez na entrada e a impedir que o tutorial avance);
- o `fan`/`fan_data` da fase 1.

**Regra de threads da fase 1, mantida:** a Unreal só é chamada no relógio da game thread
(`LoopInGameThreadAfterFrames`) ou em ganchos da própria Unreal (`RegisterHook`, `RegisterLoadMapPreHook`). Nunca
`LoopAsync`, `ExecuteWithDelay`, `ExecuteInGameThread` nem `RegisterKeyBind`.

## Riscos

1. **HUD:** os HUDs Rive podem não aceitar os textos da Cacheta sem sobrar pedaço de outro modo. A Tarefa 1 decide.
   Se nenhum servir, a saída é um HUD com a fonte do jogo.
2. **Olhar a mão:** pode depender de uma partida de Truco de verdade. A Tarefa 1 testa a saída de chamar o evento do
   personagem diretamente. Se nenhuma saída funcionar, a execução para e o usuário decide.
3. **Leque na mão:** as cartas do 21 da Bete presas à mão podem não acompanhar a animação de olhar a mão. A Tarefa 1
   decide.
4. **Entrada na mesa:** o carregamento do tutorial pode mostrar arte do Truco. A saída prevista é o fade do preto.
5. **Atualizações do Capote** podem mudar nomes. Tudo fica em `gamerefs.lua`.
6. **Teclas reais:** testar com teclas reais toma o foco da janela do jogo. Antes de mandar uma, a execução confere se
   o usuário está usando o PC (na fase 1, ele jogava enquanto os testes rodavam).
