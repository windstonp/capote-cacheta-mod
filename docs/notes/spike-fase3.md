# Investigação da fase 3 (online em salas)

Plano: `docs/superpowers/plans/2026-12-12-cacheta-online.md`, Tarefas 1 e 2. Datas em 2026-12-12.

## Tarefa 1: com um PC

Achados lidos pelo console numa sala do usuário (código CBAN6, Truco Paulista, organizada por ele), sem clicar em
nada. As saídas brutas ficaram no scratchpad da sessão (`f3/out/room_vm.txt`, `room_rules_vals.txt`).

### Q1. A sala

- **O mapa:** a sala ("bar") é o mundo `/Game/0_Game/Maps/MenuSet/MenuSet_Street`.
- **O game state** é `BP_CSX_GameState_C`, subclasse de `CapoteLobbyGameState`.
  - `SelectedGameModeTag = Game.Mode.Truco`.
  - `SelectedVariantId = Bar_Sunset`: o mapa da partida, com a hora do dia.
- **O anfitrião:**
  - É o servidor, porque o `GameModeBase` existe no PC dele.
  - `LobbyHostPlayerState` é o anfitrião. O jogo o chama de "organizador": "organizado por você", "VOCÊ ORGANIZA",
    `organizerChip`.
  - Leitura: "organizações" do pedido = o organizador da sala.
- **A tela da sala:**
  - É `UCapoteRiveRoom` (`CapoteRiveRoomSubsystem.Room`), criada uma vez por jogador local e reaproveitada.
  - Mostra "CÓDIGO DO BAR · CBAN6" com COPIAR (`VM.copy*`) e "1/4 na mesa".
  - Botões: SAIR, CONVIDAR, ARMÁRIO, PRONTO e COMEÇAR (`VM.Start`).
- **Falta ver:**
  - a criação da sala: as telas e onde o nome é gravado;
  - `RoomService.bEnabled = false` (Q9: o serviço dedicado está desligado).

### Q2. O seletor de modos da sala

- **Onde fica:** dentro do painel CUSTOMIZAR (`RulesVM`), com um VM por modo:
  - `mTruco`, `mCapote`, `mSinuca`, `mBetejack` (21 da Bete, "Solo · vença a banca");
  - `mDomino` ("DOMINÓ", "1 x 1, 1 x 1 x 1 ou 2 x 2"), escondido por `RulesVM.dominoHidden = 1`.
- **Campos de cada modo:** `Name`, `line`, `photo`, `State`, `clicks`, `focused`, `Hovered`, `Shake`,
  `artHidden` e `readOnly`.
- **Trocar de modo** pede confirmação: `askTitle` "TROCAR PARA SINUCA?", `askLine`, `go` e `keep`, além do
  `footnote`.
- **Conclusão:** o mesmo truque do menu offline serve. O espaço do Dominó vira a Cacheta: o mod zera
  `dominoHidden`, troca `Name`/`line`/`photo` e trata os cliques em `mDomino.clicks`. Por baixo, a sala continua
  no Truco.

### Q3. O painel de regras

- **As linhas** são `r0`…`r8` (a 3ª se chama `R2`). Cada uma tem:
  - `Label`, `Value`, `Hidden`, `On`, `Kind`, `State`, `readOnly`, `Changed`, `pop`;
  - um seletor `sel` (`Value`, `prevClicks`, `nextClicks`) e um botão `tog` (`On`, `onLabel`, `offLabel`).
- **No Truco Paulista:**

  | Linha | Configuração | Valor |
  |---|---|---|
  | `r0` | Variantes | Truco Paulista |
  | `r1` | Modo torneio | NÃO |
  | `R2` | Baralho Limpo | NÃO |
  | `r3` | Permitir espectadores | toggle |
  | `r4` | Espectadores podem ver cartas | toggle |
  | `r5` | Máximo de jogadores | 4 |
  | `r6` | Tempo limite para jogar | 30 s |
  | `r7` | Tempo limite de resposta do Truco | 30 s |
  | `r8` | escondida | — |

- **Para os convidados:** `Banner` "Só o dono do bar pode customizar" e `readOnly`.
- **Onde ficam os valores:**
  - no game state: `TrucoLobbyConfig` (`Variant`, `SlotsPerTeam = 2`, `bAllowSpectators`,
    `bAutoAssignUnslottedPlayersOnStart`, `TeamDisplayNames`) e `TrucoLobbySlots` (4);
  - no `CapoteMatchConfigSubsystem` (`SetTurnTimes`, `SetPlayerCount`, `IsSpectatorCardPrivacyEnabled`).
- **Cuidado:** não chamar `CapoteMatchConfigSubsystem:GetConfig()` (veja "Queda do jogo", abaixo). Leia os
  campos pelo game state ou por funções simples.

### Q4. Os lugares (`PlacesVM`)

- **Os lugares:**
  - `c0`: BAR no fim de tarde (`Bar_Sunset`, o atual);
  - `C1`: BAR de noite;
  - `C2`: PRAIA de dia;
  - `c3`: PRAIA de noite;
  - `e0`: BAR da Copa (EVENTO, escondido);
  - `rnd`: ALEATÓRIO.
- **Campos de cada lugar:** `Name`, `Detail`, `Hidden`, `Locked`, `Selected`, `Current` e `clicks`. Os grupos são
  `groupBar` e `groupBeach`.
- **Falta ver:** os `VariantId` de cada lugar e quais têm a mesa do Truco.

## Q10/Q11 — o que o dump já diz (falta confirmar no jogo)

Do `UHTHeaderDump/SteamCorePro/Public`:

- `USteamProNetworking::GetSteamNetworking()` é estático (chamar no objeto padrão
  `/Script/SteamCorePro.Default__SteamProNetworking`).
- `bool SendP2PPacket(FSteamID SteamIDRemote, TArray<uint8> Data, ESteamP2PSend P2PSendType, int32 Channel)`.
- `bool IsP2PPacketAvailable(int32& MessageSize, int32 Channel)`.
- `bool ReadP2PPacket(TArray<uint8>& Data, FSteamID& OutSteamIdRemote, int32 MessageSize, int32 Channel)`.
- `bool AcceptP2PSessionWithUser(FSteamID SteamIDRemote)`; o delegate `OnP2PSessionRequestDelegate` recebe
  `FP2PSessionRequest { FSteamID SteamIDRemote }`.
- `ESteamP2PSend`: Unreliable 0, UnreliableNoDelay 1, **Reliable 2**, ReliableWithBuffering 3.
- Conversões em `USteamUtilities` (biblioteca): `FSteamID MakeSteamID(const FString&)` e
  `FString BreakSteamID(FSteamID)`. O próprio id: `USteamProUser::GetSteamID()` (estático).
- **Risco:** `FSteamID` não tem propriedades refletidas (8 bytes opacos). Se o UE4SS converter o retorno em tabela
  Lua, ele chega vazio e volta como SteamID 0. Primeiro teste no jogo: `BreakSteamID(MakeSteamID(eu)) == eu`, e
  o mesmo passando o valor de `GetSteamID()` direto, sem guardar em variável.

## Queda do jogo em 12/12, 01:26 (script meu)

O jogo caiu com "Abort signal received" (dump `ue4ss/crash_2026_12_12_01_26_06.4075070.dmp`, pilha só em
`ntdll`), logo depois de um script do console que chamava `CapoteMatchConfigSubsystem:GetConfig()` (struct
grande, com TArray e tags) e lia `PlayerState.UniqueId:ToString()` (`FUniqueNetIdRepl`) dentro de `pcall`.
Um dos dois aborta o processo, e `pcall` não segura isso. **Não chamar nenhum dos dois.** O SteamID de um
PlayerState (Q11) tem de vir por outro caminho.

## Q10 (um PC): o P2P do SteamCorePro não serve pelo Lua; o canal é o da própria sala

- `USteamProUser.GetSteamID()` chega ao Lua como **tabela vazia** (o `FSteamID` não tem propriedades
  refletidas), e `BreakSteamID(GetSteamID())` devolve `"0"`. Todas as funções de P2P e de amigos do SteamCorePro
  recebem `FSteamID`, então nenhuma serve pelo UE4SS.
- **O canal que funciona** é a conexão da própria sala (o anfitrião é o servidor), com duas chamadas de rede do
  motor que já existem:
  - **Convidado → anfitrião:** `PlayerController:ServerExecRPC(FString)`. No Shipping a função não faz nada no
    servidor (testado: com um texto que não é comando, nenhum `ClientMessage` volta), e um gancho
    (`RegisterHook("/Script/Engine.PlayerController:ServerExecRPC")`) lê o texto. Quem mandou é o
    `PlayerController` do gancho (`ctx:get()`), e dele o `PlayerState`.
  - **Anfitrião → convidado:** `PlayerController:ClientMessage(FString, FName, float)` no controller daquele
    convidado. Só esse convidado recebe. No destino, a função só escreve no histórico do console; nada aparece na
    tela (captura conferida). O gancho no `ClientMessage` lê o texto e o `FName` (`"Cacheta"`) intactos, inclusive
    `+/=`.
- **Identidade:** `PlayerState.PlayerId` (inteiro replicado), sem SteamID.
- **Falta (Tarefa 2):** confirmar entre dois PCs, e o tamanho máximo de uma mensagem.

## Sessão de 12/12 à tarde (jogo reiniciado, usuário fora; autorizou operar o jogo)

### Q1. Criar bar (SALAS → CRIAR BAR)

- **Navegação pelo console:**
  - `CapoteRiveFrontend:SetScreen(4)` abre SALAS. As outras telas são 0 menu, 1 configurações, 2 armário e
    3 novidades. `SetTab` é das abas das configurações.
  - `RoomsVM.emptyCreate.clicks` abre a aba CRIAR BAR (`rooms_tab = 1`).
  - `RoomsVM.Create.clicks` é o botão de enviar o formulário.
- **O formulário:**
  - **Cartão de prévia** (`RoomsVM.Preview`: Name, Host, Mode, Variant, Players).
  - **Nome do bar** (`cName`): é digitado. `cName.actionClicks` é o SORTEAR, que dá nomes como
    "Bar da Dona Cida". O valor fica no rascunho nativo (`rooms_bar_name` no `ValidationState`).
    `SetDraftValue` não aceita nome nem senha.
  - **Privacidade** (`cPrivacy`, com `nextClicks` e `prevClicks`): Público ou Só para amigos.
  - **Bar com senha** (`cPassword`, só por clique na tela) abre o campo Senha (`cPass`), que é digitado.
  - **Bots na partida** (`cBots`): Nenhum, 1, 2 ou "Completar a mesa".
  - **REGRAS:**
    - Modo de Jogo (`cModeDrop` com a lista `cList`): Truco, Capote e Sinuca, com **`o3`…`o7` escondidos**.
    - Variantes (`cVariantDrop`).
    - As linhas `s0`…`s8`, com o mesmo formato das linhas do painel da sala.
  - O rascunho das regras está em `rooms_form_rules`, no formato do catálogo:
    `Truco.Variant=GameplayTag:Capote.Truco.Variant.Paulista; …; Truco.PlayerCount=Integer:4;
    Shared.TurnSeconds=Float:30; …`.
- **Não há escolha de lugar** na criação: o lugar é trocado depois, na sala (`PlacesVM`).

### Q9 → decisivo: sala dedicada × sala local

- **Com os servidores de sala no ar** (`room_servers = 'available'`), CRIAR BAR cria a sala num **servidor
  dedicado**.
  - O diário mostra `[Rooms] dedicated browse` e `arrived at MenuSet_Street (client)`.
  - O organizador é só um cliente: não tem game mode e não tem autoridade (`Role` 2, `RemoteRole` 3). O lobby
    responde "Only the server can change lobby ready state".
  - Tem código (sala 758E6, criada para o teste com Só para amigos e senha, e fechada em seguida).
- **Nesse caso o mod não tem como:**
  - parar o Truco, que roda no servidor oficial;
  - passar mensagens entre os mods, porque `ServerExecRPC` iria para o servidor sem o mod.
- **A sala local existe:**
  - `CapoteGameInstance:BuildDefaultLobbyTravelURL(Truco, true)` dá
    `MenuSet_Street?game=…/BP_Lobby.BP_Lobby_C?CapoteMode=Game.Mode.Lobby?SelectedCapoteMode=Game.Mode.Truco?Variant=Bar_Sunset?listen`.
  - `CapoteGameInstance:OpenDefaultLobbyWithTravelLoadingScreen(Truco, true)` abre a sala com o PC como servidor:
    `arrived at MenuSet_Street (host)`, game mode `BP_Lobby_C`, autoridade.
  - A senha vai com `Default__CapoteListenLobbyAccessSubsystem:SetHostedLobbyPassword(pc, senha)`.
  - A tela é a mesma sala, com "organizado por você" e a etiqueta **"não conta XP nem histórico"**, e **sem código
    do bar**. A entrada é por CONVIDAR.
  - A sala CBAN6 da madrugada era desse tipo, porque tinha game mode no PC do anfitrião, mas tinha código. Deve
    ser o caminho `ListenFallbackChannels` do serviço de salas (dev, beta e live), usado quando o dedicado não
    está disponível. A investigar.
- `Default__CapoteRoomServiceSettings`: `bEnabled = false`, `EnabledChannels` e `ListenFallbackChannels` =
  dev, beta e live, região sa-east-1, `CreateTimeoutSeconds = 120`.

### Q4. Os lugares

`CapoteEnvironmentInfo` (`Variants` e `GameModeBindings`):

| Ambiente | Lugares | Escondidos | Modos |
|---|---|---|---|
| `EI_Bar` (padrão `Bar_Sunset`) | `Bar_Sunset`, `Bar_Night` | `Bar_Copa`, `Bar_Carnaval`, `Bar_Halloween`, `Bar_Xmas` | Capote, Truco, Lobby, MainMenu, Pool, Domino |
| `EI_Beach` (padrão `Beach_Day`) | `Beach_Day`, `Beach_Night` | — | Capote, Truco, Lobby, Domino, Pool |

Todos os lugares têm a mesa do Truco.

### Q5. A lista da sala e o COMEÇAR

- **Cada participante** é `VM.Lineup.sN` (`Name`, `Tag`, `Status`, `StatusTag.Status` = "PRONTO"/"NÃO PRONTO",
  `bot`, `organizer`, `you`, `Chip.*`). O "sem o mod" cabe no `StatusTag.Status`.
- **COMEÇAR** é `VM.Start` (`Disabled`, `badge` "0/1"). Ele só liga com todos prontos.
  - Na sala local, o anfitrião (servidor) muda o pronto de qualquer um com
    `CapoteLobbyGameState:SetTrucoLobbyPlayerReady(ps, bool, erro)` e `SetLobbyPlayerReady`.
  - Manter quem bloqueia "não pronto" segura o COMEÇAR (testado comigo: 0/1 desligado, pronto liga).
- **Os cliques nos botões da sala** não funcionam pelo contador `clicks` do VM (testado no SAIR). A sala trata o
  ponteiro no C++. As ações do mod vão pelas funções:
  - entrar no time: `RequestTrucoLobbyAssignToTeam(ps, time, erro)`;
  - bot: `PlayerController:ServerRequestTrucoLobbyAddBot(time)`;
  - começar: `ServerRequestStartMatch()` ou um clique na tela.
- O SAIR pede confirmação ("SAIR MESMO?") por uns segundos.

### Q2/Q3 em tempo de execução (sala local, eu organizando)

- **O seletor (CUSTOMIZAR → MODOS):**
  - Com `RulesVM.dominoHidden = 0`, o espaço `mDomino` aparece. `Name` "CACHETA", `line` "2 ou 4 jogadores" e
    `photo` (`SetImageValue`; a sala só tem `ModePhotos[0] = T_ModeRest_Truco`) com `artHidden = 1` fazem dele
    um cartão como os outros.
  - `State` é enum: `current`, `idle` ou `locked`.
  - **Clique real no cartão:** `mDomino.clicks` sobe (0 → 1) e o jogo não faz nada (nem troca, nem pergunta).
    O mod marca `mDomino.State = current` e `mTruco.State = idle`, e o visto passa para a CACHETA e fica.
- **As linhas do painel (`RulesVM.rN`) e do cartão da sala (`VM.lN`, `modeTitle`, `modeDetail`):**
  - `Hidden = 1` esconde a linha e o resto se ajusta (testado com `r1`, `R2`, `r7`, `l1` e `l2`).
  - O texto visível do seletor é `sel.Value`, não `Value`.
  - **O jogo reescreve** `modeDetail` ("2 x 2") e `r0.sel.Value` quando um valor muda. `modeTitle` e `Hidden`
    ficaram. O mod tem que comparar e regravar a cada quadro, como o menu da fase 2.
- **Mudar valores pelo VM:**
  - Os seletores respondem a `sel.nextClicks` e `sel.prevClicks`, ao contrário dos botões da sala.
    - Máximo de jogadores: 4 → 6, com 6 lugares e 3 por time, e de volta a 4 com os mesmos lugares.
    - Tempo para jogar: 15/30/45/60, sem dar a volta nas pontas.
  - Os botões liga/desliga respondem a `tog.On`: `r3` mudou `TrucoLobbyConfig.bAllowSpectators`.
  - O `RulesVM` fica com valores velhos (de outra sala) até o painel abrir. A Cacheta é escolhida com o painel
    aberto, então o mod lê depois disso.
- **Ler os valores no anfitrião, sem `GetConfig()`:**
  - A partir de `CapoteMatchConfigSubsystem.CurrentConfig`, lido no lugar (funcionou):
    - `PlayerCount` (4);
    - `PresetConfig.SecondsToPlay` (30);
    - `LobbySettings.bAllowSpectators`;
    - `SelectedVariantTag`.
  - `IsSpectatorCardPrivacyEnabled()` ficou `true` com o botão ligado e desligado. O "veem as cartas" se lê em
    `RulesVM.r4.tog.On`.
- **Convidado:** a sala não tem `CapoteRiveFrontend` (o `ValidationState` não existe ali). O convidado recebe as
  regras do anfitrião pelo `welcome`.

### Q6. PARADA: dá para parar o Truco nativo no anfitrião

- **Partida a partir da sala local:**
  - Com 3 bots (`PlayerController:ServerRequestTrucoLobbyAddBot(time)`) e eu pronto, o COMEÇAR liga, e o clique
    real leva ao mundo `/Game/0_Game/Maps/Bar/L_Bar`.
  - Game mode `BP_TrucoGameMode_C` e estado `BP_TrucoGameState_C`.
  - Deck `BP_TrucoDeck_C_1` e 40 `CapoteTrucoCard`.
  - `ServerRequestStartMatch()` pelo console não começa a partida.
- **Lugares:** `gm.SeatStates` (`SeatIndex`, `TeamIndex`, `DisplayName`, `bIsBot`) e
  `gm:GetControllerForSeat(i)` → controle → `PlayerState`.
  - 0 = eu (`BP_TrucoPlayerController_C`, PlayerId 258).
  - 1 a 3 = bots (`BP_TrucoAIController_C`, PlayerId −1000…).
- **Como parar:**
  - No primeiro quadro em que o game mode novo existe (ainda na fase 0, sem cartas distribuídas), pôr
    **na instância** `bAutoStartFirstHand`, `bAutoAdvanceHands` e `bEnableTurnTimerForHumans` = false.
  - Resultado: fase 0, vez −1, sem relógio e sem mão por mais de 6 minutos, com a sala de pé.
  - Testado com um laço de 50 ms. O relógio do mod roda a cada quadro.
- **O que não serve:**
  - **O CDO** (`Default__BP_TrucoGameMode_C`): ele volta a `true` na viagem, porque a classe é recarregada, e a
    mão começou.
  - **`RegisterLoadMapPostHook`:** não dispara, porque a viagem da sala para a mesa não passa por ele.
  - **Desligar o relógio no meio da vez:** não para a contagem em curso. Só as vezes seguintes ficam sem relógio.
- **Fim da partida:**
  - `gm:EndMatch(time)` mostra a tela oficial: "FIM DA PARTIDA · VITÓRIA!", o placar "Na mesa" e os botões
    VOLTAR AO MENU e VOLTAR À SALA.
  - Não volta sozinha (esperei 45 s, apesar de `MatchEndReturnToLobbyDelaySeconds = 8`).
  - VOLTAR À SALA (clique real) volta ao lobby com os mesmos lugares e times. O pronto do anfitrião cai.
  - "SAIR DA PARTIDA" (pausa) não foi testado.
- **Expulsão por inatividade:** o `CapoteIdleSubsystem` não expõe nada, e `ClientIdleWarning` existe no
  controle. Na mesa parada ninguém foi expulso em 6 minutos. Conferir no teste com dois PCs.

### Q7. O relógio de vez

- O `WB_TurnTimer` do `WBP_MainHUD` não aparece no Truco. O "SUA VEZ 20" da mesa é do HUD Rive do Truco
  (`VM.Timer.Seconds`/`Progress`), que a Cacheta esconde.
- **Um `WBP_TurnTimer_C` próprio** (`/Game/0_Game/Shared/UI/HUD/WBP_TurnTimer`, criado com
  `WidgetBlueprintLibrary:Create` e `AddToViewport(30)`) funciona:
  - `ShowTimer(25, "Sua vez")` mostra a faixa no topo com o círculo;
  - `UpdateTimer(7)` troca o número;
  - `HideTimer()` some com animação (`IsVisible` continua true).
- O widget não conta sozinho: o mod chama `UpdateTimer` a cada segundo.
- Mudar âncora, posição e tamanho tirou o widget da tela. Fica o layout padrão.

### Q8. A face escondida

- **Índices fora de 0–51 não servem:** `SetCustomPrimitiveDataFloat(0, índice)` com 52, 60 e −1 dá a volta no
  atlas e mostra cartas de verdade (J♣, K♣, A♦).
- **O que serve:** o material `MI_Card_Atlas_BeteJack` (pai `M_Card`) tem `UseAtlas`, `Atlas Texture`
  (`Atlas_Betejack_2`) e `Back Texture` (`T_cardBack_Blue_02`).
  - Com `CreateDynamicMaterialInstance(0)`, `UseAtlas = 0` e `Atlas Texture = T_cardBack_Blue_02`, a carta
    mostra o verso dos dois lados.
  - Com o atlas ligado, aparece só um pedaço do verso.
- **Revelar:** volta `UseAtlas = 1`, a textura do atlas e o índice.

### Q9: forçar o CRIAR BAR para a sala local

- `IsDedicatedRoomCreationAvailable(world)` dava `true` mesmo com `RoomServiceSettings.bEnabled = false`.
- Esvaziando `Default__CapoteRoomServiceSettings.EnabledChannels` (só na memória), ela passou a `false`. O
  CRIAR BAR deve então ir pelo caminho local (`ListenFallbackChannels`), com código, como a CBAN6.
- **Não confirmado:** o jogo foi fechado antes do teste ("Bar do Bigode", Só para amigos e senha, nunca
  criado). Se não der código, fica o lobby local (`OpenDefaultLobbyWithTravelLoadingScreen`), entrando por
  CONVIDAR.

### Q9 confirmada e a Cacheta no formulário (13/12, noite)

- **Confirmado:** com `EnabledChannels` vazio (só na memória), o CRIAR BAR cria a sala no PC de quem cria, com
  código (X55F6 e PATM9), "organizado por você" e "não conta XP nem histórico".
- **Decisão do usuário:** a Cacheta entra no "Modo de Jogo" do formulário, e só com ela os canais ficam vazios.
  As salas de Truco seguem no servidor do jogo.
- **O formulário por dentro:**
  - `cList` é a lista de todas as caixas. O jogo a enche ao abrir cada uma. Na do modo: `o0` Truco, `o1` Capote,
    `o2` Sinuca, e `o3`…`o7` escondidos.
  - Um clique numa opção muda `pickedSlot` e sobe `pickClicks`. Clicar em `o3` (mostrado pelo mod) só fecha a
    lista: `rooms_form_mode` continua `Game.Mode.Truco`.
  - Abrir a caixa (`cModeDrop.clicks` + 1) e escolher pelo console (`pickedSlot` e `pickClicks` + 1) troca o modo
    de verdade, nos dois sentidos.
  - As linhas: `s0` torneio, `s1` baralho limpo, `s2` espectadores, `s3` ver cartas, `s4` jogadores, `s5` tempo
    de jogada e `s6` resposta do Truco.
  - `fe.Rooms:IsVisible()` só é verdade na SALAS. `RoomsVM.TabIndex` continua 1 no menu, e `SetScreen(4)` volta
    para a lista.
- **Os canais voltam:** `EnabledChannels[i] = "dev"` (e assim por diante) aumenta o array, e
  `IsDedicatedRoomCreationAvailable` volta a dar `true`.

### Incidente: clique e teclas fora do jogo (13/12, ~01:3x)

- **O que aconteceu:**
  - O jogo tinha sido fechado às 21:10 de 12/12, por um pedido normal de saída ("exit requested (quit)" no
    `CapoteDiag.log`). Não houve dump.
  - Ao retomar, o `tools/input.ps1` não achou o processo e mesmo assim mandou um clique na posição (1011, 808)
    da tela e 8 teclas (a senha de teste, letras minúsculas e dígitos, sem Enter) para a janela em foco.
- **Correção:** o `input.ps1` agora recusa toda ação além de `idle` sem a janela do jogo, e cancela se o jogo não
  ficar em primeiro plano.

## A mão do convidado abaixava sozinha (2026-12-15, dois PCs)

- Sintoma: no PC do convidado, o Espaço levantava a mão e ela descia sozinha uns segundos depois.
- 1ª causa (3.0.1): a mesa do anfitrião levantava e abaixava a mão de todo lugar que não era o dele, como faz
  com os bots, e o anfitrião é o servidor. Agora só a dos bots (`seatsChanged` diz `bot`). Não bastou.
- Sonda (`ue/lookprobe.lua`, com `CachetaDev : 1`): o evento da mão no convidado chama `Set Looking At Cards`,
  flags `0x0C2000C0` = RPC confiável "executar no servidor". O servidor grava `lookingAtCards` (replicada, com
  `OnRep_lookingAtCards`). Cerca de **1,07 s** depois de cada `true` vindo do convidado, o servidor executa um
  `Set Looking At Cards(false)` que ninguém pediu (nem o mod, nem o evento da mão do convidado), e o `false`
  replica. A origem (o jogo no convidado ou no servidor) não ficou clara: a medida bate com as duas.
- O gancho do UE4SS em `Set Looking At Cards` roda **depois** do corpo (o `OnRep` chamado de dentro aparece antes).
- **Correção (3.0.3, `ue/handguard.lua`):** o convidado avisa o anfitrião onde quer a mão (`{ t = "look", on }`);
  no anfitrião, um `Set Looking At Cards(false)` numa mão que a pessoa quer levantada é desfeito no mesmo quadro
  (antes de a rede mandar o valor). Uma mão que sobe nunca é segurada; o aviso de abaixar abaixa.
- `ShowCardArrows` é RPC "executar no cliente dono" (`0x0D000040`): as setas do convidado podem piscar quando o
  jogo abaixa e a mesa levanta de volta.
