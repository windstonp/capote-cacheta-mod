# Cacheta com Cara de Modo Oficial: Plano de Implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a Cacheta da fase 1 passa a parecer um modo oficial do Capote e roda uma partida inteira sem erro:
- câmera do assento;
- cartas na mão dos personagens;
- Espaço para ver a mão;
- teclas e HUD do jogo;
- F10 abrindo a TV.

**Architecture:** o mesmo mod UE4SS em Lua, com núcleo puro e camada Unreal.
- A Tarefa 1 investiga no jogo as peças nativas e grava o que achou (decisões e números) em `Scripts/cacheta/ue/gamerefs.lua`.
- As tarefas seguintes trocam cada imitação da fase 1 pela peça nativa, lendo de `gamerefs`.
- Os adaptadores Unreal ganham testes no lupa com a Unreal falsa `tests/fakeue.lua`.

**Tech Stack:** UE4SS experimental 4.0.0 (Lua 5.4) no Capote 2.0.4 (UE 5.8); Python 3.14 + lupa 2.8; git.

**Spec:** `docs/superpowers/specs/2026-12-11-cacheta-oficial-design.md`. As regras do jogo seguem as da fase 1, em `docs/superpowers/specs/2026-12-10-cacheta-offline-design.md`.

## Global Constraints

- **Raiz do repositório e do mod:** `E:\steam\steamapps\common\Capote\Capote\Binaries\Win64\ue4ss\Mods\Cacheta\`.
  - Os caminhos abaixo são relativos a ela.
  - Branch: `fase2-oficial`, criada de `fase1-offline` (8c6558a).
- **Carregamento:** o UE4SS carrega `Scripts/main.lua`, e `require("cacheta.x")` resolve para `Scripts/cacheta/x.lua`.
- **Núcleo puro:** os módulos de `Scripts/cacheta/` fora de `ue/` e fora de `game.lua` não chamam nenhuma global do UE4SS, e rodam no lupa.
  - `Scripts/cacheta/ue/gamerefs.lua` é só dados: o núcleo não o lê, e só os módulos de `ue/` dependem dele.
- **Threads** (lição da fase 1, que travou o jogo):
  - A Unreal só é chamada dentro do relógio (`cacheta.ue.clock`: `after`, `every`) ou dentro de ganchos (`RegisterHook`, `RegisterLoadMapPreHook`).
  - Proibido: `LoopAsync`, `ExecuteWithDelay`, `ExecuteInGameThread`, `RegisterKeyBind` e `NotifyOnNewObject`.
  - Todo objeto guardado é checado com `IsValid()` antes de usar.
  - Todo laço longo no relógio envolve o corpo em `pcall`, porque um ticker com erro sai do agendador.
- **gamerefs:** todo caminho, classe, propriedade, função ou número do jogo que a fase 2 acrescenta mora em `gamerefs.lua`. Quando uma tarefa mexe num módulo `ue/`, as referências antigas dele também vão para lá.
- **Cartas:** `Card = { id, rank, suit }` (como na fase 1). O ator é `BP_CardBeteJack_C`, com a face pelo índice do atlas (`cards.atlasIndex`).
- **Regras:** `config.lua` não muda nas regras. Esta fase só acrescenta `HINT_SEP`.
- **Textos:** os visíveis são exatamente os da seção "Textos" do spec.
  - Os arquivos são UTF-8.
  - Nunca reescreva `.lua` com `Set-Content`/`Get-Content` do PowerShell, porque corrompe os acentos.
- **Arquivos do jogo:** altere só `ue4ss/Mods/`.
  - Na Tarefa 1, copie `%LOCALAPPDATA%\Capote\Saved\SaveGames` para `SaveGames.bak-fase2`.
  - Na Tarefa 9, `Onboarding_v1.sav` tem de estar igual ao backup.
- **Processos:**
  - Abra o jogo com `cmd.exe //c start "" "steam://rungameid/3345950"` e anote o PID de `Capote-Win64-Shipping.exe`.
  - Feche só esse PID.
  - Não apague o dump `ue4ss/crash_2026_12_11_01_24_40.0099330.dmp`; o usuário decide.
- **Testes:**
  - Na raiz, `python3 tests/run.py [test_x ...]`. A saída termina em `OK <n> testes`, ou em `FALHOU <k> de <n>` com código 1.
  - Adaptadores de `ue/` se testam com `tests/fakeue.lua` (Unreal falsa e relógio falso). Amplie a fakeue com o que cada teste precisar, sempre em `tests/`.
- **Testes no jogo:**
  - `CachetaDev : 1` em `..\mods.txt` durante a execução; `0` no fim.
  - Console: `cat tools/prelude.lua <script> | tools/run.sh`. Menu: `source tools/menu.sh; open; click tDomino; confirm; play`. Tela: `powershell -File tools/shot.ps1 -Name <n>`, que gera `tools/shots/<n>.png`.
  - O CachetaDev roda noutro estado Lua: uma partida iniciada pelo console não tem os ganchos do `main.lua`. **Para testar o mod de verdade, entre pelo menu.**
- **Teclas e mouse reais** (`powershell -File tools/input.ps1 ...`):
  - Antes de cada sequência, tire uma captura e leia o fim do `Cacheta.log`.
  - Se houver ação que o roteiro não causou, o usuário está jogando: espere, não mande nada.
  - Prefira o console. Use teclas reais só onde o passo pede.
- **Log:** `require("cacheta.ue.log")(msg)` grava no `Cacheta.log`, com hora `%H:%M:%S`.
- **Commits:** terminam com a linha `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Esc com a mão levantada ou no meio de uma animação, e a volta:** o olhar a mão, o cursor e os controles voltam como estavam e nada trava. Teste: Tarefa 5 `space_after_pause_still_toggles_look`.
2. **Organizar a mão na vez de um bot ou logo depois de comprar:** a ordem do jogador fica e a carta comprada entra na ponta direita. Testes: Tarefa 2 `sync_keeps_player_order_and_appends_new_card_at_right` e `focus_survives_hand_change`.
3. **O jogo troca de mapa a qualquer momento** (distribuindo, vez de bot, batida na tela): tudo para antes do mapa sair e não sobra carta no menu. Teste: Tarefa 6 `map_change_stops_the_match_before_unload`.
4. **10 cartas na sua mão e 9 ou 10 nas dos bots:** o leque fica simétrico e dentro da abertura máxima. Teste: Tarefa 4 `ten_cards_fan_is_symmetric_and_capped`.
5. **Ação recusada** (descartar a carta que veio do lixo, B sem batida, Enter fora da vez): aparece o aviso certo, ou nada acontece, e o estado não muda. Testes: Tarefa 3 `refused_lixo_discard_shows_notice` e `refused_bater_shows_notice`; Tarefa 2 `bater_only_in_discard_phase`.

---

### Task 1: Investigação no jogo: as peças nativas

**Files:**
- Create: `docs/notes/spike-fase2.md`, `Scripts/cacheta/ue/gamerefs.lua`, `tests/test_gamerefs.lua`
- Create: `tools/spike2/*.lua`: os scripts do console desta investigação, que ficam no repositório.

**Interfaces:**
- Consumes: o mod da fase 1 como está, `tools/menu.sh`, `tools/input.ps1` e `tools/shot.ps1`.
- Produces: `gamerefs`, uma tabela só de dados. As tarefas seguintes leem dela:
  ```lua
  {
    camera = "seatCamera" | "cameraSlot",       -- Q1
    look = "native" | "event",                  -- Q2
    hand = {                                    -- Q3
      socket = "<nome do socket>",
      cfg = { MultiCardForwardOffset, SingleCardForwardOffset, PostFanSubtractOffset = {X,Y,Z},
              FanTransformScale = {X,Y,Z}, PerCardZOffset, FanAngleMultiplier, FanAngleStartIndexOffset,
              SingleCardYaw, RotationOffset = {Pitch,Yaw,Roll}, MoveDuration },
      fanAxis = "Pitch" | "Yaw" | "Roll",       -- eixo do rotator que abre o leque
      maxSpread = <graus>,                      -- abertura total máxima do leque
      liftAxis = "X" | "Y" | "Z", lift = <cm>,  -- como a carta escolhida sobe (espaço da carta)
      trucoThree = { {loc,rot}, {loc,rot}, {loc,rot} } | nil, -- 3 cartas do Truco, relativas ao socket
    },
    card = { scale = <número>, faceFix = {Pitch,Yaw,Roll} },  -- Q3
    input = "hooks" | "keys",                                 -- Q4
    keys = { left, right, confirm, look, bater = "B", shift, pause },  -- Q4: nomes de FKey
    mouse = "always" | "whileLooking",                        -- Q4
    trucoContext = { path = "<IMC_Truco>", remove = true | false },  -- Q5
    bubbles = "none" | "hideOnBeginPlay", bubbleClass = "<caminho>", -- Q5
    hud = { kind = "capote" | "truco" | "own", class = "<caminho>", vm = "<propriedade>", fields = {...} }, -- Q6
    pause = { vm = "<propriedade do CapoteRivePause>", fields = { "<campo>", ... } },  -- Q7
    tv = "native" | "call",                                    -- Q8
    loading = "fade",                                          -- Q9
    menuImage = "import" | "none",                             -- Q10
    sounds = { shuffle = "ShuffleSound", deal = "DealCardSound", play = "PlayCardSound" }, -- Q11
    leave = "loadmap" | "watch",                               -- Q12
  }
  ```
  `hud.fields` mapeia o que a Cacheta mostra para os campos do VM do HUD escolhido:
  - `seatName[1..4]`, `seatLives[1..4]`, `seatTurn[1..4]` e `livesAs = "number" | "text"`;
  - `status`, `hint` e `notice`;
  - `hide = { {campo, valor}, ... }`, que esconde as partes do outro modo.

  Com `kind = "own"`, `class` é um widget do jogo com TextBlocks, e `fields` dá os nomes desses TextBlocks.

- [ ] **Step 1: Preparar**
  - Copie os saves: `cp -r "$LOCALAPPDATA/Capote/Saved/SaveGames" "$LOCALAPPDATA/Capote/Saved/SaveGames.bak-fase2"`.
  - Ponha `CachetaDev : 1`, abra o jogo, anote o PID e entre na Cacheta pelo menu.

  Expected: `Cacheta.log` mostra `partida: começou (você + 3 bots)`.

- [ ] **Step 2: Responder Q1–Q12.** Cada pergunta tem um script em `tools/spike2/` e capturas `f2_qN_*`. Anote o que rodou, o que viu e o que decidiu.

  1. **Q1, câmera do assento.**
     - Rode `pc:ClientSetViewTargetToSeatCamera(0)` (captura `f2_q1_seat`).
     - Depois rode `pc:SetViewTargetWithBlend(deck.Seat0CameraSlot.ChildActor, 0, 0, 0, false)` (captura `f2_q1_slot`).
     - Decida `camera`: use `seatCamera` se a chamada do jogo mostrar a vista do assento, e `cameraSlot` se só o slot mostrar.
  2. **Q2, olhar a mão.**
     - Registre ganchos (post) em `/Script/Capote.CapotePlayerController:RouteLookAtCardsInput` e `/Script/Capote.CapoteCharacter:BP_OnTrucoLookingAtHandChanged`, que gravam no log.
     - Aperte Espaço real duas vezes (`-Action key -Key Space`), capture `f2_q2_space` e leia `pc:IsTrucoLookingAtHand()`.
     - Decida `look`:
       - `native` se o gancho disparou e o personagem olhou a mão;
       - senão, chame `pc.Pawn:BP_OnTrucoLookingAtHandChanged(true)` pelo console e use `event` se ele olhar;
       - se nenhum dos dois funcionar, **pare e pergunte ao usuário**.
  3. **Q3, leque e escala.**
     - Leia `deck.HandFanConfig` (todos os campos), `deck.bUseCharacterHandFan` e o socket.
     - Se o tutorial já deu as 3 cartas do Truco ao assento 0 (`CapoteTrucoCard` com `OwnerSeat == 0`), grave o transform de cada uma relativo ao socket em `trucoThree`, e de qual eixo do rotator varia em `fanAxis`. Se não deu, `trucoThree = nil` e `fanAxis` sai do `HandFanConfig`.
     - Compare a caixa de `CardMesh` da carta do Truco com a da `BP_CardBeteJack_C` e grave a razão em `card.scale`.
     - Prenda uma carta do 21 da Bete ao socket na posição da carta do meio com cada `faceFix` em `{0,0,0}`, `{0,180,0}`, `{180,0,0}` e `{0,0,180}`. Capture cada uma com Espaço ligado e fique com a que mostra a face para você, com o topo para cima. Confira também que a carta acompanha a mão quando o personagem a levanta.
     - `maxSpread`: comece em 60° e reduza até 10 cartas caberem na mão na captura.
     - `liftAxis`/`lift`: o eixo da carta que a faz subir no leque, em 1,5 cm.
     - Se a carta não acompanhar a mão ou não puder ser escalada, **pare e pergunte**.
  4. **Q4, entrada.**
     - Liste os mapeamentos de `/Game/0_Game/Input/IMC_Player.IMC_Player` e `/Game/0_Game/Input/Truco/IMC_Truco.IMC_Truco` (`Mappings[i].Action` → `Key.KeyName`).
     - Registre ganchos em `TrucoSelectNextCard`, `TrucoSelectPreviousCard` e `TrucoConfirmSelectedCard` e aperte →, ← e Enter reais.
     - Decida `input`: `hooks` se os ganchos dispararam e nada do Truco escondido mudou (`OwnerSeat`, `HandSlotIndex`, `VisualState` e o passo do tutorial); senão, `keys`, com os nomes de tecla do IMC. O gamepad entra nesta fase só com `hooks`.
     - Decida `mouse`: `whileLooking` se a vista do assento gira com o mouse (`IA_Look`); senão, `always`.
  5. **Q5, tutorial parado.**
     - Remova o `IMC_Truco` com `RemoveMappingContext` no `EnhancedInputLocalPlayerSubsystem`.
     - Aperte E real 10 vezes e conte os `BP_TutorialWidget_C` antes e depois. Confira que Q2 e Q4 continuam funcionando.
     - Decida:
       - `trucoContext.remove = true` se o E parou de avançar o tutorial e nada mais quebrou;
       - `bubbles = "none"` se nenhum balão novo surgiu;
       - senão, `bubbles = "hideOnBeginPlay"`, confirmando que um gancho post em `<bubbleClass>:ReceiveBeginPlay` dispara.
  6. **Q6, HUD.**
     - Para cada HUD, ache no `UE4SS_ObjectDump.txt` a classe Blueprint filha de `CapoteRiveCapoteHud` e de `CapoteRiveTrucoHud`; se não houver, use a classe C++.
     - Crie a classe com `WidgetBlueprintLibrary:Create`, rode `AddToViewport(10)` e salve o `ValidationState()` em `tools/spike2/out/`.
     - Escreva `TESTE çã ·` nos campos de texto e capture.
     - Decida `hud`:
       - `capote` se ele mostra nome e vidas de cada assento e uma linha livre, e o resto (palpite) some por VM;
       - senão, `truco` pelo mesmo teste;
       - senão, `own`: um widget do jogo com TextBlock (por exemplo `W_Tutorial_C`), com a fonte do jogo.
     - Se o `·` não aparecer, anote `HINT_SEP = "  -  "` para a Tarefa 2.
  7. **Q7, pausa.**
     - Abra a pausa com Esc real e leia o `ValidationState()` do `CapoteRivePause`.
     - Ache o VM e os campos de texto que contêm "TUTORIAL", troque um deles e capture.
     - Se nenhum texto puder ser trocado, **pare e pergunte**: o critério 1 do spec não seria cumprido.
  8. **Q8, TV.**
     - Leia `TogglePanelKey` e `bFeatureEnabled` de `/Script/CapoteExternalMusic.Default__CapoteExternalMusicSettings`.
     - Com o F10 fora do console, aperte F10 real na mesa e leia `FindFirstOf("CapoteExternalMusicSubsystem"):IsPanelExpanded()`.
     - Decida `tv`: `native` se a TV abriu; senão `call`, se `OpenPanel()` pelo console abrir; senão, **pare e pergunte**.
  9. **Q9, entrada sem piscar.**
     - Do JOGAR até `partida: começou`, capture a tela a cada 0,5 s.
     - Teste segurar o preto com `pc.PlayerCameraManager:StartCameraFade(1, 1, 0, {R=0,G=0,B=0,A=1}, false, true)` assim que o PC da mesa existir, e soltar com `StartCameraFade(1, 0, 0.5, ...)` quando a mesa estiver pronta. Capture de novo.
     - `loading = "fade"` se nenhum quadro entre o carregamento e a mesa pronta mostrar algo do tutorial.
     - Se a própria tela de carregamento do jogo mostrar o Truco, **pare e pergunte**.
  10. **Q10, imagem do bloco.**
      - Rode `KismetRenderingLibrary:ImportFileAsTexture2D(world, "<abs>.png")` com qualquer PNG e depois `PickerVM.tDomino:SetImageValue("image", tex)` com o seletor aberto. Capture.
      - `menuImage = "import"` se a imagem aparecer.
  11. **Q11, sons.**
      - Leia `ShuffleSound`, `DealCardSound` e `PlayCardSound` do `deck`.
      - Toque um com `GameplayStatics:PlaySound2D(world, som, 1, 1, 0, nil, nil, true)`. Expected: nenhuma linha `erro` no log. O ouvido confere na Tarefa 9.
  12. **Q12, troca de mapa.**
      - Registre `RegisterLoadMapPreHook(function() log("loadmap pre") ... end)`, chamando dentro uma função da Unreal.
      - Saia com Esc → SAIR → confirmar.
      - Decida `leave`: `loadmap` se a linha saiu antes do menu e a chamada funcionou; senão, `watch` (o vigia de 0,5 s da fase 1 continua, só para a mesa sumida).

- [ ] **Step 3: Escrever `docs/notes/spike-fase2.md`.** Uma seção por pergunta, com o que rodou, as capturas, o que viu e a decisão. No fim, uma tabela "Decisões" com uma linha por campo de `gamerefs`.

- [ ] **Step 4: Escrever o teste `tests/test_gamerefs.lua`**

```lua
local t = require("t"); local g = require("cacheta.ue.gamerefs")
local function oneOf(v, set) for _, s in ipairs(set) do if v == s then return true end end return false end

t.test("gamerefs_has_every_decision", function()
  t.ok(oneOf(g.camera, { "seatCamera", "cameraSlot" }), "camera")
  t.ok(oneOf(g.look, { "native", "event" }), "look")
  t.ok(type(g.hand.socket) == "string" and type(g.hand.cfg.FanAngleMultiplier) == "number", "hand")
  t.ok(oneOf(g.hand.fanAxis, { "Pitch", "Yaw", "Roll" }) and g.hand.maxSpread > 0, "fan")
  t.ok(oneOf(g.hand.liftAxis, { "X", "Y", "Z" }) and type(g.hand.lift) == "number", "lift")
  t.ok(type(g.card.scale) == "number" and type(g.card.faceFix.Yaw) == "number", "card")
  t.ok(oneOf(g.input, { "hooks", "keys" }), "input")
  for _, k in ipairs({ "left", "right", "confirm", "look", "bater", "shift", "pause" }) do
    t.ok(type(g.keys[k]) == "string", "keys." .. k)
  end
  t.ok(oneOf(g.mouse, { "always", "whileLooking" }), "mouse")
  t.ok(type(g.trucoContext.path) == "string" and type(g.trucoContext.remove) == "boolean", "trucoContext")
  t.ok(oneOf(g.bubbles, { "none", "hideOnBeginPlay" }), "bubbles")
  t.ok(oneOf(g.hud.kind, { "capote", "truco", "own" }) and type(g.hud.fields) == "table", "hud")
  t.ok(type(g.pause.vm) == "string" and #g.pause.fields > 0, "pause")
  t.ok(oneOf(g.tv, { "native", "call" }), "tv")
  t.ok(g.loading == "fade", "loading")
  t.ok(oneOf(g.menuImage, { "import", "none" }), "menuImage")
  t.ok(oneOf(g.leave, { "loadmap", "watch" }), "leave")
  for _, k in ipairs({ "shuffle", "deal", "play" }) do t.ok(type(g.sounds[k]) == "string", "sounds." .. k) end
end)
```

- [ ] **Step 5: Rodar e ver falhar**

Run: `python3 tests/run.py test_gamerefs`
Expected: `FALHOU test_gamerefs.lua::<carregar>: module 'cacheta.ue.gamerefs' not found`

- [ ] **Step 6: Escrever `Scripts/cacheta/ue/gamerefs.lua`** com os valores decididos e um comentário por campo, apontando a seção do `spike-fase2.md`.

- [ ] **Step 7: Rodar e ver passar**

Run: `python3 tests/run.py`
Expected: `OK 86 testes`

- [ ] **Step 8: Commit.** O jogo fica aberto para a Tarefa 2.

```bash
git add docs/notes/spike-fase2.md Scripts/cacheta/ue/gamerefs.lua tests/test_gamerefs.lua tools/spike2
git commit -m "docs: investigação das peças nativas da fase 2"
```

**Parada:** se Q2, Q3, Q7, Q8 ou Q9 caírem no "pare e pergunte", não siga para a Tarefa 2. Mostre ao usuário as capturas e as alternativas.

---

### Task 2: Núcleo: ordem da mão, controles e textos novos

**Files:**
- Create: `Scripts/cacheta/handorder.lua`, `tests/test_handorder.lua`
- Modify: `Scripts/cacheta/controls.lua`: reescreva `click`/`key`; `pick` não muda.
- Modify: `tests/test_controls.lua`: troque os 6 testes de clique e tecla pelos abaixo; os 2 de `pick` ficam.
- Modify: `Scripts/cacheta/texts.lua`, `tests/test_texts.lua`, `Scripts/cacheta/config.lua` (`HINT_SEP`)
- Modify, para o mod continuar rodando:
  - `Scripts/cacheta/game.lua`: handlers novos;
  - `Scripts/cacheta/ue/view.lua`: `focus`, `reorder` e `handorder.sync`;
  - `Scripts/cacheta/ue/input.lua`: teclas de `gamerefs.keys` → `press`, e o mouse com arrasto.

**Interfaces:**
- Consumes: `Card`; `gamerefs.keys` (Tarefa 1).
- Produces:
  - **`handorder`:**
    - `handorder.sync(order: Card[], hand: Card[]) -> Card[]`: mantém a ordem de `order` para as cartas que seguem em `hand`, tira as que saíram e põe as novas no fim, na ordem de `hand`.
    - `handorder.move(order, cardId, toIndex) -> Card[]`, com `toIndex` preso a 1..n.
    - `handorder.indexOf(order, cardId) -> integer|nil`.
  - **`controls`:**
    - `controls.new(h)`, com `h = { onDraw(pile), onDiscard(card), onBater(), onFocus(focus|nil), onReorder(cardId, toIndex) }`.
    - `focus = { kind = "card", card } | { kind = "pile", pile = "monte"|"lixo" }`.
    - `controls:setActive(on)`.
    - `controls:setTurn(turn)`, com `turn = { phase = "wait"|"draw"|"discard"|"over", canBater = bool, lixo = bool }`.
    - `controls:setHand(order: Card[])`.
    - `controls:press(action)`, com `action` em `"left"|"right"|"confirm"|"bater"|"moveLeft"|"moveRight"`.
    - `controls:click(target|nil)` e `controls:drag(fromTarget, toTarget)`.
    - `controls.pick` não muda.
  - **`texts`:** `texts.yourDiscard(canBater)` (texto novo), `texts.cantDiscardLixo()`, `texts.cantBater()`, `texts.hint(turn) -> string|nil` e `texts.pauseText(s) -> string`.
  - **`config.HINT_SEP`:** `"  ·  "`, ou `"  -  "` se a Q6 mandou trocar.
  - **View (`ue/view.lua`):**
    - `View.new(tbl, { humanSeat, after, onHand = fn(order), onTurn = fn(turn) })`.
    - `View:focus(focus|nil)`: a carta focada sobe como a seleção da fase 1 (`LIFT_SELECTED`; a Tarefa 4 troca por `handfan.lifted`); a pilha focada sobe a carta do topo 1 cm.
    - `View:reorder(cardId, toIndex)`: ignorado enquanto distribui.

**Regras do `controls`** (o que os testes não fixam sozinhos):
- `setTurn`:
  - `draw` foca o monte;
  - `discard` foca a última carta da mão;
  - `wait` mantém o foco se ele for uma carta que segue na mão;
  - `over` tira o foco e ignora tudo até o próximo `setTurn`.
  - Cada mudança de foco chama `onFocus` uma vez.
- `left`/`right`:
  - na compra, alternam monte e lixo, mas só se `turn.lixo`;
  - no descarte e na espera, movem o foco entre as cartas, preso nas pontas; sem foco, começam na última carta.
- `confirm`: compra a pilha focada, ou descarta a carta focada. Fora disso, nada.
- `moveLeft`/`moveRight`: chamam `onReorder(id, i∓1)` quando o destino cabe em 1..n, em qualquer fase menos `over`.
- `click`:
  - numa pilha, compra só na compra;
  - numa carta: no descarte, o clique na carta já focada descarta; nos outros casos, o clique só foca;
  - em `nil`, tira o foco.
- `drag(carta A, carta B)`: `onReorder(A.id, índice de B)`, menos em `over`.
- `setHand`: se a carta focada saiu da mão, foca a do mesmo índice, presa a 1..n, ou nada se a mão ficou vazia.
- Inativo: nenhum handler é chamado.

- [ ] **Step 1: Escrever os testes** em `tests/test_handorder.lua`, `tests/test_controls.lua` e `tests/test_texts.lua`.

```lua
-- tests/test_handorder.lua
local t = require("t"); local handorder = require("cacheta.handorder")
local function C(id) return { id = id, rank = id, suit = "S" } end
local function ids(l) local o = {} for i, c in ipairs(l) do o[i] = c.id end return o end

t.test("sync_keeps_player_order_and_appends_new_card_at_right", function()
  t.eq(ids(handorder.sync({ C(3), C(1), C(2) }, { C(1), C(2), C(3), C(4) })), { 3, 1, 2, 4 })
end)
t.test("sync_drops_cards_that_left_the_hand", function()
  t.eq(ids(handorder.sync({ C(3), C(1), C(2) }, { C(1), C(3) })), { 3, 1 })
end)
t.test("sync_of_empty_order_takes_hand_order", function()
  t.eq(ids(handorder.sync({}, { C(2), C(1) })), { 2, 1 })
end)
t.test("move_shifts_neighbours", function()
  t.eq(ids(handorder.move({ C(1), C(2), C(3), C(4) }, 1, 3)), { 2, 3, 1, 4 })
end)
t.test("move_clamps_to_ends", function()
  t.eq(ids(handorder.move({ C(1), C(2), C(3) }, 3, 9)), { 1, 2, 3 })
  t.eq(ids(handorder.move({ C(1), C(2), C(3) }, 2, 0)), { 2, 1, 3 })
end)
```

```lua
-- tests/test_controls.lua (casos novos; os dois de pick ficam como estão)
local t = require("t"); local controls = require("cacheta.controls")
local function C(id) return { id = id, rank = id, suit = "S" } end
local function card(id) return { kind = "card", card = C(id) } end
local function rig()
  local log = {}
  local c = controls.new({
    onDraw = function(p) log[#log + 1] = "draw:" .. p end,
    onDiscard = function(x) log[#log + 1] = "discard:" .. x.id end,
    onBater = function() log[#log + 1] = "bater" end,
    onFocus = function(f) log[#log + 1] = "focus:" .. (f == nil and "nil" or (f.card and f.card.id or f.pile)) end,
    onReorder = function(id, to) log[#log + 1] = "move:" .. id .. ">" .. to end,
  })
  c:setActive(true); c:setHand({ C(1), C(2), C(3) })
  return c, log
end

t.test("inactive_controls_ignore_everything", function()
  local c, log = rig(); c:setActive(false)
  c:setTurn({ phase = "discard" }); c:press("confirm"); c:click(card(1)); c:press("bater")
  t.eq(log, {})
end)
t.test("draw_phase_arrows_toggle_piles_and_enter_draws", function()
  local c, log = rig(); c:setTurn({ phase = "draw", lixo = true })
  c:press("right"); c:press("confirm")
  t.eq(log, { "focus:monte", "focus:lixo", "draw:lixo" })
end)
t.test("draw_phase_without_lixo_stays_on_monte", function()
  local c, log = rig(); c:setTurn({ phase = "draw", lixo = false })
  c:press("right"); c:press("confirm")
  t.eq(log, { "focus:monte", "draw:monte" })
end)
t.test("discard_phase_starts_on_rightmost_card_and_enter_discards", function()
  local c, log = rig(); c:setTurn({ phase = "discard" })
  c:press("left"); c:press("confirm")
  t.eq(log, { "focus:3", "focus:2", "discard:2" })
end)
t.test("second_click_on_focused_card_discards", function()
  local c, log = rig(); c:setTurn({ phase = "discard" })
  c:click(card(1)); c:click(card(1))
  t.eq(log, { "focus:3", "focus:1", "discard:1" })
end)
t.test("click_on_card_outside_discard_phase_only_focuses", function()
  local c, log = rig(); c:setTurn({ phase = "wait" })
  c:click(card(2)); c:click(card(2)); c:click({ kind = "pile", pile = "monte" })
  t.eq(log, { "focus:2" })
end)
t.test("shift_arrows_move_focused_card_and_clamp", function()
  local c, log = rig(); c:setTurn({ phase = "wait" })
  c:click(card(2)); c:press("moveRight")
  c:setHand({ C(1), C(3), C(2) }); c:press("moveRight")
  t.eq(log, { "focus:2", "move:2>3" })
end)
t.test("drag_card_onto_another_moves_it_there", function()
  local c, log = rig(); c:setTurn({ phase = "wait" })
  c:drag(card(1), card(3))
  t.eq(log, { "move:1>3" })
end)
t.test("focus_survives_hand_change", function()
  local c, log = rig(); c:setTurn({ phase = "discard" })
  c:setHand({ C(1), C(2) })
  t.eq(log, { "focus:3", "focus:2" })
end)
t.test("bater_only_in_discard_phase", function()
  local c, log = rig(); c:setTurn({ phase = "wait" }); c:press("bater")
  c:setTurn({ phase = "discard", canBater = true }); c:press("bater")
  t.eq(log, { "focus:3", "bater" })
end)
t.test("over_phase_ignores_everything", function()
  local c, log = rig(); c:setTurn({ phase = "discard" }); c:setTurn({ phase = "over" })
  c:press("left"); c:press("confirm"); c:press("moveLeft"); c:click(card(1)); c:drag(card(1), card(2))
  t.eq(log, { "focus:3", "focus:nil" })
end)
t.test("empty_click_clears_focus", function()
  local c, log = rig(); c:setTurn({ phase = "discard" }); c:click(nil)
  t.eq(log, { "focus:3", "focus:nil" })
end)
```

```lua
-- tests/test_texts.lua (troque "turn_prompts" e acrescente)
local config = require("cacheta.config")
t.test("discard_prompts_and_refusals", function()
  t.eq(texts.yourDiscard(false), "Sua vez: descarte uma carta")
  t.eq(texts.yourDiscard(true), "Sua vez: descarte uma carta ou aperte B para bater")
  t.eq(texts.cantDiscardLixo(), "Essa carta veio do lixo: descarte outra")
  t.eq(texts.cantBater(), "Ainda não dá para bater")
end)
t.test("hints_follow_the_turn", function()
  local S = config.HINT_SEP
  t.eq(texts.hint({ phase = "draw" }), "Setas: escolher" .. S .. "Enter: comprar" .. S .. "Espaço: ver a mão")
  t.eq(texts.hint({ phase = "discard", canBater = false }), "Setas: escolher" .. S .. "Enter: descartar" .. S .. "Shift + setas: mover")
  t.eq(texts.hint({ phase = "discard", canBater = true }),
    "Setas: escolher" .. S .. "Enter: descartar" .. S .. "Shift + setas: mover" .. S .. "B: bater")
  t.eq(texts.hint({ phase = "wait" }), "Shift + setas: mover" .. S .. "Espaço: ver a mão")
  t.eq(texts.hint({ phase = "over" }), nil)
end)
t.test("pause_text_swaps_tutorial_for_partida", function()
  t.eq(texts.pauseText("SAIR DO TUTORIAL"), "SAIR DA PARTIDA")
  t.eq(texts.pauseText("Quer sair do tutorial?"), "Quer sair da partida?")
  t.eq(texts.pauseText("PULAR O TUTORIAL"), "PULAR A PARTIDA")
  t.eq(texts.pauseText("Tutorial"), "Partida")
  t.eq(texts.pauseText("VOLTAR"), "VOLTAR")
end)
```

Em `tests/test_director.lua`, `human_turn_then_bots_play_back_to_human` passa a esperar `"Sua vez: descarte"` no lugar de `"Clique duas vezes"`.

- [ ] **Step 2: Rodar e ver falhar**

Run: `python3 tests/run.py test_handorder test_controls test_texts test_director`
Expected: falham com `module 'cacheta.handorder' not found`, `attempt to call a nil value (method 'setTurn')` e o texto antigo.

- [ ] **Step 3: Implementar** `handorder`, `controls`, os textos e `config.HINT_SEP`.
  - `texts.pauseText` aplica as 7 trocas do spec, na ordem, com `string.gsub` em modo literal.
  - Depois ligue as peças:
    - **`game.lua`:**
      - `onDraw` → `director:humanDraw`; `onDiscard` → `director:humanDiscard(card.id)`; `onBater` → `director:humanBater`.
      - `onFocus` → `view:focus`; `onReorder` → `view:reorder`.
      - `View.new` com `onHand = controls:setHand` e `onTurn = controls:setTurn`.
    - **`view.lua`:**
      - `roundStarted` zera `humanOrder`;
      - `handChanged` usa `handorder.sync` e chama `onHand`;
      - `reorder` usa `handorder.move`, refaz o leque e chama `onHand`.
    - **`input.lua`:**
      - `keys.left` e `keys.right` chamam `press("left"/"right")`, ou `moveLeft`/`moveRight` com `keys.shift` apertado;
      - `keys.confirm` chama `confirm`; `keys.bater` chama `bater`;
      - o botão esquerdo guarda o alvo ao apertar; ao soltar, chama `drag` se soltou sobre outra carta, ou `click` se não.
      - O F10 sai do `input`.

- [ ] **Step 4: Rodar e ver passar**

Run: `python3 tests/run.py`
Expected: `OK 99 testes`

- [ ] **Step 5: Conferir no jogo**
  - Entre pela via do menu.
  - Na sua vez, com teclas reais (confira antes se o usuário não está no PC):
    1. → e ←, depois Enter: a pilha muda e você compra.
    2. ← duas vezes: a carta focada sobe.
    3. Shift+←: a carta troca de lugar.
    4. Enter: a carta é descartada.
  - Capturas `f2_t2_*`.

  Expected: cada captura mostra o efeito, e o log não tem `erro`.

- [ ] **Step 6: Commit**

```bash
git add Scripts/cacheta/handorder.lua Scripts/cacheta/controls.lua Scripts/cacheta/texts.lua Scripts/cacheta/config.lua Scripts/cacheta/game.lua Scripts/cacheta/ue/view.lua Scripts/cacheta/ue/input.lua tests/test_handorder.lua tests/test_controls.lua tests/test_texts.lua tests/test_director.lua
git commit -m "feat: setas, Enter e ordem da mão escolhida pelo jogador"
```

---

### Task 3: Diretor: vez do humano, avisos e testes que faltavam

**Files:**
- Modify: `Scripts/cacheta/director.lua`, `tests/test_director.lua`
- Modify: `tests/fakeview.lua`: `METHODS` ganha `humanTurn`, `notice` e `seatsChanged`, e perde `seatLabel`.
- Modify: `Scripts/cacheta/ue/view.lua`, `Scripts/cacheta/ue/hud.lua`. Até a Tarefa 7: `notice` vai para a linha de status, `hint` não faz nada e `seats` usa `texts.seat`/`texts.out`.

**Interfaces:**
- Consumes: `texts.yourDiscard`, `texts.cantDiscardLixo` e `texts.cantBater` (Tarefa 2); `View.new{onTurn}` (Tarefa 2).
- Produces. Interface View chamada pelo Director (só quando há `humanSeat`):
  - **`view:humanTurn(turn)`:**
    - `{phase="wait"}` logo depois de `roundStarted` e logo depois que o seu descarte é aceito;
    - `{phase="draw", lixo = #lixo > 0}` quando começa a sua vez;
    - `{phase="discard", canBater = round:canBater(seat) ~= nil}` quando a sua compra termina;
    - `{phase="over"}` na batida, na rodada empatada e no fim da partida.
  - **`view:notice(text)`:**
    - `texts.cantDiscardLixo()` quando `humanDiscard` é recusado com `cannot_discard_lixo_card`;
    - `texts.cantBater()` quando `humanBater` é recusado com `not_a_batida`.
  - **`view:seatsChanged(seats)`:** `seats[i] = { name, lives, out, turn }`. É chamado em `refreshSeats` e no começo de cada vez; `turn` é verdadeiro no assento da vez.
  - O Director não chama mais `seatLabel`.
  - **`ue/view.lua`:**
    - `humanTurn` → `opts.onTurn(turn)` e `hud.hint(texts.hint(turn))`;
    - `notice` → `hud.notice`;
    - `seatsChanged` → `hud.seats`.

- [ ] **Step 1: Escrever os testes** em `tests/test_director.lua`, usando o `setup` que já existe.

```lua
local function C(id, rank, suit) return { id = id, rank = rank, suit = suit } end
local function batidaHand()
  return { C(1001, 1, "S"), C(1002, 2, "S"), C(1003, 3, "S"), C(1004, 4, "H"), C(1005, 4, "D"),
           C(1006, 4, "C"), C(1007, 7, "C"), C(1008, 8, "C"), C(1009, 9, "C"), C(1010, 13, "D") }
end
local function phases(view)
  local out = {}
  for _, c in ipairs(view.calls) do if c.name == "humanTurn" then out[#out + 1] = c.args[1].phase end end
  return out
end

t.test("human_turn_phases_follow_the_round", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  t.eq(phases(view), { "wait", "draw" })
  t.ok(d:humanDraw("monte")); sch.pump()
  t.eq(view:last("humanTurn").args[1].phase, "discard")
  t.eq(type(view:last("humanTurn").args[1].canBater), "boolean")
  t.ok(d:humanDiscard(m.round.hands[1][1].id))
  t.eq(phases(view)[4], "wait")
end)
t.test("seats_changed_marks_turn", function()
  local d, view, sch = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  local s = view:last("seatsChanged").args[1]
  t.eq({ s[1].name, s[1].lives, s[1].out, s[1].turn, s[2].turn }, { "Alvesz", 5, false, true, false })
end)
t.test("refused_lixo_discard_shows_notice", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  m.round.lixo = { C(1001, 13, "D") }
  t.ok(d:humanDraw("lixo")); sch.pump()
  local ok, err = d:humanDiscard(1001)
  t.eq({ ok, err }, { nil, "cannot_discard_lixo_card" })
  t.eq(view:last("notice").args[1], "Essa carta veio do lixo: descarte outra")
end)
t.test("refused_bater_shows_notice", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  t.ok(d:humanDraw("monte")); sch.pump()
  m.round.hands[1] = { C(1001, 1, "S"), C(1002, 3, "H"), C(1003, 5, "D"), C(1004, 7, "C"), C(1005, 9, "S"),
                       C(1006, 11, "H"), C(1007, 13, "D"), C(1008, 2, "C"), C(1009, 6, "S"), C(1010, 10, "H") }
  local ok, err = d:humanBater()
  t.eq({ ok, err }, { nil, "not_a_batida" })
  t.eq(view:last("notice").args[1], "Ainda não dá para bater")
end)
t.test("human_bater_ends_round_with_lives_lost", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  t.ok(d:humanDraw("monte")); sch.pump()
  local r = m.round
  r.fromLixo = nil; r.hands[1] = batidaHand()
  t.ok(d:humanBater()); sch.pump()
  t.eq(r.result.seat, 1); t.eq(m.lives[1], 5); t.ok(m.lives[2] < 5)
  local p = phases(view); local sawOver = false
  for _, x in ipairs(p) do if x == "over" then sawOver = true end end
  t.ok(sawOver, "humanTurn over")
end)
t.test("reshuffle_notice_then_discard_prompt", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  m.round.monte = {}
  m.round.lixo = { C(1001, 2, "S"), C(1002, 3, "S"), C(1003, 4, "S") }
  t.ok(d:humanDraw("monte")); sch.pump()
  local st = {}
  for _, c in ipairs(view.calls) do if c.name == "status" then st[#st + 1] = c.args[1] end end
  t.eq(st[#st - 1], "O monte acabou: o lixo foi embaralhado")
  t.ok(startsWith(st[#st], "Sua vez: descarte"), st[#st])
end)
t.test("drawn_round_through_director_keeps_lives", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  m.round.monte = {}; m.round.lixo = { C(1001, 2, "S") }
  t.ok(d:humanDraw("monte")); sch.pump()
  t.eq(m.lives, { 5, 5, 5, 5 })
  local saw = false
  for _, c in ipairs(view.calls) do if c.name == "status" and c.args[1] == "Rodada empatada: ninguém perde vida" then saw = true end end
  t.ok(saw, "aviso de empate")
end)
t.test("elimination_notice_names_the_player", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  m.lives[2] = 1
  t.ok(d:humanDraw("monte")); sch.pump()
  m.round.fromLixo = nil; m.round.hands[1] = batidaHand()
  t.ok(d:humanBater()); sch.pump()
  local saw = false
  for _, c in ipairs(view.calls) do if c.name == "status" and c.args[1] == "Zé saiu da mesa" then saw = true end end
  t.ok(saw, "aviso de eliminação")
end)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `python3 tests/run.py test_director`
Expected: os testes novos falham: `humanTurn` e `notice` nunca são chamados, e `seatsChanged` é nil.

- [ ] **Step 3: Implementar no Director** as chamadas da Interface, depois `view.lua`/`hud.lua` como em Files.

- [ ] **Step 4: Rodar e ver passar**

Run: `python3 tests/run.py`
Expected: `OK 107 testes`

- [ ] **Step 5: Conferir no jogo.** Entre pelo menu e jogue uma vez (comprar e descartar).

  Expected: a linha de status mostra `Sua vez: descarte uma carta`, os rótulos de assento continuam certos e o log não tem `erro`.

- [ ] **Step 6: Commit**

```bash
git add Scripts/cacheta/director.lua Scripts/cacheta/ue/view.lua Scripts/cacheta/ue/hud.lua tests/test_director.lua tests/fakeview.lua
git commit -m "feat: diretor avisa a vez do jogador, recusas e assentos"
```

---

### Task 4: Cartas na mão dos personagens

**Files:**
- Create: `Scripts/cacheta/handfan.lua`, `tests/test_handfan.lua`, `Scripts/cacheta/ue/sounds.lua`
- Modify: `Scripts/cacheta/ue/cardview.lua`: `hold`, escala base e `faceFix`.
- Modify: `Scripts/cacheta/ue/view.lua`: leque em todas as mãos, pilhas nas âncoras e sons.
- Modify: `Scripts/cacheta/ue/host.lua`:
  - `tbl.seats[i].mesh` em todos os assentos;
  - `tbl.monte`, `tbl.lixo` e `tbl.vira` passam a vir de `deck.StackAnchor`, `DiscardAnchor` e `ViraAnchor`;
  - saem `BOT_HAND_*`, `seats[i].hand` e os offsets de pilha da fase 1.
- Delete: `Scripts/cacheta/fan.lua`, `Scripts/cacheta/fan_data.lua`, `tests/test_fan.lua`
- Modify: `tests/fakeue.lua`: o deck falso ganha `StackAnchor`, `DiscardAnchor` e `ViraAnchor`, e os personagens o socket de `gamerefs.hand.socket`, para os testes do host seguirem passando.

**Interfaces:**
- Consumes: `gamerefs.hand`, `gamerefs.card` e `gamerefs.sounds` (Tarefa 1); `View:focus` (Tarefa 2).
- Produces:
  - **`handfan`:**
    - `handfan.angles(n, hand) -> number[]`: o ângulo de cada carta, no eixo `hand.fanAxis`.
    - `handfan.slots(n, hand) -> { {loc, rot}, ... }`: transforms relativos ao socket, da esquerda para a direita.
    - `handfan.lifted(xf, hand) -> xf`: a carta sobe `hand.lift` no eixo `hand.liftAxis`.
  - **`cardview.hold(card, mesh, socket, slotXf, faceUp, seconds)`:** solta a carta, anima até o socket composto com o slot (em espaço do mundo), prende com `K2_AttachToComponent(mesh, FName(socket), 1, 1, 1, true)` (KeepWorld) e aplica `gamerefs.card.scale` e `faceFix`.
  - **`sounds`:** `sounds.init(deck)` e `sounds.play(kind)`, com `kind` em `"shuffle"|"deal"|"play"`.
    - `shuffle` toca no início da rodada e no monte embaralhado;
    - `deal` toca a cada 3 cartas distribuídas;
    - `play` toca a cada descarte.

**Algoritmo de partida do `handfan`.** É a hipótese inicial; o teste com as cartas do Truco decide.

```
step = n > 1 and min(cfg.FanAngleMultiplier, hand.maxSpread / (n - 1)) or 0
angles[i] = n == 1 and cfg.SingleCardYaw or ((i - 1) - (n - 1) / 2 + cfg.FanAngleStartIndexOffset) * step
slot i: rot = cfg.RotationOffset composto com a rotação de angles[i] no eixo fanAxis
        loc = (frente = n == 1 and SingleCardForwardOffset or MultiCardForwardOffset, girada pelo mesmo ângulo)
              + (0, 0, (i - 1) * PerCardZOffset) - PostFanSubtractOffset
```

Se `matches_truco_three_cards` falhar, ajuste eixo, sinal e ordem de composição às 3 medidas da Tarefa 1 e registre a regra no ledger.

- [ ] **Step 1: Escrever `tests/test_handfan.lua`**

```lua
local t = require("t"); local handfan = require("cacheta.handfan"); local g = require("cacheta.ue.gamerefs")
local function near(a, b, eps) return math.abs(a - b) <= eps end

t.test("ten_cards_fan_is_symmetric_and_capped", function()
  local a = handfan.angles(10, g.hand)
  for i = 1, 5 do t.ok(near(a[i] + a[11 - i], a[1] + a[10], 1e-6), "simetria " .. i) end
  t.ok(a[10] - a[1] <= g.hand.maxSpread + 1e-6, "abertura")
  t.ok(a[1] < a[2], "da esquerda para a direita")
end)
t.test("single_card_uses_single_card_yaw", function()
  t.eq(handfan.angles(1, g.hand), { g.hand.cfg.SingleCardYaw })
end)
t.test("lifted_moves_only_along_lift_axis", function()
  local s = handfan.slots(9, g.hand)[5]
  local l = handfan.lifted(s, g.hand)
  t.ok(near(l.loc[g.hand.liftAxis] - s.loc[g.hand.liftAxis], g.hand.lift, 1e-6), "sobe")
end)
-- Só se a Tarefa 1 mediu trucoThree; se não mediu, este teste não é escrito e o ledger diz por quê.
t.test("matches_truco_three_cards", function()
  local got = handfan.slots(3, g.hand)
  for i = 1, 3 do
    local w, s = g.hand.trucoThree[i], got[i]
    for _, k in ipairs({ "X", "Y", "Z" }) do t.ok(near(s.loc[k], w.loc[k], 0.5), ("carta %d loc.%s"):format(i, k)) end
    for _, k in ipairs({ "Pitch", "Yaw", "Roll" }) do t.ok(near(s.rot[k], w.rot[k], 1), ("carta %d rot.%s"):format(i, k)) end
  end
end)
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `python3 tests/run.py test_handfan`
Expected: `FALHOU test_handfan.lua::<carregar>: module 'cacheta.handfan' not found`

- [ ] **Step 3: Implementar `handfan`.** Depois implemente `cardview.hold`, `sounds`, o `host` com as âncoras e o `view`:
  - todos os assentos usam `hold` no mesh do personagem;
  - a sua mão fica de face, e a dos bots de costas;
  - no modo só de bots, o assento 1 também usa o mesh do seu personagem; o `botAnchor` sai.
  - Apague `fan.lua`, `fan_data.lua` e `test_fan.lua`.

- [ ] **Step 4: Rodar e ver passar**

Run: `python3 tests/run.py`
Expected: `OK 107 testes` (−4 de `test_fan`, +4 de `test_handfan`; `OK 106 testes` se `trucoThree` faltar).

- [ ] **Step 5: Conferir no jogo.** Entre pelo menu e capture:
  - `f2_t4_hand`: a sua mão com Espaço, ou pelo console se o Espaço ainda não está ligado;
  - `f2_t4_bots`: os três leques de costas, do tamanho das cartas do Truco;
  - `f2_t4_piles`: o monte, o lixo e a vira nas âncoras;
  - `f2_t4_ten`: 10 cartas na sua mão logo depois de comprar.

  Expected: as cartas estão nas mãos, nenhuma atravessa a mão ou o rosto, e o log não tem `erro`.

- [ ] **Step 6: Commit**

```bash
git add -A Scripts/cacheta tests
git commit -m "feat: cartas na mão dos personagens, no leque e na escala do jogo"
```

---

### Task 5: Câmera do assento, Espaço e entrada final

**Files:**
- Create: `Scripts/cacheta/ue/look.lua`
- Modify: `Scripts/cacheta/ue/host.lua`: a câmera segue `gamerefs.camera`; saem `takeCamera` e o `CameraActor`.
- Modify: `Scripts/cacheta/ue/input.lua`:
  - com `gamerefs.input == "hooks"`, ganchos em `TrucoSelectPreviousCard`, `TrucoSelectNextCard` e `TrucoConfirmSelectedCard` chamam `controls:press`; senão, teclas;
  - Espaço chama `look.toggle()`;
  - o cursor segue `gamerefs.mouse`.
- Modify: `Scripts/cacheta/game.lua`, `tests/test_input.lua`, `tests/fakeue.lua`:
  - `pc.down[nome]` alimenta `IsInputKeyDown`;
  - `RegisterHook` falso guarda as funções;
  - `pc.Pawn` tem `BP_OnTrucoLookingAtHandChanged`, que grava a chamada;
  - `pc:ClientSetViewTargetToSeatCamera` grava a chamada, e o `SpawnActor` do mundo falso sai.

**Interfaces:**
- Consumes: `controls:press` (Tarefa 2); `gamerefs.camera`, `look`, `input`, `keys` e `mouse` (Tarefa 1).
- Produces:
  - **`look`:** `look.set(on)`, `look.toggle()`, `look.isOn() -> bool` e `look.reset()` (chamado no `game.stop`).
    - Com `look == "event"`, chama `pawn:BP_OnTrucoLookingAtHandChanged(on)`.
    - Com `native`, segue o estado por gancho em `RouteLookAtCardsInput` e `pc:IsTrucoLookingAtHand()`.
  - **`input.setCursor(on)`:** com `mouse == "whileLooking"`, o cursor só aparece com `look.isOn()`.

- [ ] **Step 1: Escrever os testes** em `tests/test_input.lua`. Escreva só os do ramo que a Tarefa 1 escolheu.
  - `arrows_and_enter_reach_controls`:
    - `keys`: `pc.down[keys.right] = true` e avançar 0,1 s produzem uma chamada `press("right")`; com `keys.confirm`, `press("confirm")`.
    - `hooks`: chamar a função guardada de `TrucoSelectNextCard` produz `press("right")`.
  - `shift_arrow_moves_card`: com `keys.shift` e `keys.left` apertados, sai `press("moveLeft")` e não `press("left")`.
  - `space_toggles_look`:
    - `event`: dois toques em `keys.look` gravam `BP_OnTrucoLookingAtHandChanged(true)` e depois `(false)` no pawn.
    - `native`: o gancho de `RouteLookAtCardsInput` muda `look.isOn()`.
  - `space_after_pause_still_toggles_look`: um toque de Espaço com a pausa aberta não grava nada. Depois que a pausa fecha, um toque grava `true`, e o cursor segue `gamerefs.mouse`.
  - `mouse_drag_reorders`: apertar o botão sobre a carta 1 e soltar sobre a carta 3 (alvos falsos em `input.setCandidates`) produz `drag`.

- [ ] **Step 2: Rodar e ver falhar**

Run: `python3 tests/run.py test_input`
Expected: os novos falham (`module 'cacheta.ue.look' not found` ou nenhuma chamada gravada).

- [ ] **Step 3: Implementar** `look`, `input`, a câmera no `host` e a ligação no `game.lua`. No `game.stop`, chame `look.reset()` antes de tirar o cursor.

- [ ] **Step 4: Rodar e ver passar**

Run: `python3 tests/run.py`
Expected: `OK <n> testes` (o anterior + 5).

- [ ] **Step 5: Conferir no jogo**, com teclas reais (confira antes se o usuário não está no PC).
  - Entre pelo menu e capture `f2_t5_seat`: a vista do assento, igual à `f2_q1_seat`.
  - Aperte Espaço (`f2_t5_look`: o personagem olha a mão) e Espaço de novo.
  - Esc, Esc, e Espaço outra vez: funciona.
  - Jogue uma vez só com setas e Enter, e outra só com o mouse.

  Expected: todas as capturas como descrito, e o log sem `erro`.

- [ ] **Step 6: Commit**

```bash
git add Scripts/cacheta/ue/look.lua Scripts/cacheta/ue/host.lua Scripts/cacheta/ue/input.lua Scripts/cacheta/game.lua tests/test_input.lua tests/fakeue.lua
git commit -m "feat: câmera do assento e Espaço para olhar a mão"
```

---

### Task 6: Truco fora de vista, entrada sem piscar, pausa e saída por troca de mapa

**Files:**
- Create: `Scripts/cacheta/ue/pausemenu.lua`, `tests/test_pausemenu.lua`
- Modify: `Scripts/cacheta/ue/host.lua`:
  - fade preto do primeiro poll com PC até a mesa pronta;
  - esconder o Truco uma vez, no escuro;
  - tirar o `IMC_Truco` se `gamerefs.trucoContext.remove`, e devolvê-lo em `host.release()`;
  - gancho dos balões se `gamerefs.bubbles == "hideOnBeginPlay"`;
  - `host.onLeave(fn)`.
- Modify: `Scripts/main.lua`:
  - o vigia deixa de chamar `hideTruco`;
  - com `leave == "loadmap"`, o vigia sai e `host.onLeave(game.stop)` fica no lugar;
  - com `watch`, o vigia fica só para a mesa sumida.
- Modify: `Scripts/cacheta/game.lua`: `stop` chama `pausemenu.restore()` e `host.release()`; `start` chama `pausemenu.apply()` quando a mesa fica pronta.
- Modify: `tests/test_host.lua`, `tests/fakeue.lua`:
  - `pc.PlayerCameraManager` falso grava `StartCameraFade`;
  - `EnhancedInputLocalPlayerSubsystem` falso grava `Remove`/`AddMappingContext`;
  - `RegisterLoadMapPreHook` falso guarda a função.

**Interfaces:**
- Consumes: `texts.pauseText` (Tarefa 2); `gamerefs.trucoContext`, `bubbles`, `bubbleClass`, `pause`, `loading` e `leave` (Tarefa 1).
- Produces:
  - **`host`:** `host.onLeave(fn)` (fn roda uma vez por partida, antes de o mapa sair) e `host.release()` (devolve o contexto do Truco e solta o fade; idempotente).
  - **`pausemenu`:** `pausemenu.apply()` troca, nos campos `gamerefs.pause.fields` do VM `gamerefs.pause.vm`, cada texto por `texts.pauseText(texto)` e guarda o original. `pausemenu.restore()` devolve os originais.

- [ ] **Step 1: Escrever os testes**
  - `test_host.lua`:
    - `entry_holds_black_until_ready`: a primeira chamada de `StartCameraFade` é `(1, 1, 0, ..., true)` antes da mesa pronta, e a última é `(1, 0, 0.5, ...)` depois.
    - `truco_context_removed_at_ready_and_restored_on_release`: `RemoveMappingContext` acontece uma vez na entrada e `AddMappingContext` uma vez em `host.release()`. Com `remove == false`, nenhum dos dois acontece.
    - `map_change_stops_the_match_before_unload`: com `leave == "loadmap"`, chamar a função guardada do `RegisterLoadMapPreHook` roda o `fn` de `host.onLeave` uma vez, e uma segunda troca de mapa não o roda de novo.
  - `test_pausemenu.lua`:
    - `pause_texts_swapped_and_restored`: com o VM falso `{ exitLabel = "SAIR DO TUTORIAL" }` e `gamerefs.pause = { vm = "VM", fields = { "exitLabel" } }`, `apply()` deixa `"SAIR DA PARTIDA"` e `restore()` volta a `"SAIR DO TUTORIAL"`.

- [ ] **Step 2: Rodar e ver falhar**

Run: `python3 tests/run.py test_host test_pausemenu`
Expected: os novos falham (nenhum fade gravado, `module 'cacheta.ue.pausemenu' not found`).

- [ ] **Step 3: Implementar.** Não use `NotifyOnNewObject` (Global Constraints). O gancho dos balões é `RegisterHook("<bubbleClass>:ReceiveBeginPlay", post)`, registrado quando a mesa fica pronta.

- [ ] **Step 4: Rodar e ver passar**

Run: `python3 tests/run.py`
Expected: `OK <n> testes` (o anterior + 4).

- [ ] **Step 5: Conferir no jogo**
  1. Entre pelo menu capturando a cada 0,5 s (`f2_t6_entry_*`). Expected: carregamento → preto → mesa da Cacheta, sem nenhum quadro do tutorial.
  2. Aperte E real 10 vezes (`f2_t6_e`). Expected: nenhum balão.
  3. Esc (`f2_t6_pause`). Expected: `SAIR DA PARTIDA`.
  4. Saia com SAIR → confirmar. Expected: no log, `partida encerrada` antes do menu e nenhuma carta no menu (`f2_t6_menu`).

- [ ] **Step 6: Commit**

```bash
git add Scripts/cacheta/ue/pausemenu.lua Scripts/cacheta/ue/host.lua Scripts/main.lua Scripts/cacheta/game.lua tests/test_host.lua tests/test_pausemenu.lua tests/fakeue.lua
git commit -m "feat: entrada sem piscar, Truco desligado e saída pela pausa"
```

---

### Task 7: HUD do jogo

**Files:**
- Modify: `Scripts/cacheta/ue/hud.lua`: reescrito pelo `gamerefs.hud`; sai todo o texto 3D.
- Create: `tests/test_hud.lua`
- Modify: `tests/fakeue.lua`:
  - `WidgetBlueprintLibrary:Create` falso devolve um widget com o VM falso de `gamerefs.hud.vm`, que grava `Set*Value`, ou com TextBlocks falsos que gravam `SetText`;
  - `AddToViewport` e `RemoveFromParent` são gravados.

**Interfaces:**
- Consumes: `gamerefs.hud` (Tarefa 1); as chamadas de `view.lua` (Tarefas 2 e 3).
- Produces: `hud.init(tbl)`, `hud.seats(seats)`, `hud.status(text)`, `hud.hint(text|nil)`, `hud.notice(text)` e `hud.clear()`.
  - `notice` fica `NOTICE_SECONDS = 2.5` s e depois volta a vazio.
  - `init` aplica `fields.hide`.
  - Para `kind = "own"`, o mesmo contrato vale com `SetText` nos TextBlocks de `fields`.

- [ ] **Step 1: Escrever `tests/test_hud.lua`**
  - `seats_fill_the_seat_fields`: `hud.seats({ {name="Você", lives=5, out=false, turn=true}, ... })` grava o nome em `fields.seatName[1]`, as vidas em `fields.seatLives[1]` (número, ou texto `"5 vidas"`, conforme `livesAs`) e `true` em `fields.seatTurn[1]`. Um assento `out` mostra `texts.out(name)` no nome.
  - `status_hint_notice_fill_their_fields`: cada chamada grava no seu campo; `hint(nil)` grava `""`.
  - `notice_clears_after_seconds`: depois de `fakeue.advance(ue, 2.6)`, o campo de aviso é `""`.
  - `init_hides_other_mode_parts_and_clear_removes_widget`: cada par de `fields.hide` é gravado; `clear()` grava `RemoveFromParent`.

- [ ] **Step 2: Rodar e ver falhar**

Run: `python3 tests/run.py test_hud`
Expected: falham, porque o `hud` atual cria `TextRenderActor`.

- [ ] **Step 3: Implementar o `hud`** pelo contrato, com `pcall` em cada chamada ao VM. Um campo que falha vai para o log uma vez só.

- [ ] **Step 4: Rodar e ver passar**

Run: `python3 tests/run.py`
Expected: `OK <n> testes` (o anterior + 4).

- [ ] **Step 5: Conferir no jogo.** Entre pelo menu e capture:
  - `f2_t7_draw`: sua vez de comprar, com status e dica;
  - `f2_t7_bot`: a vez de um bot, com o assento realçado;
  - `f2_t7_notice`: o aviso de recusa;
  - `f2_t7_batida`: a batida.

  Expected: nenhum texto 3D na mesa, nada do HUD de outro modo, os acentos certos e o log sem `erro`.

- [ ] **Step 6: Commit**

```bash
git add Scripts/cacheta/ue/hud.lua tests/test_hud.lua tests/fakeue.lua
git commit -m "feat: HUD da Cacheta no HUD do jogo"
```

---

### Task 8: TV, console, imagem do bloco, log e acabamento

**Files:**
- Create: `Scripts/cacheta/ue/tv.lua`, `Scripts/cacheta/logpath.lua`, `tests/test_logpath.lua`, `Scripts/cacheta/players.lua`, `tests/test_players.lua`, `assets/cacheta_tile.png`
- Modify: `Scripts/main.lua`: `consolekeys.release("F10")` ao carregar, com o log `F10 fora do console da Unreal (TV do bar)`.
- Modify: `Scripts/cacheta/game.lua`:
  - saem `consolekeys.release` e `restore` da partida;
  - nomes via `players.botName`;
- Modify: `Scripts/cacheta/ue/consolekeys.lua`: `restore()` não faz nada se nada foi tirado.
- Modify: `Scripts/cacheta/ue/input.lua`: com `tv == "call"`, a tecla F10 na partida chama `tv.toggle()`.
- Modify: `Scripts/cacheta/ue/log.lua`: o caminho vem de `logpath.fromSource(debug.getinfo(1, "S").source)`.
- Modify: `Scripts/cacheta/ue/menu.lua`:
  - imagem do bloco por `ImportFileAsTexture2D` se `menuImage == "import"`;
  - o Enter do seletor só é lido com o seletor aberto;
  - o PC fica guardado.
- Modify: `Scripts/cacheta/ue/host.lua`: `StartTrucoTutorialMatch` dentro de `pcall`; uma falha ou o timeout limpam `entering` e chamam `onFail`.
- Modify: `Scripts/cacheta/ue/view.lua`: no início da rodada, até `PLACE_PER_STEP = 24` cartas posicionadas por quadro.
- Modify: `Scripts/cacheta/ue/cardview.lua`: o `KismetMathLibrary` fica guardado.
- Modify: `tests/test_host.lua`

**Interfaces:**
- Consumes: `gamerefs.tv` e `menuImage` (Tarefa 1).
- Produces:
  - `logpath.fromSource(source: string) -> string`: o `Cacheta.log` fica na pasta `ue4ss`, acima de `Mods`.
  - `players.botName(raw: string|nil, i: integer) -> string`: um nome vazio ou só com espaços vira `config.BOT_NAMES[i - 1]`, ou `"Bot " .. i`.
  - `tv.toggle()`: abre com `OpenPanel()` ou fecha com `ClosePanel()`, conforme `IsPanelExpanded()`.

- [ ] **Step 1: Escrever os testes**

```lua
-- tests/test_logpath.lua
local t = require("t"); local logpath = require("cacheta.logpath")
t.test("log_path_sits_in_the_ue4ss_folder", function()
  t.eq(logpath.fromSource("@E:\\g\\Win64\\ue4ss\\Mods\\Cacheta\\Scripts\\cacheta\\ue\\log.lua"), "E:/g/Win64/ue4ss/Cacheta.log")
  t.eq(logpath.fromSource("@D:/x/ue4ss/Mods/Cacheta/Scripts/cacheta/ue/log.lua"), "D:/x/ue4ss/Cacheta.log")
end)
```

```lua
-- tests/test_players.lua
local t = require("t"); local players = require("cacheta.players")
t.test("empty_seat_name_falls_back", function()
  t.eq({ players.botName(nil, 2), players.botName("", 2), players.botName("  ", 3), players.botName("Bete", 2), players.botName(nil, 9) },
       { "Zé", "Zé", "Cida", "Bete", "Bot 9" })
end)
```

Em `tests/test_host.lua`, `start_failure_leaves_cacheta_startable`: com `StartTrucoTutorialMatch` dando erro, `host.enter` chama `onFail` uma vez, e um segundo `host.enter` (agora sem erro) chega à mesa pronta.

- [ ] **Step 2: Rodar e ver falhar**

Run: `python3 tests/run.py test_logpath test_players test_host`
Expected: `module 'cacheta.logpath' not found`, `module 'cacheta.players' not found`, e o teste do host fica preso em `entering`.

- [ ] **Step 3: Implementar** tudo o que está em Files.

  A arte do bloco:
  1. Na mesa já final, esconda o HUD pelo console.
  2. Capture a vista do assento com `shot.ps1 -Width 2560`.
  3. Recorte, com `System.Drawing`, no tamanho da imagem do bloco do 21 da Bete (`tBetejack`, lida com `Blueprint_GetSizeX`/`Y`).
  4. Salve em `assets/cacheta_tile.png`.

- [ ] **Step 4: Rodar e ver passar**

Run: `python3 tests/run.py`
Expected: `OK <n> testes` (o anterior + 3).

- [ ] **Step 5: Conferir no jogo**
  1. Capture o seletor (`f2_t8_tile`). Expected: o bloco com a imagem nova.
  2. Na mesa, aperte F10 real (`f2_t8_tv`), e F10 de novo. Expected: a TV abre e fecha, e a partida segue.
  3. No menu, aperte F10 (`f2_t8_tv_menu`). Expected: a TV abre, não o console.
  4. Expected: o log `Cacheta.log` continua no mesmo lugar.

- [ ] **Step 6: Commit**

```bash
git add -A Scripts assets tests
git commit -m "feat: F10 na TV do bar, imagem do bloco e acabamento"
```

---

### Task 9: Entrega: roteiro "parece oficial" no jogo

**Files:**
- Modify: `docs/notes/spike-fase2.md`: seção "Entrega", com o roteiro abaixo e as capturas.

**Interfaces:**
- Consumes: tudo.
- Produces: o mod da fase 2 conferido, com o `mods.txt` final (`Cacheta : 1`, `CachetaDev : 0`).

- [ ] **Step 1: Suíte**

Run: `python3 tests/run.py`
Expected: `OK <n> testes`, sem falha.

- [ ] **Step 2: Partida até o fim**
  - Entre pelo menu e jogue uma rodada inteira com teclas reais (confira antes se o usuário não está no PC).
  - Depois, pelo console, rode uma partida só de bots com `game.start{ botsOnly = true, lives = 1 }` até `venceu a Cacheta!`, e confira a volta ao menu.

  Expected: o log mostra `partida: vencedor`, depois `partida encerrada` e depois `host: voltando ao menu`, sem nenhuma linha `erro`.

- [ ] **Step 3: Os 9 critérios do spec**, um por um, com captura `f2_t9_cN`.
  - Para o critério 6, toque os sons e confira pelo log que `sounds.play` não falhou. O usuário confirma de ouvido.
  - Expected: cada critério cumprido. Um critério que falhar volta para a tarefa dona, com teste novo.

- [ ] **Step 4: Estado final**
  - `CachetaDev : 0`.
  - O jogo fechado pelo PID anotado.
  - Nenhum dump novo em `ue4ss/`.
  - `cmp` do `Onboarding_v1.sav` com o backup `SaveGames.bak-fase2`, igual.
  - A seleção do menu de volta à do usuário (Sinuca).

- [ ] **Step 5: Commit**

```bash
git add docs/notes/spike-fase2.md
git commit -m "docs: entrega da fase 2 conferida no jogo"
```
