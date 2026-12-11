# Spike da mesa (Tarefa 2), 2026-12-10

## Resultado: candidato A aprovado (mesa do tutorial do Truco)

- **Entrar na mesa:** `FindFirstOf("CapoteGameInstance"):StartTrucoTutorialMatch(0)` (0 = Paulista).
  - O mapa vira `/Game/0_Game/Maps/Bar/L_Bar.L_Bar`, com o GameMode `BP_TrucoGameMode_Tutorial_C`.
  - `GetSeatCount()` dá 4 e `IsTutorialMode()` dá true.
- **O tutorial congela sozinho:** ele abre um aviso ("Truco é sempre jogado em número par…") e espera "Próximo (E)".
  - O subsistema `TrucoTutorialSubsystem` tem `IsGameplayFrozen()`, `AcknowledgePopup()` e `SkipTutorial()`.
  - Em 20 s sem ação, nenhuma das 40 `CapoteTrucoCard` se moveu.
  - **Risco:** apertar E durante a Cacheta avança o tutorial escondido. Verificar na Tarefa 11.
- **Esconder o Truco:**
  - as 40 `CapoteTrucoCard`: `SetActorHiddenInGame(true)`;
  - `CapoteRiveTrucoHud` e `CapoteRiveTrucoHudShell`: `SetVisibility(1)` (Collapsed);
  - o ator `BP_TutorialWidget_C` (balão `W_TutorialPopup_C`): `SetActorHiddenInGame(true)`;
  - os `CapoteRiveSeatTagComponent` (etiquetas "PARCEIRO / BETE / BOT"): `SetVisibility(false, true)`.
  - A etiqueta é um Rive (`CapoteRiveSeatTagWidget.Input` é um URiveViewModel) e pode servir de HUD de vidas na Tarefa 9.
  - Os widgets que ficam no viewport são `CapoteRiveEmoteWheel`, `CapoteRivePause` e `CapoteRiveReportScreen`. O menu de pausa continua lá.
- **Assentos** (`gm:GetControllerForSeat(i).Pawn`, `BP_TrucoCharacter_C`, mesh `CharacterMesh0`, nome em `Pawn.PlayerState:GetPlayerName()`):

  | assento do jogo | Cacheta | nome | posição | lado na tela |
  |---|---|---|---|---|
  | 0 | 1 (humano) | Alvesz (o jogador) | (428, 214, 137) Y101 | — |
  | 1 | 2 | Antenor | (493, 306, 137) Y−170 | esquerda |
  | 2 | 3 | Bete | (401, 371, 137) Y−79 | em frente |
  | 3 | 4 | Menor | (336, 279, 137) Y10 | direita |

  A ordem 0→1→2→3 é: você, esquerda, frente, direita.
- **Âncoras do `BP_TrucoDeck_C`:**
  - `TableCenter` fica em (394.8, 294.0, 118.5), que é a superfície da mesa.
  - `StackAnchor`, `DiscardAnchor` e `ViraAnchor` ficam a menos de 6 cm do centro; não servem para separar monte e lixo.
  - `Seat0..3Anchor` e os `CameraSlot` não batem com os personagens desta mesa; foram ignorados.
- **Socket do leque do Truco:** `HandFanConfig.SocketName` = `card_socket_l`.

## Câmera

- A câmera do personagem se mexe sozinha (olha em volta), o que é ruim para uma mão na frente da câmera.
- **Solução testada:** spawnar `/Script/Engine.CameraActor` e chamar `pc:SetViewTargetWithBlend(cam, 0.5, 0, 0, false)`.
- **Cuidado:** `SpawnActor` embaralhou a rotação passada (veio com Roll 33°). É preciso chamar `K2_SetActorLocationAndRotation` logo depois de criar.
- **Posição que ficou boa:** socket `head` + 12 cm na direção do centro + 14 cm de altura, olhando para `TableCenter` (Pitch ≈ −31°).

## Cartas

- A classe nativa `/Script/Capote.CapoteBetejackCardActor` nasce sem mesh.
  - Use o Blueprint `/Game/0_Game/Betejack/Actors/BP_CardBeteJack.BP_CardBeteJack_C`: Plane com escala (0.183, 0.267, 0.183), ou seja 18 × 27 cm, e material `MI_Card_Atlas_BeteJack`.
- `ApplyCardData` não muda a face desta carta.
  - **A face é o Custom Primitive Data 0** (`CardMesh:SetCustomPrimitiveDataFloat(0, índice)`), num atlas de 4 colunas × 13 linhas.
  - **Índice:** `(rank − 1) * 4 + coluna`, com coluna ♦ = 0, ♠ = 1, ♥ = 2 e ♣ = 3.
  - Conferido: 0 = A♦, 2 = A♥, 3 = A♣, 5 = 2♠, 51 = K♣.
- **Lados do Plane (corrigido na Tarefa 8):** na rotação identidade a carta mostra a **face** para +Z, com o topo da face no +Y local; o comprimento da carta fica no eixo Y local.
  - Deitada na mesa com o topo longe de você: `Yaw = direção da visão + 90`, `Roll = 0` (face para cima). O verso sai virando 180° no eixo Y (`{Pitch = 0, Yaw = 180, Roll = 180}` composto antes).
  - A raiz do ator é o próprio mesh, com escala (0.183, 0.267, 0.183): `SetActorScale3D` precisa multiplicar essa escala.
  - `PlayMoveAnimation` só move a posição (não gira); o mod usa a própria interpolação (`LoopAsync` + `VLerp`/`RLerp`).
- **Colisão:** o `CardMesh` do Blueprint é QueryOnly, mas o canal Visibility está em Overlap. A Tarefa 9 precisa de `SetCollisionResponseToChannel(0, 2)`.
- `LoadAsset` devolve mais de um valor: guarde em uma variável antes de passar adiante.

## Volta ao menu

- `FindFirstOf("CapoteGameInstance"):OpenDefaultMainMenuWithTravelLoadingScreen()` devolve true e leva a `MenuSet_Street`.
- O CachetaMenu continua funcionando: o bloco aparece com `dominoHidden` = 0.
- `TrucoTutorial_IsCompleted(0)` continuou false depois do teste.

## Leque (Tarefa 8)

- O leque do Armário (`ACapoteRiveCharacterProof.PreviewCards`, 9 componentes) só é posicionado pelo C++ com a aba Baralho aberta.
  - `fe:SetScreen(2)` abre o Armário. `fe:SetTab(n)` abre as Configurações, não a aba do Armário.
  - Somar `clicks` em `Armario_C.tab4` (BARALHO) não troca a aba.
- Por isso `fan_data.lua` é gerado por cálculo (arco de raio 40 cm, 6° entre cartas).
- Os bots não usam o socket `card_socket_l` com a rotação dele: `host` monta `seats[i].hand` no socket, virado para o centro da mesa, e as cartas ficam com escala 0,6.

## Threads (Tarefa 10)

- `LoopAsync`, `ExecuteWithDelay` e os callbacks de `RegisterKeyBind` rodam Lua numa thread do UE4SS.
  Com a game thread rodando Lua no mesmo estado ao mesmo tempo (animações, distribuição), o registro
  do Lua se corrompe (`[Lua::Registry::get_function_ref] Ref was not function`, sem traceback) e o
  jogo cai (dump em `ue4ss/crash_*.dmp`) ou fecha sozinho.
- Esta build tem laços da própria game thread: `LoopInGameThreadAfterFrames(n, fn)`,
  `LoopInGameThreadWithDelay(ms, fn)`, `ExecuteInGameThreadAfterFrames`, `ExecuteInGameThreadWithDelay`,
  `CancelDelayedAction(h)`, `IsValidDelayedActionHandle(h)`. O valor devolvido por `fn` não para o
  laço; só `CancelDelayedAction` para.
- O mod usa um único `LoopInGameThreadAfterFrames(1, ...)` (`cacheta.ue.clock`) para esperas,
  animações e leitura de teclas (`IsInputKeyDown`/`WasInputKeyJustPressed` do PlayerController).
- `os.clock()` no Windows (MSVC) mede tempo real desde o início do processo.

## Entrada, pausa e tutorial (Tarefa 11)

- Mouse: no modo de entrada Game, o primeiro clique faz o viewport capturar o mouse e o
  `GetMousePosition` para de acompanhar o cursor. Na partida: `WidgetBlueprintLibrary:SetInputMode_GameAndUIEx(pc, nil, 0, false, false)`.
- O ConsoleEnabler do UE4SS põe o F10 em `InputSettings.ConsoleKeys` (Tab, Caret, Tilde, F10): o
  console come o F10. Na partida a Cacheta tira o F10 dessa lista e devolve ao parar.
- Menu de pausa: `CapoteRivePause` (no GameInstance) fica sempre visível; aberto = `Board` visível.
  `IsGamePaused` continua falso, então a Cacheta segura as esperas e ignora cliques sozinha.
- Esc → SAIR DO TUTORIAL → SAIR leva ao menu; o vigia do mod percebe a mesa sumir e para a partida.
- E avança o tutorial escondido (balões `BP_TutorialWidget_C` novos e a dica `W_Tutorial_C`); depois
  de 25 toques o tutorial continua congelado e sem cartas do Truco. O vigia esconde tudo a cada 0,5 s.
