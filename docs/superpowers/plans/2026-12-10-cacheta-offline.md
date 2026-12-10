# Cacheta Offline com Bots: Plano de Implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** jogar uma partida completa de Cacheta (você + 3 bots) dentro do Capote, iniciada pelo bloco Cacheta do seletor de modos.

**Architecture:** um mod UE4SS em Lua com dois andares. Embaixo, um núcleo de regras puro (nenhuma chamada da Unreal), testado fora do jogo com lupa/Lua 5.4. Em cima, uma camada de apresentação que reaproveita atores do próprio jogo: mesa, personagens, `ACapoteBetejackCardActor` e o leque do armário. O `director` liga os dois andares pela interface `View`.

**Tech Stack:** UE4SS experimental 4.0.0 (Lua 5.4) no Capote 2.0.4 (UE 5.8); Python 3.14 + lupa 2.8 para os testes; git.

**Spec:** `docs/superpowers/specs/2026-12-10-cacheta-offline-design.md`

## Global Constraints

- **Raiz do repositório e do mod:** `E:\steam\steamapps\common\Capote\Capote\Binaries\Win64\ue4ss\Mods\Cacheta\`. Todo caminho abaixo é relativo a ela.
- **Carregamento:** o UE4SS carrega `Scripts/main.lua`, e `require("cacheta.x")` resolve para `Scripts/cacheta/x.lua`.
- **Núcleo puro:** os módulos em `Scripts/cacheta/` fora de `ue/` e fora de `game.lua` não chamam nenhuma global do UE4SS (`FindFirstOf`, `LoadAsset`, `ExecuteWithDelay`, `StaticFindObject`…). Eles precisam rodar no lupa.
- **Game thread:** toda chamada à Unreal roda na game thread (`ExecuteInGameThread`), e todo objeto guardado é checado com `IsValid()` antes de usar.
- **Cartas:** `Card = { id, rank, suit }`.
  - `rank` vai de 1 a 13 (A=1, J=11, Q=12, K=13).
  - `suit` é `"C"` paus, `"D"` ouros, `"H"` copas ou `"S"` espadas.
  - `id` é estável na partida.
- **Asset da carta:** `/Game/0_Game/Betejack/Data/Cards/<Clubs|Diamonds|Hearts|Spades>/DA_Card_<A|2..10|J|Q|K>_<Suit>.DA_Card_<A|2..10|J|Q|K>_<Suit>`.
- **`Scripts/cacheta/config.lua`:** `PLAYERS=4`, `DECKS=2`, `HAND_SIZE=9`, `LIVES=5`, `MAX_WILDS_PER_MELD=1`, `LIVES_LOST_NORMAL=1`, `LIVES_LOST_TEN=2`, `BOT_DELAY=0.9`, `BOT_NAMES={"Zé","Cida","Tião"}`.
- **Textos:** os visíveis são exatamente os da seção "Textos" do spec. Os arquivos são UTF-8; nunca reescreva `.lua` com `Get-Content`/`Set-Content` do PowerShell, que corrompe os acentos.
- **Arquivos do jogo:** não altere paks nem arquivos do jogo, só `ue4ss/Mods/`. Antes do primeiro uso do tutorial do Truco, faça backup de `%LOCALAPPDATA%\Capote\Saved\SaveGames`.
- **Processos:** encerre só o processo do jogo que a própria sessão abriu.
- **Testes:**
  - Rode, na raiz, `python3 tests/run.py` para todos ou `python3 tests/run.py test_melds` para um arquivo.
  - No fim a saída é `OK <n> testes`, ou `FALHOU <k> de <n>` com código de saída 1.
- **Testes no jogo:**
  - Ative `CachetaDev : 1` em `..\mods.txt`.
  - Mande Lua com `cat tools/prelude.lua <script> | tools/run.sh`.
  - Capture a tela com `powershell -File tools/shot.ps1 -Name <nome>`, que gera `tools/shots/<nome>.png`.
- **Log:** tudo do mod vai para `E:\steam\steamapps\common\Capote\Capote\Binaries\Win64\ue4ss\Cacheta.log` via `require("cacheta.ue.log")(msg)` (Tarefa 2), com hora `%H:%M:%S`.
- **Commits:** terminam com a linha `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Sair no meio da partida** (F10, ou Esc → sair): tudo para, sem erro repetido no log, e o menu volta com o bloco Cacheta. Testes: Tarefa 7 `director_stop_silences_everything`; Tarefa 11, roteiro no jogo, passos F10 e Esc.
2. **B, F10 e cliques fora da partida** (no menu ou no Truco normal): não fazem nada. Teste: Tarefa 9 `inactive_controls_ignore_everything`.
3. **Ação humana na vez de um bot ou durante uma animação:** é recusada sem estragar o estado. Testes: Tarefa 7 `human_action_on_bot_turn_is_refused` e `human_action_while_busy_is_refused`.
4. **Monte acaba no meio da rodada:** o lixo, menos o topo, vira o monte. Sem cartas nem assim, a rodada empata e ninguém perde vida. Testes: Tarefa 4 `empty_monte_reshuffles_lixo_but_top` e `no_cards_left_draws_round`.
5. **Ás alto ou baixo e carta do valor do coringa usada como ela mesma:** Q-K-A vale, K-A-2 não vale, e 4♥-5♥-6♥ vale com o coringa 5. Teste: Tarefa 3 `ace_high_low_and_natural_coringa`.

---

### Task 1: Repositório, runner de testes e baralho

**Files:**
- Create: `.gitignore`, `tests/run.py`, `tests/t.lua`, `tests/test_cards.lua`
- Create: `Scripts/cacheta/config.lua`, `Scripts/cacheta/rng.lua`, `Scripts/cacheta/cards.lua`
- Create: `tools/run.sh`, `tools/shot.ps1`, copiados de `C:\Users\joaor\AppData\Local\Temp\claude\s\343498454209\scratchpad\` (troque a pasta de saída do `shot.ps1` para `tools/shots/`)

**Interfaces:**
- Produces:
  - `t.test(name, fn)`, `t.eq(actual, expected, msg?)` (comparação profunda; a mensagem mostra os dois valores serializados) e `t.ok(v, msg?)`.
  - `config`: a tabela das Global Constraints.
  - `rng.new(seed: integer) -> rand`, onde `rand(n)` devolve um inteiro em 1..n (xorshift32, determinístico).
  - `cards.newShoe(decks) -> Card[]`: ordenado, com ids de 1 a 52·decks.
  - `cards.shuffle(list, rand) -> list`: Fisher–Yates no próprio lugar.
  - `cards.hand("10H QD AS") -> Card[]`: só para testes, com ids a partir de 1001.
  - `cards.assetPath(card) -> string`.
  - `cards.rankLabel(rank) -> "A"|"2".."10"|"J"|"Q"|"K"`.
  - `cards.nextRank(rank) -> rank`.

- [ ] **Step 1:** `git init`. O `.gitignore` ignora `tools/shots/`, `__pycache__/` e `*.log`. Instale com `python3 -m pip install lupa==2.8`. Esperado: `python3 -c "import lupa.lua54"` sai sem erro.
- [ ] **Step 2:** Escreva `tests/t.lua` e `tests/run.py`.
  - O runner cria um `lupa.lua54.LuaRuntime(encoding="utf-8")` novo por arquivo `tests/test_*.lua`, filtrado pelos nomes passados em argv.
  - Antes de executar o arquivo, ele prefixa `package.path` com `Scripts/?.lua;tests/?.lua;`.
  - Cada teste registrado roda com `pcall`, e o runner imprime `ok  arquivo::nome` ou `FALHOU arquivo::nome: erro`.
  - O total e o código de saída seguem as Global Constraints.
- [ ] **Step 3:** Escreva o teste que falha, `tests/test_cards.lua`:

```lua
local t = require("t"); local cards = require("cacheta.cards"); local rng = require("cacheta.rng")
t.test("shoe_has_104_cards_two_of_each", function()
  local s = cards.newShoe(2); t.eq(#s, 104)
  local seen, ids = {}, {}
  for _, c in ipairs(s) do local k = c.rank .. c.suit; seen[k] = (seen[k] or 0) + 1; ids[c.id] = true end
  for _, n in pairs(seen) do t.eq(n, 2) end
  for i = 1, 104 do t.ok(ids[i]) end
end)
t.test("shuffle_is_deterministic_per_seed", function()
  local a = cards.shuffle(cards.newShoe(2), rng.new(7)); local b = cards.shuffle(cards.newShoe(2), rng.new(7))
  local c = cards.shuffle(cards.newShoe(2), rng.new(8))
  t.eq(a[1].id .. "," .. a[10].id, b[1].id .. "," .. b[10].id); t.ok(a[1].id ~= c[1].id or a[2].id ~= c[2].id)
end)
t.test("rng_stays_in_range_and_covers_it", function()
  local r, hit = rng.new(1), {}
  for _ = 1, 1000 do local v = r(6); t.ok(v >= 1 and v <= 6); hit[v] = true end
  for v = 1, 6 do t.ok(hit[v]) end
end)
t.test("asset_paths", function()
  t.eq(cards.assetPath({ rank = 1, suit = "S" }), "/Game/0_Game/Betejack/Data/Cards/Spades/DA_Card_A_Spades.DA_Card_A_Spades")
  t.eq(cards.assetPath({ rank = 10, suit = "H" }), "/Game/0_Game/Betejack/Data/Cards/Hearts/DA_Card_10_Hearts.DA_Card_10_Hearts")
  t.eq(cards.assetPath({ rank = 12, suit = "D" }), "/Game/0_Game/Betejack/Data/Cards/Diamonds/DA_Card_Q_Diamonds.DA_Card_Q_Diamonds")
end)
t.test("hand_parser_and_ranks", function()
  local h = cards.hand("10H QD AS")
  t.eq({ h[1].rank, h[2].rank, h[3].rank }, { 10, 12, 1 }); t.eq({ h[1].suit, h[2].suit, h[3].suit }, { "H", "D", "S" })
  t.eq(cards.nextRank(13), 1); t.eq(cards.nextRank(1), 2); t.eq(cards.rankLabel(11), "J")
end)
```

- [ ] **Step 4:** Rode `python3 tests/run.py test_cards`. Esperado: `FALHOU` com "module 'cacheta.cards' not found".
- [ ] **Step 5:** Implemente `config.lua`, `rng.lua` e `cards.lua` com as interfaces acima. O xorshift32 usa máscara `& 0xFFFFFFFF`, e o seed 0 vira 1.
- [ ] **Step 6:** Rode `python3 tests/run.py`. Esperado: `OK 5 testes`.
- [ ] **Step 7:** Copie `run.sh` e `shot.ps1` para `tools/`. Depois commit: `git add -A && git commit -m "feat: repositório, runner de testes e baralho"`.

### Task 2: Spike da mesa, das cartas e da volta ao menu (no jogo)

O objetivo é escolher onde a partida acontece e entregar `host.lua`. Limite: uma sessão de trabalho. Se nenhum candidato passar, pare e reporte ao usuário com as capturas.

**Files:**
- Create: `tools/prelude.lua`, `Scripts/cacheta/ue/log.lua`, `Scripts/cacheta/ue/host.lua`, `docs/notes/spike-mesa.md`
- Modify: `..\mods.txt` (`CachetaDev : 1`)

**Interfaces:**
- Produces:
  - `Xf = { loc = {X,Y,Z}, rot = {Pitch,Yaw,Roll} }`: uma tabela simples, não um FTransform.
  - `host.enter(onReady: fun(tbl: Table))`: leva o jogador à mesa e chama `onReady` na game thread quando nenhuma outra lógica está distribuindo cartas.
  - `host.leave()`: volta ao menu principal.
  - `host.isAtTable() -> boolean`.
  - `Table`:
    - `seats[i] = { xf: Xf, mesh: USkeletalMeshComponent|nil, name: string|nil }`. O assento 1 é o humano e a ordem segue a mesa.
    - `monte`, `lixo` e `vira` são `Xf`.
    - `cameraXf()` devolve o `Xf` atual da câmera do jogador.

- [ ] **Step 1:** Faça o backup com `cp -r "$LOCALAPPDATA/Capote/Saved/SaveGames" "$LOCALAPPDATA/Capote/Saved/SaveGames.bak-cacheta"`. Esperado: `ls` da cópia lista `Onboarding_v1.sav`.
- [ ] **Step 2:** Escreva `tools/prelude.lua`.
  - Ele prefixa `package.path` com `E:/steam/steamapps/common/Capote/Capote/Binaries/Win64/ue4ss/Mods/Cacheta/Scripts/?.lua;` e limpa `package.loaded["cacheta.*"]`, para que cada comando recarregue o código.
  - Ative o CachetaDev e abra o jogo com `steam://rungameid/3345950`.
  - Esperado: `echo 'p(FindFirstOf("CapoteRiveFrontend"):IsReady())' | tools/run.sh` imprime `true`.
- [ ] **Step 3:** Teste o candidato A, a mesa do tutorial do Truco.
  - Chame `FindFirstOf("CapoteGameInstance"):TrucoTutorial("Paulista")`. Se não abrir, use `TrucoTutorial_RequestLaunch()`.
  - Anote em `docs/notes/spike-mesa.md`: o nome do mapa; `gm:GetSeatCount()`; as transformações de mundo das âncoras de `gm.TrucoDeck` (monte, lixo, vira e assentos); o personagem e o mesh de cada assento; e se o fluxo para esperando o humano.
  - Para ter 4 assentos, ajuste `gm.TrucoSeatCountOverride = 4` antes de iniciar e use `gm:SpawnBotForSeat(i, true)`.
  - **Critério de aprovação:** 20 s sem ação humana e nenhuma carta do Truco se move (posições comparadas). Depois disso, `SetActorHiddenInGame(true)` esconde as cartas e a UI do tutorial.
  - Faça a captura `spike_A`.
- [ ] **Step 4:** Só se A reprovar, teste na ordem até um passar e anote por que os outros falharam.
  - **A′:** mesmo mapa com `/Script/CapoteUI.CapoteRiveCharacterProof` spawnado em cada âncora de assento como bot.
  - **B:** a mesa do 21 da Bete, com `config.PLAYERS = 2`.
- [ ] **Step 5:** Teste a carta na cena escolhida.
  - Spawne `/Script/Capote.CapoteBetejackCardActor` no `Xf` do monte e aplique `ApplyCardData(LoadAsset(cards.assetPath(7♥)))` e `PlayFlipAnimation(0.3, false)`. Faça a captura `spike_card`.
  - Se a carta não aparecer e `CardMesh.StaticMesh` estiver nil, use o mesh das cartas do armário. Pegue o caminho no menu com `FindFirstOf("CapoteRiveCharacterProof").PreviewCards[1].StaticMesh:GetFullName()` e anote.
  - Anote também se o mesh da carta bloqueia o canal Visibility, que a Tarefa 9 vai precisar.
- [ ] **Step 6:** Encontre a chamada que volta da mesa ao menu principal e anote a que funcionou.
  - Primeiro tente o caminho que o botão "Sair" do menu de pausa usa (observe com `ValidationState()` e os VMs do frontend).
  - Se não der, use `UGameplayStatics:OpenLevel` com o mapa de menu anotado no Step 2.
- [ ] **Step 7:** Implemente `host.lua` com o que foi descoberto. Esperado:
  - Do menu, `cat tools/prelude.lua - <<<'require("cacheta.ue.host").enter(function(t) p(#t.seats) end)' | tools/run.sh` imprime `4` (ou `2` com o candidato B).
  - A captura `spike_host` mostra a mesa sem cartas do Truco.
  - `host.leave()` volta ao menu, e o bloco Cacheta continua lá.
- [ ] **Step 8:** Commit: `git add -A && git commit -m "spike: mesa da Cacheta, cartas e volta ao menu"`.

### Task 3: Jogos e batida (`melds`)

**Files:**
- Create: `Scripts/cacheta/melds.lua`
- Test: `tests/test_melds.lua`

**Interfaces:**
- Consumes: `cards.hand`, `config.MAX_WILDS_PER_MELD`.
- Produces:
  - `melds.isMeld(cs: Card[], coringaRank) -> boolean`.
  - `melds.best(hand, coringaRank) -> { melds = Card[][], loose = Card[] }`: maximiza o número de cartas em jogos e é determinístico para a mesma ordem de entrada.
  - `melds.findBatida(hand10, coringaRank) -> { melds, discard = Card|nil, ten = boolean } | nil`: prefere `ten = true`.
  - `melds.sortForDisplay(hand, coringaRank) -> Card[]`: primeiro as cartas dos jogos de `best`, jogo por jogo; depois as soltas por naipe (C, D, H, S) e valor; as soltas do valor do coringa vão no fim.

- [ ] **Step 1:** Escreva os testes, com coringa 5 (`W = 5`) salvo indicação. Use `M(s) = melds.isMeld(cards.hand(s), W)`.
  - `trincas`:
    - `M("7C 7D 7H")` e `M("7C 7D 7H 7S")` são verdadeiros.
    - `M("7C 7C 7D")`, `M("7C 7D")` e `M("7C 7D 7H 7S 9C")` são falsos.
    - `M("7C 7D 5H")` é verdadeiro e `M("7C 5D 5H")` é falso.
  - `sequencias`:
    - `M("3H 4H 5S 6H")` é verdadeiro e `M("3H 4H 6H")` é falso.
    - `M("9S 10S JS QS KS AS")` é verdadeiro.
    - `M("3H 4D 6H")` e `M("3H 3H 4H")` são falsos.
  - `ace_high_low_and_natural_coringa`:
    - `M("AH 2H 3H")` e `M("QH KH AH")` são verdadeiros; `M("KH AH 2H")` é falso.
    - `M("4H 5H 6H")` é verdadeiro (5H natural).
    - `M("4H 5H 6H 5C")` é verdadeiro (5H natural, 5C coringa).
  - `best_counts_covered_cards`: `best("7C 7D 7H 2S 3S 4S 9D 9H KC")` tem 6 cartas em jogos e 3 soltas.
  - `batida_with_discard`: `findBatida("7C 7D 7H 2S 3S 4S 9D 9H 9C KC")` descarta `KC`, com `ten=false`.
  - `batida_of_ten`: `findBatida("7C 7D 7H 2S 3S 4S 9D 9H 9C 5H")` dá `ten=true` e nenhum descarte.
  - `no_batida_with_two_loose`: `findBatida("7C 7D 7H 2S 3S 4S 9D 9H KC QD")` é `nil`.
  - `sort_puts_melds_first`: os 6 primeiros de `sortForDisplay` são as cartas dos dois jogos.
  - `fast_enough`: 200 mãos de 10 cartas sorteadas com `rng.new(3)` rodam `findBatida` em menos de 2 s de `os.clock()`.
- [ ] **Step 2:** Rode `python3 tests/run.py test_melds`. Esperado: `FALHOU`, porque o módulo não existe.
- [ ] **Step 3:** Implemente `melds.lua`.
  - **`isMeld`:** cada carta do valor do coringa é testada como natural ou como coringa; aceite a mão se alguma atribuição tiver no máximo `MAX_WILDS_PER_MELD` coringas e pelo menos 2 naturais.
  - **Sequência:** as naturais são do mesmo naipe, com valores distintos. Os coringas cobrem os buracos dentro de uma janela de 1..14, com o Ás como 1 ou 14.
  - **`best`:** use DP sobre bitmask de até 10 cartas. Os candidatos são todas as submáscaras com 3 ou mais bits que passam em `isMeld`. Em cada máscara, a carta de menor índice fica solta ou entra num candidato contido na máscara.
- [ ] **Step 4:** Rode `python3 tests/run.py`. Esperado: `OK`.
- [ ] **Step 5:** Commit: `feat: jogos (trinca/sequência/coringa) e busca de batida`.

### Task 4: Rodada (`round`)

**Files:**
- Create: `Scripts/cacheta/round.lua`
- Test: `tests/test_round.lua`

**Interfaces:**
- Consumes: `cards.newShoe/shuffle/nextRank`, `melds.findBatida`, `config`.
- Produces:
  - `Round.new{ seats: integer[], dealer: integer, rand } -> r`. Os campos são públicos, e os testes podem sobrescrevê-los:
    - `hands[seat]: Card[]`.
    - `monte: Card[]` e `lixo: Card[]`, com o topo no último elemento.
    - `vira`, `coringaRank` e `turn`.
    - `phase: "draw"|"discard"|"over"`.
    - `fromLixo: Card|nil`, `result`.
  - `r:draw(seat, "monte"|"lixo") -> Card, reshuffled: boolean`, ou `nil, err`.
  - `r:discard(seat, cardId) -> true`, ou `nil, err`.
  - `r:canBater(seat) -> batida|nil`.
  - `r:bater(seat) -> result`, ou `nil, err`. `result = { seat, melds, discard, ten, livesLost }`; na rodada empatada, `result = { draw = true }`.
  - Erros: `"not_your_turn"`, `"wrong_phase"`, `"lixo_empty"`, `"card_not_in_hand"`, `"cannot_discard_lixo_card"`, `"not_a_batida"`, `"round_drawn"`.

- [ ] **Step 1:** Escreva os testes, com assentos `{1,2,3,4}`, carteador 4 e `rng.new(11)`.
  - `deal_and_vira`:
    - Cada mão tem 9 cartas, `#monte == 67`, `#lixo == 0` e `coringaRank == cards.nextRank(vira.rank)`.
    - `turn == 1` e `phase == "draw"`.
  - `cards_are_conserved`: depois de 12 turnos de compra e descarte com `draw` do monte e descarte da 1ª carta, mãos + monte + lixo + vira somam 104 ids distintos.
  - `turn_and_phase_errors`:
    - `r:draw(2, "monte")` dá `nil, "not_your_turn"`.
    - `r:discard(1, x)` antes de comprar dá `"wrong_phase"`.
    - `r:draw(1, "lixo")` com o lixo vazio dá `"lixo_empty"`.
  - `draw_then_discard_passes_turn`: a mão vai a 10 e volta a 9, o topo do lixo é a carta descartada, `turn == 2` e `phase == "draw"`.
  - `cannot_discard_card_taken_from_lixo`: devolve `"cannot_discard_lixo_card"`.
  - `empty_monte_reshuffles_lixo_but_top`:
    - Com `r.monte = {}` e `r.lixo = hand("2C 3C 4C")`, `r:draw(1, "monte")` devolve uma carta de 2C/3C com `reshuffled == true`.
    - O lixo fica só com 4C.
  - `no_cards_left_draws_round`: com o monte vazio e uma única carta no lixo, `r:draw(1, "monte")` dá `nil, "round_drawn"`, com `phase == "over"` e `result.draw == true`.
  - `bater_normal_and_ten`:
    - Com `hands[1] = hand("7C 7D 7H 2S 3S 4S 9D 9H 9C")` e `KC` no topo do monte, comprar e bater dá `ten=false`, `livesLost=1` e `KC` no lixo.
    - Com `5H` no topo e `coringaRank = 5`, dá `ten=true` e `livesLost=2`.
  - `bater_without_batida_fails`: devolve `"not_a_batida"`.
- [ ] **Step 2:** Rode `python3 tests/run.py test_round`. Esperado: `FALHOU`.
- [ ] **Step 3:** Implemente `round.lua`. O próximo da vez é o próximo de `seats` em ordem circular, e `turn` começa no assento depois de `dealer`.
- [ ] **Step 4:** Rode `python3 tests/run.py`. Esperado: `OK`.
- [ ] **Step 5:** Commit: `feat: rodada da Cacheta (compra, descarte, vira, monte, batida)`.

### Task 5: Partida e vidas (`match`)

**Files:**
- Create: `Scripts/cacheta/match.lua`
- Test: `tests/test_match.lua`

**Interfaces:**
- Consumes: `Round.new`, `config.LIVES`.
- Produces:
  - `Match.new{ players = { {name, bot} … }, rand, firstDealer = integer|nil } -> m`. Os campos são `players`, `lives[seat]`, `dealer`, `round`, `over` e `winner`. Sem `firstDealer`, a 1ª rodada sorteia o carteador.
  - `m:alive() -> integer[]`, na ordem dos assentos.
  - `m:startRound() -> Round`. Na 1ª rodada o carteador é sorteado; depois passa para o próximo vivo.
  - `m:finishRound(result) -> { eliminated: integer[], winner: integer|nil }`.

- [ ] **Step 1:** Escreva os testes.
  - `lives_start_at_config`: todos começam com 5.
  - `normal_batida_costs_one`: depois de `{ seat=2, livesLost=1 }`, as vidas ficam `{4,5,4,4}`.
  - `ten_costs_two`: depois de `{ seat=2, livesLost=2 }`, as vidas ficam `{3,5,3,3}`.
  - `zero_lives_eliminates_and_last_wins`: com vidas `{1,1,5,1}` e o assento 3 batendo, `eliminated == {1,2,4}`, `winner == 3`, `over == true` e as vidas não ficam negativas.
  - `draw_round_changes_nothing`: com `{draw=true}`, as vidas não mudam.
  - `dealer_rotates_skipping_eliminated`: com o carteador 1 e o assento 2 eliminado, o próximo `startRound` tem carteador 3, e `round.hands[2] == nil`.
- [ ] **Step 2:** Rode `python3 tests/run.py test_match`. Esperado: `FALHOU`.
- [ ] **Step 3:** Implemente `match.lua`.
- [ ] **Step 4:** Rode `python3 tests/run.py`. Esperado: `OK`.
- [ ] **Step 5:** Commit: `feat: partida com vidas, eliminação e rodízio do carteador`.

### Task 6: Bots (`bot`)

**Files:**
- Create: `Scripts/cacheta/bot.lua`
- Test: `tests/test_bot.lua`

**Interfaces:**
- Consumes: `melds.best`.
- Produces:
  - `bot.chooseDraw(hand9, lixoTop|nil, coringaRank) -> "monte"|"lixo"`.
  - `bot.chooseDiscard(hand10, coringaRank, forbiddenId|nil) -> cardId`.
  - Os bots sempre batem quando `round:canBater` permite. Quem decide isso é o director, não o bot.

- [ ] **Step 1:** Escreva os testes, com coringa 5.
  - `takes_lixo_that_completes_trinca`: com a mão `7C 7D 2S 9H JD KC 3D 8S QH` e `7S` no topo do lixo, escolhe `"lixo"`.
  - `always_takes_lixo_coringa`: com `5D` no topo, escolhe `"lixo"`.
  - `monte_when_lixo_empty_or_useless`: com o topo `nil`, ou `AH` para a mesma mão, escolhe `"monte"`.
  - `discards_isolated_card`: com `7C 7D 7H 2S 3S 4S 9D 9H 9C KC`, descarta o id de `KC`.
  - `keeps_coringa`: com `7C 7D 7H 2S 3S 4S 9D 9H 5C KC`, não descarta `5C`.
  - `respects_forbidden`: se `KC` for o `forbiddenId`, descarta outra carta.
  - `keeps_near_pairs`: com `7C 7D 7H 7S 2S 3S 4S 9D 9H KC`, descarta `KC` (e não 9D nem 9H).
- [ ] **Step 2:** Rode `python3 tests/run.py test_bot`. Esperado: `FALHOU`.
- [ ] **Step 3:** Implemente `bot.lua`.
  - **Pontuação:** `3·(cartas em jogos de best) + pares próximos`. Par próximo é um par de soltas com o mesmo valor e naipes diferentes, ou com o mesmo naipe e distância de no máximo 2.
  - **Compra:** pega do lixo se o topo for coringa, ou se ele aumentar as cartas em jogos.
  - **Descarte:** descarta a carta cuja remoção deixa a maior pontuação. Um coringa só sai se todas as opções forem coringas. Empate vai para o maior valor.
- [ ] **Step 4:** Rode `python3 tests/run.py`. Esperado: `OK`.
- [ ] **Step 5:** Commit: `feat: bots de Cacheta`.

### Task 7: Diretor da partida e textos (`director`, `texts`)

**Files:**
- Create: `Scripts/cacheta/director.lua`, `Scripts/cacheta/texts.lua`
- Test: `tests/test_texts.lua`, `tests/test_director.lua`, `tests/fakeview.lua`

**Interfaces:**
- Consumes: `Match`, `Round`, `bot`, `melds.sortForDisplay`, `cards.rankLabel`.
- Produces:
  - **`View`:** a interface que a Tarefa 10 implementa no jogo. Os métodos que devolvem `seconds` informam a duração da animação.
    - `roundStarted(round, match) -> seconds`
    - `drew(seat, card, source, reshuffled) -> seconds`
    - `discarded(seat, card) -> seconds`
    - `handChanged(seat, hand)`
    - `status(text)`
    - `seatLabel(seat, text)`
    - `roundEnded(result, match) -> seconds`
    - `matchOver(winnerSeat, match) -> seconds`
  - **`Director.new{ match, view, after: fun(seconds, fn), humanSeat = 1|nil }`:** campos `active` e `busy`.
    - `d:start()` e `d:stop()`: `stop` é idempotente; depois dele, nenhum callback agendado toca a view.
    - `d:humanDraw(source)`, `d:humanDiscard(cardId)` e `d:humanBater()` devolvem `true`, ou `nil, err`.
    - `err` é `"not_your_turn"`, `"busy"`, `"inactive"` ou um erro de `Round`.
  - **`texts`:**
    - `texts.seat(name, lives)`
    - `texts.yourDraw()`
    - `texts.yourDiscard(canBater)`
    - `texts.turnOf(name)`
    - `texts.batida(name|nil, livesLost)`: `nil` quer dizer você.
    - `texts.out(name)`, `texts.reshuffled()`, `texts.drawnRound()`
    - `texts.winner(name|nil)`
    - `texts.withCoringa(text, rank)`

- [ ] **Step 1:** Escreva os testes de `texts`, com a cópia exata do spec.
  - `texts.seat("Zé", 1) == "Zé · 1 vida"` e `texts.seat("Zé", 3) == "Zé · 3 vidas"`.
  - `texts.batida(nil, 2) == "Você bateu! Os outros perdem 2 vidas"` e `texts.batida("Cida", 1) == "Cida bateu! Os outros perdem 1 vida"`.
  - `texts.withCoringa("Vez de Tião", 11) == "Vez de Tião  ·  Coringa: J"`.
  - `texts.winner(nil) == "Você venceu a Cacheta!"`.
- [ ] **Step 2:** Escreva `tests/fakeview.lua` e os testes do director.
  - A view falsa registra cada chamada em `calls` e devolve 0 s. O `after` falso enfileira, e `pump(max)` roda a fila.
  - `start_deals_and_prompts_human`: depois de `start` com `rng.new(5)` e `firstDealer = 4` (o humano, assento 1, começa), a primeira chamada é `roundStarted`, e o último `status` começa com `Sua vez: compre`.
  - `human_action_on_bot_turn_is_refused`: devolve `nil, "not_your_turn"` sem nenhuma chamada nova na view.
  - `human_action_while_busy_is_refused`: com `d.busy = true`, `humanDraw` devolve `"busy"`.
  - `human_turn_then_bots_play_back_to_human`: com `firstDealer = 4`, o humano compra e descarta, o `pump` roda, os bots compram e descartam, e o último `status` volta a ser `Sua vez: compre…`. Os `handChanged(1, …)` chegam em ordem de `sortForDisplay`.
  - `director_stop_silences_everything`: `stop()` duas vezes não dá erro, e o `pump` depois dele não gera chamadas novas.
  - `bot_only_matches_finish`: para seeds 1..200 com `humanSeat = nil`, `matchOver` é chamado exatamente 1 vez em até 5000 passos. Em todo `roundEnded`, as cartas somam 104 ids distintos, o vencedor tem vida maior que 0 e o tempo total fica abaixo de 20 s.
- [ ] **Step 3:** Rode `python3 tests/run.py test_texts test_director`. Esperado: `FALHOU`.
- [ ] **Step 4:** Implemente `texts.lua` e `director.lua`.
  - Cada passo chama a view, marca `busy` e agenda o próximo com `after(segundos devolvidos + (bot and BOT_DELAY or 0))`.
  - Quando `draw` devolve `"round_drawn"`, a rodada termina com `r.result` (`{draw=true}`) e o status `texts.drawnRound()`. Quando `draw` devolve `reshuffled`, o status mostra `texts.reshuffled()`.
  - O fim da rodada chama `match:finishRound`. Em seguida atualiza os `seatLabel`, avisa as eliminações com `texts.out` e começa a próxima rodada ou chama `matchOver`.
- [ ] **Step 5:** Rode `python3 tests/run.py`. Esperado: `OK`.
- [ ] **Step 6:** Commit: `feat: diretor da partida, textos e simulação bot contra bot`.

### Task 8: Cartas na mesa e leque do armário (`fan`, `cardview`)

**Files:**
- Create: `tools/capture_fan.lua`, `Scripts/cacheta/fan_data.lua` (gerado), `Scripts/cacheta/fan.lua`, `Scripts/cacheta/ue/cardview.lua`, `tools/demo_cards.lua`
- Test: `tests/test_fan.lua`

**Interfaces:**
- Consumes: `Table` e `Xf` (Tarefa 2), `cards.assetPath`.
- Produces:
  - `fan_data = { socket = string|nil, slots = Xf[9] }`, relativos ao pai do `PreviewCard`.
  - `fan.slots(n) -> Xf[]` (local):
    - com `n = 9`, devolve os dados;
    - com `n < 9`, devolve os `n` do meio;
    - com `n = 10`, devolve os 9 mais um, extrapolado pelo passo médio de posição e de Yaw.
  - `cardview.place(card, parentXf, localXf, faceUp, seconds)`: compõe com `UKismetMathLibrary:ComposeTransforms` e anima com `PlayMoveAnimation`, ou com `PlayFlipAnimation` quando a face muda.
  - `cardview.attach(card, mesh, socket, localXf, faceUp)`: para os leques dos bots.
  - `cardview.actorOf(card)`, `cardview.cardAt(actor) -> Card|nil` e `cardview.destroyAll()`.
  - O pool tem 1 ator por `card.id`. O mesh bloqueia o canal Visibility (`SetCollisionEnabled(QueryOnly)` e `SetCollisionResponseToChannel(Visibility, Block)`).

- [ ] **Step 1:** No menu principal, com o Armário aberto na parte de baralhos, rode `cat tools/prelude.lua tools/capture_fan.lua | tools/run.sh`.
  - O script lê os 9 `PreviewCards` do `CapoteRiveCharacterProof` visível: posição e rotação relativas, `IsVisible()`, pai e socket.
  - Ele escreve `Scripts/cacheta/fan_data.lua` e imprime quantos estão visíveis (o usuário viu 8).
- [ ] **Step 2:** Escreva `tests/test_fan.lua`:
  - `slots_9_match_data`
  - `slots_10_extends_monotonic_yaw`: 10 itens com Yaw estritamente monótono.
  - `slots_1_is_center`: igual a `fan_data.slots[5]`.
- [ ] **Step 3:** Rode `python3 tests/run.py test_fan`. Esperado: `FALHOU`.
- [ ] **Step 4:** Implemente `fan.lua`. Rode `python3 tests/run.py`. Esperado: `OK`.
- [ ] **Step 5:** Implemente `ue/cardview.lua` e `tools/demo_cards.lua`.
  - A demo entra na mesa via `host.enter` e cria uma `Round` com `rng.new(7)`.
  - Ela põe a mão do assento 1 de frente, num leque ancorado em `tbl.cameraXf()`, com o deslocamento local inicial `{loc={X=35,Y=0,Z=-12}, rot={Pitch=0,Yaw=180,Roll=0}}`.
  - Os bots ficam com o leque de costas, presos ao socket de `fan_data`. Monte e lixo ficam empilhados, e a vira fica de frente no `Xf` da vira.
- [ ] **Step 6:** Rode a demo e faça a captura `card_demo`. Esperado:
  - os valores da sua mão são legíveis a 1600 px;
  - os leques dos bots aparecem nas mãos;
  - o monte, o lixo e a vira aparecem nas âncoras.
  Ajuste o deslocamento da mão até ficar legível e grave o valor final como constante `HUMAN_HAND_OFFSET` em `cardview.lua`.
- [ ] **Step 7:** Commit: `feat: cartas na mesa e leque copiado do armário`.

### Task 9: Controles, HUD e entrada (`controls`, `hud`, `input`)

**Files:**
- Create: `Scripts/cacheta/controls.lua`, `Scripts/cacheta/ue/hud.lua`, `Scripts/cacheta/ue/input.lua`
- Test: `tests/test_controls.lua`

**Interfaces:**
- Consumes: `cardview.cardAt`, `Table`.
- Produces:
  - **`controls.new{ onDraw(pile), onSelect(card), onDiscard(card), onBater(), onQuit() } -> c`:**
    - `c:setActive(bool)`;
    - `c:click(target)`, com `target = {kind="card", card} | {kind="pile", pile="monte"|"lixo"} | nil`;
    - `c:key("B"|"F10")`.
  - **`hud`:** `hud.init(tbl)`, `hud.status(text)`, `hud.seat(seat, text)` e `hud.clear()`.
    - Usa `TextRenderActor`: um por assento, 70 cm acima do `Xf` do assento, `WorldSize` 7.
    - A linha de status fica no centro da mesa, `WorldSize` 9, branca, virada para a câmera.
  - **`input.install(c)`:** é chamado uma vez quando o mod carrega e registra `Key.LEFT_MOUSE_BUTTON`, `Key.B` e `Key.F10`.
    - O clique faz `pc:GetHitResultUnderCursorByChannel(0, true, out)`, mapeia o ator do resultado para carta ou pilha e chama `c:click`.
    - `input.setCursor(bool)` mostra ou esconde o cursor do mouse.

- [ ] **Step 1:** Escreva `tests/test_controls.lua`:
  - `inactive_controls_ignore_everything`: inativo, `click` e `key` não chamam nenhum handler.
  - `pile_click_draws`: clicar numa pilha chama `onDraw("monte")`.
  - `first_click_selects_second_discards`: o 1º clique na carta X chama `onSelect(X)`, e o 2º chama `onDiscard(X)`.
  - `clicking_other_card_moves_selection`: clicar em X e depois em Y chama `onSelect(Y)` sem descarte.
  - `keys_route`: `B` chama `onBater` e `F10` chama `onQuit`.
- [ ] **Step 2:** Rode `python3 tests/run.py test_controls`. Esperado: `FALHOU`.
- [ ] **Step 3:** Implemente `controls.lua`. Rode `python3 tests/run.py`. Esperado: `OK`.
- [ ] **Step 4:** Implemente `ue/hud.lua` e `ue/input.lua`.
  - Na mesa da demo, escreva um texto em cada assento e no status e faça a captura `hud_demo`. Esperado: os textos com acento ("Você", "Tião") aparecem legíveis.
  - No menu, aperte B e F10 e confirme que nada muda no log.
- [ ] **Step 5:** Commit: `feat: controles, textos na mesa e clique nas cartas`.

### Task 10: Partida jogável no jogo (`view`, `game`)

**Files:**
- Create: `Scripts/cacheta/ue/view.lua`, `Scripts/cacheta/game.lua`

**Interfaces:**
- Consumes: `Director` e a interface `View` (Tarefa 7); `cardview`, `fan` (Tarefa 8); `hud`, `controls`, `input` (Tarefa 9); `host` (Tarefa 2).
- Produces:
  - `view.new(tbl) -> View`. As durações:
    - `roundStarted`: 0,05 s por carta dada mais 0,5 s;
    - `drew` e `discarded`: 0,35 s;
    - `roundEnded`: 3,0 s, mostrando os jogos do batedor abertos na mesa;
    - `matchOver`: 5,0 s.
  - `game.start()`:
    - chama `host.enter`;
    - cria a `Match`, com "Você" no assento 1 e os bots com o `name` do assento ou `config.BOT_NAMES`;
    - cria o `Director`, com `after = function(s, fn) ExecuteWithDelay(math.floor(s*1000), function() ExecuteInGameThread(fn) end) end`;
    - liga `controls` aos métodos `human*`.
  - `game.stop()`: para o director, desativa os controles, chama `cardview.destroyAll()` e `hud.clear()`, e registra `partida encerrada` em `Cacheta.log`. É idempotente.
  - `game.isActive() -> boolean`.
  - `onQuit` e o `matchOver` concluído chamam `game.stop()` e depois `host.leave()`.

- [ ] **Step 1:** Implemente `view.lua` e `game.lua`.
- [ ] **Step 2:** No jogo, rode `require("cacheta.game").start()`.
  - Jogue uma rodada pelo console, com chamadas a `controls` que imitam cliques: compre do monte e descarte duas vezes.
  - Faça as capturas `play_deal`, `play_your_turn` e `play_bot_turn`. Esperado: as cartas se movem para o lixo e a mão do jogador é reorganizada.
  - Esperado também: o status mostra `Vez de <nome>`, os bots jogam sozinhos e não aparece nenhuma linha `erro` em `Cacheta.log`.
- [ ] **Step 3:** Rode uma partida rápida com `config.LIVES = 1` e `humanSeat = nil`. Esperado: `matchOver` com o texto de vencedor, depois volta ao menu, com o log limpo.
- [ ] **Step 4:** Commit: `feat: partida de Cacheta jogável na mesa do bar`.

### Task 11: Integração com o menu, saída limpa e entrega

**Files:**
- Create: `Scripts/main.lua`, `Scripts/cacheta/ue/menu.lua`. O `menu.lua` vem de `..\CachetaMenu\Scripts\main.lua`; `startCacheta` vira o `onPlay` recebido.
- Modify: `..\mods.txt` (`Cacheta : 1`, sem a linha `CachetaMenu`, `CachetaDev : 0`)
- Delete: `..\CachetaMenu\`, depois de verificado

**Interfaces:**
- Consumes: `game.start`, `game.stop`, `game.isActive` e `host.isAtTable`.
- Produces: `menu.install{ onPlay = fn }`. Ele mantém intacto todo o comportamento do CachetaMenu.

- [ ] **Step 1:** Escreva `Scripts/main.lua`.
  - Ele protege contra carga dupla, chama `input.install(controls)` e `menu.install{ onPlay = game.start }`.
  - Também cria um vigia `LoopAsync(500)`: se `game.isActive()` e não `host.isAtTable()`, chama `game.stop()`. Isso cobre o Esc → sair do menu de pausa.
- [ ] **Step 2:** Troque o `mods.txt`. Reinicie o jogo. Esperado: `Cacheta.log` tem `Cacheta carregado`, e o seletor mostra o bloco Cacheta.
- [ ] **Step 3:** Repita os 6 cenários do menu: confirmar a Cacheta, Truco + cancelar, JOGAR com a Cacheta, o 21 real em um clique, Sinuca confirmada solta a Cacheta, e rascunho + cancelar. Esperado: os mesmos resultados da sessão de 2026-12-10. A diferença é que JOGAR com a Cacheta agora abre a mesa e dá as cartas.
- [ ] **Step 4:** Rode o roteiro de saída. Esperado, nos três casos, o menu de volta com o bloco Cacheta:
  - F10 no meio da rodada: `partida encerrada` no log e nenhum `erro` em 30 s.
  - Esc → sair pelo menu de pausa: o vigia para a partida.
  - No menu, B e F10: nada acontece.
- [ ] **Step 5:** Compare `Onboarding_v1.sav` com o backup. Se estiver diferente, só reporte ao usuário; não restaure sem perguntar. Volte a seleção para Sinuca, apague `..\CachetaMenu\` e feche o jogo aberto pela sessão.
- [ ] **Step 6:** Commit: `feat: Cacheta no menu, saída limpa e entrega da fase 1`.
