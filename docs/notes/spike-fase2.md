# Investigação da fase 2: as peças nativas

Data: 2026-12-11. Jogo 2.0.4, PID 35704. Scripts em `tools/spike2/`, capturas em `tools/shots/f2_q*`.
Resultado: `Scripts/cacheta/ue/gamerefs.lua`.

**Atenção (incidente):** apertar JOGAR no Truco abre a fila ONLINE. Numa tentativa de ver o Truco nativo, a fila achou
um jogador real; saí em segundos (`CapoteQuickPlaySubsystem:CancelSearch/LeaveParty` e volta ao menu). Para ver o
Truco nativo offline: `FindFirstOf("CapoteGameInstance"):StartTrucoTutorialMatch(0)` pelo console. Nunca JOGAR em
outro modo durante testes.

## Q1. Câmera do assento

- `pc:ClientSetViewTargetToSeatCamera(0)` põe a vista no `Seat0CameraSlot` do deck, a 4 m do centro e acima do
  teto (`f2_q1_seat`): não é a vista do assento.
- O Truco usa a câmera do próprio personagem: `FollowCamera` num `CameraBoom` preso a `headSocket`, girada pela
  `ControlRotation` (o mouse olha em volta, `IA_Look`). `SetViewTargetWithBlend(pc.Pawn)` mostra a vista do Truco
  (`f2_q1_pawn`). O tutorial nativo olha a mesa com pitch ≈ -47.
- **Decisão:** `camera = "pawn"`, `cameraPitch = -40`. (O plano só previa `seatCamera` ou `cameraSlot`.)

## Q2. Olhar a mão (Espaço)

- Os ganchos em `RouteLookAtCardsInput` e afins só disparam chamados pelo console: a entrada do Truco é ligada em C++.
- Na mesa da Cacheta (tutorial congelado no 1º aviso, sem cartas do Truco) o Espaço real não faz nada.
- No tutorial nativo (passo 10, com 3 cartas), o Espaço alterna `IsTrucoLookingAtHand`: a mão sobe com as cartas e
  aparecem as setas A/D (`f2_q2_tutseq_sheet`, quadro 10).
- `pawn:BP_OnTrucoLookingAtHandChanged(true/false)` (e `"Set Looking At Cards"`) levanta e abaixa a mão, com as setas
  (`f2_q2_cmp_sheet`). O `ABP_Core` anima pela variável `lookingAtCards` do `BP_CardCharacter`.
- **Decisão:** `look = "event"`.

## Q3. Leque e escala

- `HandFanConfig`: socket `card_socket_l`; MultiCardForwardOffset 6; SingleCardForwardOffset 4,7;
  PostFanSubtractOffset (0,-5,0); FanTransformScale (1,2; 1; 2); PerCardZOffset 0,1; FanAngleMultiplier 18;
  FanAngleStartIndexOffset 2; SingleCardYaw 90; RotationOffset (0,-90,0); MoveDuration 0,35.
- As 3 cartas do Truco ficam presas ao mesh do personagem em `card_socket_l`, com estes transforms relativos
  (slot 0 à esquerda): (-4,232; -0,825; -0,1) yaw -36; (-1,126; -2,111; 0) yaw -9; (2,225; -1,848; 0,1) yaw 18.
- Fórmula que reproduz as 3 exatamente, com θ o yaw da carta e R = MultiCardForwardOffset × FanTransformScale.X = 7,2:
  `loc = (R·sin θ, −R·cos θ − PostFanSubtractOffset.Y, k·PerCardZOffset)` e `rot = (0, θ, 0)`, com
  `k = i − (n−1)/2` e `θ = −9 + k·27`. Para n cartas, o passo é `min(27, maxSpread/(n−1))`.
- Escala: a carta do Truco na mão mede 5,5 × 8,0 cm (escala no mundo 0,9); a do 21 da Bete, 18,3 × 26,7 cm.
  Razão 0,298.
- Cartas do 21 presas no mesmo socket e nos mesmos slots, sem rotação extra, mostram a face para o jogador, em pé,
  e acompanham a mão quando ela sobe e desce (`f2_q3_cmp_sheet`). `faceFix = {0,0,0}`.
- 10 cartas: com 54° os índices ficam apertados; com 81° (passo 9°) ficam legíveis (`f2_q3_t10_sheet`).
  Somar -1,5 no Y do socket sobe a carta escolhida.
- **Decisão:** `hand.maxSpread = 81`, `liftAxis = "Y"`, `lift = -1.5`, `card.scale = 0.298`.

## Q4. Entrada

- `IMC_Player`: IA_Left = A, IA_Right = D, IA_Action = E, IA_RevealCards = SpaceBar, IA_Tips = LeftShift,
  IA_Chat = Enter, IA_GameRules = H, IA_Zoom = botão direito, IA_pause/IA_Menu = Escape, IA_Look = mouse.
- `IMC_Truco`: F (truco), Q, C (correr), X, G, 1–4, E (aceitar), mais o controle.
- O Truco escolhe a carta com A/D e joga com E; as dicas nativas mostram ESPAÇO LEVANTAR MÃO,
  SHIFT ORDEM DAS CARTAS etc. Enter é o chat.
- Ganchos de `TrucoSelectNextCard` etc. não disparam com teclas reais (C++).
- **Decisão:** `input = "keys"`, com A/D, E, Espaço, B e LeftShift; setas como alternativa de A/D. Sem controle
  (gamepad) nesta fase. `mouse = "whileLooking"`: o mouse gira a câmera e vira cursor com a mão levantada
  (confirmar na Tarefa 5). Depois da entrega virou `whileAlt` a pedido do usuário: o Espaço não prende mais
  a câmera; o clique esquerdo confirma como o E, e segurar Alt mostra o cursor e para a câmera.
- **Consequência para os textos:** as dicas passam a dizer `A/D`, `E` e `Shift + A/D` (o spec dizia setas e
  Enter, que não são as teclas do jogo).

## Q5. Tutorial parado

- Um contexto de entrada criado em tempo de execução (`StaticConstructObject` de `InputAction` e
  `InputMappingContext`, `MapKey`, `AddMappingContext` com prioridade 1000) engole E, A, D, Espaço, LeftShift e H:
  o jogo não reage (o Shift não mostrou a ordem das cartas, o Espaço não baixou a mão), mas
  `WasInputKeyJustPressed` do PlayerController continua vendo as teclas (`f2_q5_cmp_sheet`).
- Sem o E, o tutorial não avança, então não surgem balões novos. Tirar o `IMC_Truco` corta F, Q, C, X, G e 1–4.
- **Decisão:** `trucoContext.remove = true`, `swallow = {E, A, D, SpaceBar, LeftShift, H}`, `bubbles = "none"`.

## Q6. HUD

- `CapoteRiveCapoteHud` criado na mesa fica sem VM (`bound=false`): só liga numa partida de Capote.
- `CapoteRiveTrucoHud` aceita texto com ç, ã e · no VM, mas tem placar de times e "cartas mais fortes",
  que não se escondem por VM.
- As plaquinhas 3D (`CapoteRiveSeatTagWidget`, VM `SeatPlate` em `Board.RiveArtboard.BoundViewModel`) aceitam
  `Name` (`BETE · 3 VIDAS`), `Turn` (anel de vez) e `partner=false` (tira o PARCEIRO). O valor fica
  (`f2_q6_tag4_crop`). `Lives` não aparece no layout do Truco.
- O widget de objetivo do tutorial (`W_TutorialEntry_C`, texto em `TextBlock_105`) criado pelo mod mostra
  linhas no estilo do jogo, com acentos e `·` (`f2_q6_lines_crop`).
- **Decisão:** `hud.kind = "own"`: linhas de status, dica e aviso com `W_TutorialEntry_C`; nome, vidas e vez nas
  plaquinhas nativas. `HINT_SEP` continua `"  ·  "`.

## Q7. Pausa

- O VM fica em `CapoteRivePause.Board.RiveArtboard.BoundViewModel` (`tools/spike2/out/pause_strings.txt`).
- Com "tutorial": `Leave.Label` (SAIR DO TUTORIAL), `dialogTitle`, `dialogLine`, `kindValue`, `summary`,
  `playersHint`.
- Também é do Truco: `modeTitle` (TRUCO PAULISTA), `playersHint` (Truco Paulista · 2 x 2 · Tutorial),
  `s0`/`s1` e `pN.roleLabel` (SEU TIME/ADVERSÁRIO), e o COMO JOGAR (`howTab0.Label`, `trucoManilhaLabel`,
  `trucoPaulista` etc.).
- A pausa tem YOUTUBE DO BAR (a TV) e fecha com `PressKey(Escape)`.
- **Decisão:** `pause.vm = "Board"`. Os campos de `fields` recebem a troca do spec. Os de `truco` recebem textos da
  Cacheta (critério 1 do spec), definidos na Tarefa 6.

## Q8. TV

- `TogglePanelKey = F10` e `bFeatureEnabled = true`; o ConsoleEnabler do UE4SS põe o F10 em `ConsoleKeys`.
- Com o F10 fora do console, o F10 real abre e fecha a TV (`IsPanelExpanded` true/false).
- **Decisão:** `tv = "native"`.

## Q9. Entrada sem piscar

- Do JOGAR à mesa (`f2_q9_a_sheet`): menu, fade, CARREGANDO..., e depois uns 2 s do tutorial do Truco (HUD e balão)
  antes de o mod assumir a mesa.
- `StartCameraFade` não fez efeito. `SetManualCameraFade(1, preto)` escurece a cena, mas a interface fica por cima.
- `CapoteGameInstance:ShowTravelLoadingScreen()` mostra a tela de carregamento do jogo por cima de tudo e
  `HideTravelLoadingScreen(true)` a tira (`f2_q9_lsc_sheet`).
- O jogo esconde a tela de carregamento sem passar por ProcessEvent: os ganchos não disparam.
- **Decisão:** `loading = "loadingScreen"`. O mod mostra a tela de carregamento assim que a mesa nova aparece e a
  tira quando a mesa da Cacheta está pronta. A Tarefa 6 confere com rajada de capturas; se piscar, usa `fade`
  com o HUD do Truco escondido no mesmo quadro.

## Q10. Imagem do bloco

- `KismetRenderingLibrary:ImportFileAsTexture2D(world, png)` e depois `PickerVM.tDomino:SetImageValue("Image", tex)`:
  o bloco CACHETA mostra a imagem (`f2_q10_tile`).
- **Decisão:** `menuImage = "import"`.

## Q11. Sons

- `ShuffleSound`, `DealCardSound` e `PlayCardSound` do deck estão vazios no tutorial.
- Os MetaSounds do jogo `MS_Shuffle`, `MS_CardDealing`, `MS_PlayCard`, `MS_CardSelection` e `MS_TakeCards` tocam
  com `PlaySound2D`, sem erro no log.
- **Decisão:** `sounds` com esses caminhos.

## Q12. Troca de mapa

- `RegisterLoadMapPreHook` disparou antes de cada troca de mapa, e `FindFirstOf` funcionou dentro dele.
- **Decisão:** `leave = "loadmap"`.

## Decisões

| Campo | Valor |
|---|---|
| camera / cameraPitch | `pawn` / -40 |
| look | `event` |
| hand | `card_socket_l`, centro -9°, passo 27°, maxSpread 81°, lift -1,5 no Y |
| card | scale 0,298, faceFix (0,0,0) |
| input / keys | `keys`: A, D, E, SpaceBar, B, LeftShift, Escape (+ setas) |
| mouse | `whileAlt` (era `whileLooking`) |
| trucoContext / swallow / bubbles | remove / E A D SpaceBar LeftShift H / `none` |
| hud | `own`: W_TutorialEntry_C + plaquinhas 3D |
| pause | Board, troca do spec + textos do Truco trocados |
| tv | `native` |
| loading | `loadingScreen` |
| menuImage | `import` |
| sounds | MetaSounds MS_* |
| leave | `loadmap` |

## Entrega

Conferida no jogo em 11/12/2026 (Tarefa 9), com 152 testes passando. Capturas em `tools/shots/`.

**Roteiro:**
1. Menu: o bloco CACHETA com a arte da mesa (`f2_t8_tile`) e o cartão do menu (`f2_t9_c9menu`).
2. JOGAR: menu, fade, CARREGANDO... e direto a mesa da Cacheta distribuindo (`f2_t9_c1_sheet`).
3. Rodadas com teclas reais: compra (D troca a pilha, E compra), Espaço levanta a mão, A/D escolhe a carta, E descarta.
   A carta que veio do lixo é recusada com aviso (`f2_t9_c4b`). O laço de E/E jogou até as batidas de `f2_t7_batida_sheet`
   e `f2_t8_round_sheet` (jogos abertos por 3 s, depois a distribuição nova).
4. F10 abre e fecha a TV do bar e a partida segue (`f2_t9_c7a`). Esc abre a pausa com SAIR DA PARTIDA (`f2_t9_c7b`).
5. SAIR DA PARTIDA: "o mapa vai trocar; encerrando a partida" e "partida encerrada" antes do menu; no menu, 0 cartas e
   0 linhas do HUD.
6. Partida só de bots com 1 vida (`game.start{ botsOnly = true, lives = 1 }`, pelo console de dev com os módulos da
   Cacheta carregados nele): batida, `partida: vencedor assento 3`, `partida encerrada`, `host: voltando ao menu`;
   no menu, 0 cartas e 0 linhas (`f2_t9_c9end`).

**Critérios do spec:**

| # | Critério | Como foi conferido |
|---|---|---|
| 1 | Nada de outro modo | `f2_t9_c1_sheet`: nenhum quadro do tutorial, do HUD do Truco ou da palavra "tutorial"; pausa sem "tutorial" (`f2_t6_pause`). |
| 2 | Câmera do assento | `f2_t9_c2`: a câmera do personagem (pitch -22), sem câmera do mod. |
| 3 | Cartas na mão | `f2_t9_c3`: o leque na mão com Espaço; os bots seguram de costas. |
| 4 | Teclas | A/D, E, Espaço, Shift, B e Esc (`f2_t9_c4a`, `f2_t9_c4b`, `f2_t9_c4c`); o mouse na Tarefa 5 (`f2_t5_m1`). |
| 5 | HUD | `f2_t9_c2`: linhas de objetivo do jogo e as plaquinhas nativas; nenhum texto 3D (só o letreiro BAR do mapa). |
| 6 | Sons | Embaralhar, distribuir e jogar tocam os MetaSounds do jogo; o log não tem erro de som. Confirmação de ouvido: do usuário. |
| 7 | F10 e Esc | `f2_t9_c7a` e `f2_t9_c7b`; SAIR DA PARTIDA volta ao menu. No menu o jogo não tem TV, e o F10 não abre o console. |
| 8 | Nada pisca | `f2_t9_c1_sheet` (entrada) e `f2_t8_round_sheet` (rodada nova). |
| 9 | Estável | Sessão de 20:34 a 20:46 sem linha `erro` no `Cacheta.log` e sem dump novo; saída pela pausa e pelo fim da partida sem sobra no menu. |
