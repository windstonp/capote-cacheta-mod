# Cacheta online em salas: design

Data: 2026-12-12. Fase 3.

| Fase | Conteúdo | Estado |
|---|---|---|
| 1 | Offline com bots, jogável | Feita: `fase1-offline`, no GitHub (`main` 83b0eab) |
| 2 | Igual a um modo oficial do Capote, estável | Feita: `fase2-oficial`, local, sem merge |
| 3 | Online em salas, com as configurações de um modo oficial | Este documento |

Caminho técnico: **só UE4SS/Lua**, como nas fases 1 e 2.

## O pedido

> "vamos criar o plano com o superpowers para fazer o online funcionar com esse mod e pra isso ele tem que
> funcionar nas interfaces do jogo ali como em ao clickar em salas e ir em criar bar ter o modo cacheta com as
> configurações certinhas como tempo pra jogar mapa etc ai ele vai poder selecionar todas as configs como se fosse
> um modo original mesmo por exemplo variantes ('hoje so tem a atual (original)') permitir espectadores que podem
> ver cartas ou nao e o maximo de jogadores e o tempo pros players jogarem e a seleção do mapa como organizações
> codigos da sala etc tudo como se fosse os modos oficiais"

O usuário pediu o plano direto, sem responder às perguntas da conversa. Por isso, cada escolha marcada com
**(decisão minha)** foi feita por mim e pode ser corrigida na leitura.

## Objetivo

- Em **Salas → Criar bar**, a Cacheta aparece junto com os modos do jogo.
- Quem cria o bar escolhe as configurações da Cacheta no painel de regras do jogo, do mesmo jeito que no Truco.
- Os amigos entram como em qualquer sala: código, convite ou lista de salas.
- Na partida, cada jogador vê só a própria mão. Os espectadores veem o que a sala permitir.

## O que o jogo já tem (achados de 2026-12-12)

- **A sala roda no PC de quem cria o bar.**
  - Nesta versão (2.0.4, canal `live`), o serviço de servidores dedicados está desligado
    (`CapoteRoomServiceSettings.bEnabled = false`), e os canais `dev,beta,live` usam o anfitrião como servidor.
  - É isso que torna o modo possível: o mod do anfitrião roda as regras da partida.
- **A sala é um mapa, o bar,** com `CapoteLobbyGameMode` e `CapoteLobbyGameState`.
  - O lobby tem:
    - `ApplyHostSelection(VariantId, GameModeTag)`, em que `VariantId` é o mapa;
    - `StartMatchTravel`;
    - `SetMatchSpectatorsEnabled` e `SetLobbyMaximumActivePlayerCount`;
    - `AddLobbyBotToTrucoTeam`, `SetTrucoLobbyTeamDisplayNames` e `SetHostedLobbyPassword`.
  - Na viagem para a partida, o estado fica em `CapoteLobbySessionSubsystem` (`FCapoteLobbySessionSnapshot`: modo,
    mapa e `MatchConfig`).
- **A tela da sala é Rive** (`UCapoteRiveRoom`). Ela tem o quadro de regras (`RulesVM`), o de lugares
  (`PlacesVM`), o de amigos e as fotos dos modos por `ECapoteGameType` (Capote, Truco, Pool, Domino).
- **As configurações** vêm de `DA_LobbyCustomizationCatalog` (schema 5).
  - Para o Truco há:
    - Variante (Paulista, Mineiro, Gaudério);
    - Jogadores (2, 4 ou 6);
    - Tempo de jogada (`Shared.TurnSeconds`: 15, 30, 45, 60, Padrão);
    - Permitir espectadores (`Shared.AllowSpectators`) e Espectadores veem as cartas
      (`Shared.SpectatorsSeeCards`);
    - Torneio, Baralho limpo e Tempo de resposta.
  - Cada configuração diz a quais modos se aplica (`ApplicableGameModes`) e se aparece (`bVisible`).
- **A mesa:**
  - `ACapoteTrucoDeck` tem `Seat0Anchor`…`Seat3Anchor`, `StackAnchor`, `DiscardAnchor`, `ViraAnchor` e
    `HandFanConfig`, que são as peças da mesa da fase 2.
  - O deck do Capote (`ACapoteDeck`) não tem âncora nenhuma.
- **O canal entre mods:** o plugin SteamCorePro, que já vem no jogo, expõe `USteamProNetworking` com
  `SendP2PPacket`, `ReadP2PPacket`, `IsP2PPacketAvailable` e `AcceptP2PSessionWithUser`. São chamáveis por
  Blueprint, logo também pelo UE4SS.
- **O relógio de vez:** `UCapoteTurnTimerWidget` (`ShowTimer`, `UpdateTimer` e `HideTimer`).
- **O Dominó** já está nos arquivos (modo, mapas e configurações), mas ainda não foi lançado.

## Como fica para quem joga

### Criar o bar

- Salas → Criar bar → no bar, o seletor de modos da sala mostra **Cacheta**.
- Painel de regras da Cacheta:

  | Configuração | Opções | Padrão |
  |---|---|---|
  | Variante | Original (a única, por enquanto) | Original |
  | Jogadores | 2 ou 4 | 4 |
  | Tempo de jogada | 15, 30, 45 ou 60 s | 30 s |
  | Permitir espectadores | sim / não | o do jogo |
  | Espectadores veem as cartas | sim / não | o do jogo |

- **Mapa:** os lugares do jogo que têm a mesa do Truco. A Tarefa 1 do plano descobre quais são.
- **Tudo o mais é do jogo:** código da sala, senha, só amigos, convites, prontos, expulsar, bots nos lugares vazios
  e a lista de salas.
  - O pedido cita "organizações". A Tarefa 1 lista o que a tela da sala oferece, e o que a sala do Truco tiver, a da
    Cacheta também tem.
- Os times do Truco não existem na Cacheta. Os espaços dos times viram os lugares da mesa, e os nomes dos times
  ficam "Mesa" **(decisão minha)**.
- O nome da sala ganha "Cacheta · " na frente, porque a lista mostra o ícone do Truco **(decisão minha)**.

### Quem pode entrar (decisão minha)

- **Só quem tem o mod, na mesma versão.**
- Quem entra sem o mod (ou com outra versão) aparece na lista da sala marcado com "sem o mod" (ou "mod de outra
  versão").
- Enquanto houver alguém assim na sala, como jogador ou espectador:
  - o JOGAR não começa;
  - aparece o aviso "Todos na sala precisam do mod da Cacheta".
- O anfitrião expulsa a pessoa pelo botão do jogo, ou ela sai. Sem o mod, ela veria uma mesa do Truco parada.

### A partida

É a da fase 2, com estas mudanças:

- **Lugares:** cada jogador senta no seu lugar, com a câmera do próprio personagem. Os lugares vazios são jogados
  pelos bots da Cacheta, com o nome do personagem do bot do jogo.
- **Tempo de jogada:** a contagem aparece no relógio de vez do jogo.
  - Se o relógio não puder ser usado, a contagem vai para a linha de status.
  - O tempo vale para a vez inteira (comprar e descartar) **(decisão minha)**.
  - Quando o tempo acaba, o bot joga aquela vez pelo jogador, que vê "Tempo esgotado: o bot jogou por você".
- **Pausa:** Esc abre a pausa sem parar a partida, como nos modos online. `SAIR DA PARTIDA` sai da sala.
- **Um jogador sai:** o lugar dele passa a ser de um bot, e todos veem "{nome} saiu; um bot assumiu o lugar".
- **O anfitrião sai:** a partida acaba para todos, porque o jogo já leva todo mundo de volta.
- **Na máquina de cada um, igual à fase 2:** organizar a mão, Alt, Espaço, a aura e o painel do coringa.
- **Espectadores:**
  - Assistem da câmera que o jogo dá aos espectadores do Truco.
  - Veem o verso das cartas de todos, ou todas as mãos se a sala deixar.
- **Fim:** o resultado da fase 2. Depois, o mesmo que o Truco faz no fim de uma partida na sala; a Tarefa 1 confere o
  que é.

### Privacidade das cartas

- **Cada convidado recebe:**
  - a própria mão;
  - as cartas públicas: a vira, o lixo, as compras do lixo, os descartes e, no fim, os jogos de quem bateu;
  - do resto, só a quantidade de cartas.
- **Ids das cartas:** na rede, cada carta tem um id embaralhado a cada rodada, para ninguém deduzir a carta pelo id.
- **Espectador:** recebe o mesmo que um convidado sem mão. Se a sala deixa ver as cartas, recebe todas as mãos.
- **Trapaça:** o PC do anfitrião embaralha e conhece tudo. Proteção contra trapaça do anfitrião fica fora.

## Fora do escopo

- Fila online (o JOGAR online e a partida rápida). Só salas.
- 3, 5 e 6 jogadores. A sala do Truco só tem 2, 4 ou 6, e a mesa tem 4 âncoras.
- Voltar para a partida depois de cair.
- Servidores dedicados.
  - Se a Luski ligar o serviço, a sala da Cacheta precisa continuar no PC do anfitrião.
  - A Tarefa 1 anota onde o jogo decide isso, mas não muda nada agora.
- Vidas configuráveis, XP, estatísticas e conquistas.
- Controle (gamepad) além do que a fase 2 já tem.
- O modo offline continua como está.

## Abordagens

### Onde a sala da Cacheta mora

1. **Sala do Truco por baixo (escolhida, decisão minha).**
   - O bar é uma sala do Truco de verdade, criada pelo fluxo do jogo. A Cacheta só muda o que aparece e a partida.
   - Código, senha, convites, mapa, espectadores e lista de salas funcionam sem o mod reescrever nada.
   - É o mesmo truque do offline, que usa o 21 da Bete por baixo.
   - O Truco ganha do Capote como modo por baixo porque o deck do Truco tem as âncoras da mesa da fase 2, e o do
     Capote não.
   - Custo:
     - o Truco nativo precisa ficar parado na partida, no anfitrião e nos convidados;
     - só 2 ou 4 jogadores;
     - a lista de salas mostra o ícone do Truco.
2. **O espaço do Dominó, como no menu offline.**
   - Teria um ícone próprio na lista.
   - Quebra quando o Dominó for lançado, a mesa do Dominó não tem âncoras de cartas, e o fluxo de salas do Dominó
     pode estar incompleto.
3. **Uma sala própria do mod**, com um lobby Steam e telas do mod.
   - Dá liberdade total, mas refaz código, mapa, espectadores e convites.
   - É o contrário de "como os modos oficiais".

### Como os mods conversam

1. **O anfitrião decide e manda mensagens Steam P2P (escolhida, decisão minha).**
   - O mod do anfitrião embaralha, decide a vez, confere as jogadas e manda a cada pessoa só o que ela pode ver.
   - Os convidados só desenham e mandam as próprias jogadas.
   - Usa um canal P2P que o jogo não usa.
2. **Todos simulam a partida com a mesma semente (lockstep).**
   - É bem mais simples, mas cada PC teria todas as mãos.
   - Qualquer console, como o próprio CachetaDev, mostraria as cartas dos outros, e "espectadores não veem as
     cartas" seria só aparência.
3. **Mensagens pelo chat do lobby Steam.** Chegam a todos da sala, então a mão de cada um passaria por todos os PCs.

Se nenhum canal privado funcionar pelo UE4SS, a fase para e volta ao usuário. Não existe plano B que exponha as
mãos.

## Arquitetura

### Núcleo puro, testado no lupa

- `cacheta/version.lua`: `MOD` (versão do mod) e `PROTO` (versão do protocolo).
- `cacheta/roomrules.lua`: as configurações da Cacheta, os padrões e a tradução dos valores da sala do Truco.
- `cacheta/net/wire.lua`: transforma mensagens em bytes e de volta, com a versão do protocolo.
- `cacheta/net/seatmap.lua`: lugar na partida (a ordem da mesa nativa) ↔ posição na tela de cada um (você = 1).
- `cacheta/net/handshake.lua`: o "olá" entre mods e a situação de cada pessoa da sala (com o mod, sem o mod,
  outra versão).
- `cacheta/net/hostside.lua`:
  - a view remota de cada convidado e de cada espectador, que filtra o que cada um pode ver e embaralha os ids;
  - a entrada das jogadas que chegam.
- `cacheta/net/guestside.lua`:
  - aplica as mensagens na View local, com o mesmo formato de chamada que o diretor usa offline;
  - mantém a cópia pública da rodada;
  - manda as jogadas.
- **O diretor passa a ter:**
  - uma plateia: várias views, cada uma do ponto de vista de um lugar ou de um espectador;
  - lugares de três tipos: local, remoto e bot;
  - jogadas por lugar;
  - o tempo de jogada;
  - a saída de jogador.
- **Offline**, o diretor tem uma plateia de uma view só, e tudo continua igual.

### Camada Unreal

- `ue/steamnet.lua`: o canal P2P e a identidade Steam de cada pessoa da sala.
- `ue/room.lua`: a Cacheta na sala:
  - o seletor de modos e o painel;
  - o nome da sala;
  - a marca "sem o mod";
  - o bloqueio do JOGAR;
  - a leitura das configurações.
- `ue/onlinetable.lua`: a mesa do Truco online, no anfitrião e nos convidados:
  - lugares e jogadores;
  - o Truco nativo parado;
  - a câmera de espectador.
- `game.lua`: a partida online, com os papéis de anfitrião, convidado e espectador.
- `ue/view.lua`, `ue/cardview.lua` e `ue/hud.lua`:
  - cartas escondidas;
  - a carta revelada quando alguém a descarta;
  - o relógio de vez.

## Testes no jogo

- **Salas de teste:** sempre privadas, com senha ou só amigos, para nenhum estranho entrar. Nunca entre na fila
  online.
- **Segundo PC:** as Tarefas 2, 9 e 10 precisam de um segundo PC, com outra conta Steam que tenha o Capote e o mod
  instalado. Ali o usuário participa.
- Todo o resto se testa com um PC só: a sala com bots e a mesa com o anfitrião sozinho.

## Critério de pronto ("parece oficial online")

Cada item é conferido na entrega, com dois PCs:

1. A Cacheta aparece no seletor de modos do bar, com o painel da tabela acima. Mudar uma configuração no anfitrião
   aparece no painel do convidado.
2. O código da sala, a senha, os convites, a lista de salas e o mapa funcionam como no Truco.
3. Alguém sem o mod é marcado e impede o JOGAR. Com todos com o mod, o JOGAR leva todos à mesa da Cacheta, sem
   aparecer nada do Truco.
4. Cada um vê só a própria mão. O espectador vê o que a sala permitir.
5. O tempo de jogada conta no relógio do jogo e, quando acaba, o bot joga.
6. Quem sai vira bot e a partida segue. Se o anfitrião sai, todos voltam sem erro.
7. Uma partida inteira roda sem linha `erro` no `Cacheta.log` de nenhum dos dois PCs e sem dump.
8. A Cacheta offline continua igual à fase 2.

## Riscos

Cada risco vira uma pergunta da investigação, com uma regra de parada.

1. **Parar o Truco nativo na partida online,** no anfitrião (que é o servidor) e nos convidados, sem derrubar a
   sala. Se não der, a fase para e volta ao usuário.
2. **O P2P do SteamCorePro pelo Lua:** a identidade Steam, os bytes e o aceite da sessão. Se não der, testa outro
   canal privado do SteamCore. Se nenhum funcionar, para.
3. **Pôr a Cacheta no seletor de modos da sala e trocar o painel.** Se o seletor não aceitar um modo novo, a Cacheta
   vira uma opção do painel do Truco ("Modo: Truco / Cacheta"). Isso é pior, mas mantém o resto.
4. **Os espectadores do Truco e a câmera deles.**
