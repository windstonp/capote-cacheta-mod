# Cacheta Online em Salas: Plano de Implementação (plano 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a Cacheta aparece em Salas → Criar bar como um modo do jogo, com as configurações de um modo oficial. A
partida roda online, com cada jogador vendo só a própria mão.

**Architecture:**
- **A sala é uma sala do Truco de verdade.** O mod troca o que aparece (seletor, painel e nome) e assume a mesa na
  partida.
- **O mod do anfitrião roda o diretor da fase 2.** O diretor passa a ter:
  - uma plateia de views, uma por ponto de vista;
  - lugares humanos remotos;
  - o tempo de jogada.
- **Os convidados recebem as chamadas de view pela rede,** filtradas pelo que cada um pode ver, e as aplicam na View
  da fase 2.
- **O canal é Steam P2P,** pelo SteamCorePro do jogo.
- **Ordem do trabalho:** a investigação (Tarefas 1 e 2) grava em `gamerefs` o que achou. O núcleo puro (Tarefas 3 a
  5) é feito com TDD no lupa. A camada Unreal (Tarefas 6 a 9) é testada com a `fakeue` e no jogo.

**Tech Stack:** UE4SS experimental 4.0.0 (Lua 5.4) no Capote 2.0.4 (UE 5.8); SteamCorePro (`USteamProNetworking`);
Python 3.14 + lupa 2.8; git.

**Spec:** `docs/superpowers/specs/2026-12-12-cacheta-online-design.md`. A partida segue a fase 2
(`docs/superpowers/specs/2026-12-11-cacheta-oficial-design.md`), e as regras seguem a fase 1
(`docs/superpowers/specs/2026-12-10-cacheta-offline-design.md`).

## Global Constraints

- **Raiz do repositório e do mod:** `E:\steam\steamapps\common\Capote\Capote\Binaries\Win64\ue4ss\Mods\Cacheta\`.
  - Os caminhos abaixo são relativos a ela.
  - Branch `fase3-online`, criada de `fase2-oficial` depois do commit deste plano.
- **Carregamento:**
  - O UE4SS carrega `Scripts/main.lua`.
  - `require("cacheta.x")` resolve para `Scripts/cacheta/x.lua`, e `require("cacheta.net.x")` para
    `Scripts/cacheta/net/x.lua`.
- **Núcleo puro:** os módulos de `Scripts/cacheta/` fora de `ue/` e fora de `game.lua` não chamam nenhuma global do
  UE4SS, e rodam no lupa. Isso vale também para `net/`.
- **Threads** (iguais às da fase 2):
  - A Unreal só é chamada dentro do relógio (`cacheta.ue.clock`) ou dentro de ganchos.
  - Proibido: `LoopAsync`, `ExecuteWithDelay`, `ExecuteInGameThread`, `RegisterKeyBind` e `NotifyOnNewObject`.
  - Todo objeto guardado é checado com `IsValid()`.
  - Todo laço no relógio envolve o corpo em `pcall`.
- **gamerefs:** tudo o que as Tarefas 1 e 2 acharem (caminhos, classes, propriedades, funções e números) mora em
  `Scripts/cacheta/ue/gamerefs.lua`, nas tabelas `gamerefs.room`, `gamerefs.online` e `gamerefs.net`. Os módulos de
  `ue/` só leem de lá.
- **Privacidade** (do spec, sem exceção):
  - Convidado e espectador sem "veem as cartas" recebem só a própria mão, as cartas públicas (a vira, o lixo, as
    compras do lixo, os descartes e os jogos de quem bateu) e a quantidade do resto.
  - Na rede, cada carta tem um id embaralhado por rodada. O id do núcleo segue a ordem do baralho (`cards.newShoe`)
    e revela a carta.
- **Protocolo:**
  - Toda mensagem passa por `net/wire.lua`.
  - O convidado só executa métodos de view da lista `VIEW_METHODS` (Tarefa 5) e só aceita `v` do anfitrião.
- **Textos:** os visíveis vêm de `texts.lua`, exatamente como na Tarefa 3. UTF-8; nunca use `Set-Content` ou
  `Get-Content` do PowerShell em `.lua`.
- **Arquivos do jogo:** altere só `ue4ss/Mods/` (e `../mods.txt`).
  - Na Tarefa 1, copie `%LOCALAPPDATA%\Capote\Saved\SaveGames` para `SaveGames.bak-fase3`.
  - Na entrega, `Onboarding_v1.sav` tem de estar igual ao backup.
- **Salas de teste:**
  - Sempre com senha e nunca públicas.
  - O JOGAR da própria sala privada pode.
  - O JOGAR do menu principal em Truco, Capote ou Sinuca, que é a fila online, nunca.
  - Confira no `st` do `tools/menu.sh` antes de qualquer `play`.
- **Segundo PC:** as Tarefas 2, 9 e 10 precisam do usuário, com um segundo PC, outra conta Steam com o Capote e o mod
  instalado pelo pacote da Tarefa 2.
  - Antes de cada sessão a dois, pergunte com `AskUserQuestion` e espere.
  - Os logs do segundo PC chegam pelo eco de log da Tarefa 6, ou o usuário cola o `Cacheta.log`.
- **Processos:**
  - Abra o jogo com `cmd.exe //c start "" "steam://rungameid/3345950"` e anote o PID.
  - Feche só esse PID.
  - Não apague `ue4ss/crash_2026_12_11_01_24_40.0099330.dmp`.
- **Usuário ativo:** antes de teclas ou cliques reais, rode `powershell -File tools/input.ps1 -Action idle`. Com o
  usuário ativo ou jogando, espere (Bash em segundo plano); não mande nada.
- **Testes:**
  - Rode `python3 tests/run.py [test_x ...]`. A saída termina em `OK <n> testes`, ou em `FALHOU <k> de <n>`.
  - Estilo: `t.test("nome", function() ... end)`, `t.eq`, `t.ok`. As views falsas vêm de `tests/fakeview.lua`, e a
    Unreal falsa de `tests/fakeue.lua`.
- **Console no jogo:** `cat tools/prelude.lua <script> | tools/run.sh`, com `CachetaDev : 1` durante a execução e `0`
  no fim.
- **Commits:** terminam com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Vazamento de carta.** Uma mensagem a convidado ou espectador sem "veem as cartas" não pode levar valor ou naipe
   de carta que ele não vê, nem num reembaralho, nem no fim da rodada.
   - Testes: `privacy_scan_over_a_whole_match` e `a_card_reshuffled_from_the_lixo_comes_back_with_a_new_id`
     (Tarefa 5).
2. **Jogada repetida ou fora de hora** (duplo clique, atraso da rede): o anfitrião ignora, e ninguém compra duas
   vezes.
   - Testes: `repeated_draw_is_refused` (Tarefa 4) e `actions_from_unknown_peers_or_spectators_are_ignored`
     (Tarefa 5).
3. **Jogador sai na própria vez** (na compra, no descarte ou na distribuição): o bot assume e a partida não trava.
   - Testes: os três `*_leaves_*` da Tarefa 4.
4. **Mensagem antes da mesa estar pronta no convidado:** espera na fila e é aplicada na ordem.
   - Teste: `messages_wait_until_the_view_is_attached` (Tarefa 5).
5. **Pacote de quem não é o anfitrião, malformado ou de outra versão:** é ignorado e vai para o log, sem erro.
   - Testes: os de `wire` (Tarefa 3); `only_the_host_can_drive_the_view` e `unknown_view_methods_are_ignored`
     (Tarefa 5); `bad_packets_are_dropped` (Tarefa 6).

---

### Task 1: Investigação com um PC: sala, painel, lugares e mesa online

Investigação, sem código de produto. Cada pergunta tem a resposta gravada em `docs/notes/spike-fase3.md` (com a
captura ou a saída do console) e o valor em `gamerefs`. As perguntas marcadas **PARADA** encerram o plano se a
resposta for não: pare e pergunte ao usuário.

**Files:**
- Create: `docs/notes/spike-fase3.md`
- Modify: `Scripts/cacheta/ue/gamerefs.lua` (tabelas `room` e `online`)
- Test: `tests/test_gamerefs.lua`

**Interfaces:**
- Produces:

  ```lua
  gamerefs.room = {
    carrierMode = "Game.Mode.Truco",
    settings = { variant = "Truco.Variant", players = "Truco.PlayerCount", turnSeconds = "Shared.TurnSeconds",
                 spectators = "Shared.AllowSpectators", seeCards = "Shared.SpectatorsSeeCards" },
    hiddenSettings = { "Truco.TournamentMode", "Truco.BaralhoLimpo", "Truco.ResponseSeconds" },
    playerChoices = { 2, 4 },
    places = { ... },   -- Q4: os VariantId (FName) dos lugares com a mesa do Truco
    picker = { ... },   -- Q2: como um modo entra no seletor da sala
    roster = { ... },   -- Q5: onde marcar "sem o mod" na lista da sala
    start = { ... },    -- Q5: como segurar o JOGAR da sala
    name = { ... },     -- Q1: onde o nome da sala é definido
  }
  gamerefs.online = {
    gameMode = "...", deck = "...",   -- Q6
    freeze = { ... },                 -- Q6: passos para parar o Truco nativo no anfitrião
    hiddenFace = ...,                 -- Q8
    timer = { ... },                  -- Q7
  }
  ```

  - A forma dos campos `{ ... }` é decidida aqui.
  - Quem usa: `ue/room.lua` (Tarefa 7) usa `picker`, `roster`, `start`, `name` e `places`; `ue/onlinetable.lua`,
    `ue/cardview.lua` e `ue/hud.lua` (Tarefa 8) usam `online`.

- [ ] **Step 1: Branch e backup**

  ```bash
  git checkout -b fase3-online
  ```

  Copie `%LOCALAPPDATA%\Capote\Saved\SaveGames` para `%LOCALAPPDATA%\Capote\Saved\SaveGames.bak-fase3`, se ainda
  não existir.

- [ ] **Step 2: Responder no jogo, com scripts de console e capturas**

  - **Q1. Salas → Criar bar.**
    - Quais telas aparecem e o que a criação pede (nome, senha, só amigos).
    - Qual função cria a sala.
    - Onde o nome é gravado (para o prefixo).
    - Se o mundo do bar é `ListenServer` (`GetNetMode`).
  - **Q2. O seletor de modos da sala** (`UCapoteRiveRoom`, `VM`, `ModePhotos`).
    - Como os modos são listados e se existe um espaço escondido, como o `tDomino` do menu.
    - Como o clique vira `ApplyHostGameModeSelection`.
    - Como o mod acrescenta "Cacheta".
    - Se não der, o plano B do spec: a Cacheta vira uma opção do painel do Truco. Anote qual vale.
  - **Q3. O painel de regras** (`RulesVM`, `UCapoteRiveRoomLobbySource`).
    - Se as linhas vêm do `DA_LobbyCustomizationCatalog` a cada troca de modo.
    - O efeito de mudar `bVisible`, `Choices` e os textos em tempo de execução.
    - Onde ficam os valores (estado do lobby replicado) e como ler variante, jogadores, tempo, espectadores e
      "veem as cartas" no anfitrião e no convidado.
  - **Q4. Os lugares** (`PlacesVM`): a lista de `VariantId` e quais deles têm a mesa do Truco.
  - **Q5. A lista da sala e o JOGAR.**
    - O widget de cada participante, onde cabe o texto "sem o mod".
    - Como o anfitrião inicia (`StartMatchTravel`) e um jeito de segurar o início, como `SetLobbyPlayerReady`
      falso ou uma validação.
    - `SetTrucoLobbyTeamDisplayNames` e `AddLobbyBotToTrucoTeam`.
    - O que a sala chama de "organizações", para o pedido do usuário.
  - **Q6. PARADA.** Na sala privada, com 3 bots do jogo, aperte o JOGAR da sala.
    - Qual mundo e qual game mode carregam, e onde estão o `ACapoteTrucoDeck` e os pawns.
    - Como cada lugar se liga a um `PlayerState`.
    - **Como parar o Truco nativo no anfitrião,** sem distribuir, sem relógio, sem bots do Truco jogando e sem cair a
      sala. A fase 2 esconde o Truco em `host.lua` e `gamerefs`: comece por lá.
    - O que o jogo faz no fim da partida e para onde `SAIR DA PARTIDA` leva.
  - **Q7. O relógio de vez** (`UCapoteTurnTimerWidget`): onde fica e se `ShowTimer`, `UpdateTimer` e `HideTimer`
    funcionam chamados pelo Lua.
  - **Q8. A face escondida:** como mostrar um `BP_CardBeteJack_C` sem a face, para as cartas dos outros no
    convidado.
  - **Q9.** Onde o jogo escolhe entre sala no anfitrião e servidor dedicado. Só anote.

- [ ] **Step 3: Gravar em `gamerefs` e testar a forma**

  Em `tests/test_gamerefs.lua`, acrescente:

  ```lua
  t.test("online_refs_have_every_key_later_tasks_read", function()
    local g = require("cacheta.ue.gamerefs")
    for _, k in ipairs({ "carrierMode", "settings", "hiddenSettings", "playerChoices", "places", "picker", "roster", "start", "name" }) do
      t.ok(g.room[k] ~= nil, "room." .. k)
    end
    for _, k in ipairs({ "gameMode", "deck", "freeze", "hiddenFace", "timer" }) do t.ok(g.online[k] ~= nil, "online." .. k) end
    t.eq(g.room.playerChoices, { 2, 4 })
  end)
  ```

  Rode `python3 tests/run.py test_gamerefs`. Esperado: `OK`.

- [ ] **Step 4: Commit**

  Mensagem: `docs: investigação da fase 3 (sala, painel, lugares e mesa online)`. Inclua as notas, `gamerefs` e o
  teste.

---

### Task 2: Investigação a dois PCs: canal P2P, identidades e o convidado

Precisa do usuário (Global Constraints). As perguntas marcadas **PARADA** encerram o plano se a resposta for não.

**Files:**
- Create: `tools/pack.ps1`, `docs/notes/segundo-pc.md`
- Modify: `docs/notes/spike-fase3.md`, `Scripts/cacheta/ue/gamerefs.lua` (tabela `net` e acréscimos em `online`), `.gitignore` (`dist/`)
- Test: `tests/test_gamerefs.lua`

**Interfaces:**
- Produces:

  ```lua
  gamerefs.net = {
    channel = <int>,        -- canal P2P sem tráfego do jogo
    reliable = <int>,       -- valor de ESteamP2PSend confiável
    steamId = { ... },      -- Q11: como fazer FSteamID a partir do SteamID64 (string) e o contrário
    playerId = { ... },     -- Q11: SteamID64 de um PlayerState
  }
  gamerefs.online.guestHide = { ... }        -- Q12: o que esconder no convidado
  gamerefs.online.spectatorCamera = { ... }  -- Q13
  ```

  - `tools/pack.ps1` gera `dist/Cacheta-mod.zip` com:
    - `dwmapi.dll`;
    - `ue4ss/UE4SS.dll` e `ue4ss/UE4SS-settings.ini`;
    - `ue4ss/Mods/mods.txt`, só com `Cacheta : 1`;
    - `ue4ss/Mods/Cacheta/{Scripts,assets}`.
  - `dist/` vai para o `.gitignore`.

- [ ] **Step 1: Pacote e instruções do segundo PC**

  - Escreva `tools/pack.ps1` e `docs/notes/segundo-pc.md`. O documento diz onde extrair o zip (a pasta `Win64` do
    jogo) e como conferir que o mod carregou (a linha `Cacheta carregado` no `Cacheta.log`).
  - Rode o script. Esperado: o zip existe, e `unzip -l dist/Cacheta-mod.zip` mostra só esses arquivos.

- [ ] **Step 2: Sessão a dois (pergunte antes)**

  Sala privada com senha, criada no PC principal, e o segundo PC entra pelo código.

  - **Q10. PARADA.** Pelo console:
    - `USteamProNetworking.GetSteamNetworking()`;
    - `SendP2PPacket` com bytes de uma string Lua;
    - `IsP2PPacketAvailable` e `ReadP2PPacket` no outro lado (o usuário roda o script de leitura no segundo PC, ou
      um script temporário no mod do segundo PC grava no log);
    - o aceite da sessão (`OnP2PSessionRequest` ou `AcceptP2PSessionWithUser`);
    - o tempo de ida e volta;
    - um canal sem tráfego do jogo.
    - Se o P2P falhar, teste o outro canal privado que o SteamCore oferecer. Se nenhum funcionar, pare.
  - **Q11.** O SteamID64 de cada `PlayerState`, na sala e na mesa, e a conversão de e para `FSteamID`.
  - **Q12. PARADA.**
    - No convidado: qual pawn é o dele e se a ordem dos lugares bate com a do anfitrião.
    - O que ele vê do Truco parado e o que precisa esconder (HUD, relógio, cartas).
    - Se parar o Truco no anfitrião basta para o convidado.
  - **Q13.** Espectador: como entra (configuração da sala), onde fica a câmera e se ganha pawn.
  - **Q14. Saídas:**
    - o convidado sai no meio: o que o Truco nativo faz no anfitrião;
    - o anfitrião sai: para onde vai o convidado.

- [ ] **Step 3: Gravar e testar a forma**

  Acrescente a `online_refs_have_every_key_later_tasks_read` as chaves `channel`, `reliable`, `steamId` e `playerId`
  de `g.net`, e `guestHide` e `spectatorCamera` de `g.online`.

  Rode `python3 tests/run.py test_gamerefs`. Esperado: `OK`.

- [ ] **Step 4: Commit**

  Mensagem: `docs: investigação a dois PCs (P2P, identidades, convidado) e pacote do mod`.

---

### Task 3: Núcleo: versão, regras da sala, mensagens, lugares e textos

**Files:**
- Create: `Scripts/cacheta/version.lua`, `Scripts/cacheta/roomrules.lua`, `Scripts/cacheta/net/wire.lua`,
  `Scripts/cacheta/net/seatmap.lua`
- Modify: `Scripts/cacheta/texts.lua`
- Test: `tests/test_roomrules.lua`, `tests/test_wire.lua`, `tests/test_seatmap.lua`, `tests/test_texts.lua`

**Interfaces:**
- Produces:
  - `version = { MOD = "3.0.0", PROTO = 1 }`
  - `roomrules.SETTINGS`: uma lista de `{ id, kind = "choice"|"bool", choices, default }`, com os ids `variant`,
    `players`, `turnSeconds`, `spectators` e `seeCards`.
  - `roomrules.normalize(native) -> Rules`
    - `native = { players?, turnSeconds?, spectators?, seeCards? }`
    - `Rules = { variant = "original", players = 2|4, turnSeconds = 15|30|45|60, spectators: boolean, seeCards: boolean }`
  - `wire.encode(msg: table) -> string` e `wire.decode(bytes: string) -> table | nil, "proto"|"bad"`
  - `seatmap.new(mySeat: integer|nil, n: integer) -> { mine, n, toLocal(g) -> integer, toGlobal(l) -> integer }`
  - `texts`:

    | Função | Texto |
    |---|---|
    | `modeName()` | `"Cacheta"` |
    | `roomSetting(id)` | `variant` → `"Variante"`, `players` → `"Jogadores"`, `turnSeconds` → `"Tempo de jogada"`, `spectators` → `"Permitir espectadores"`, `seeCards` → `"Espectadores veem as cartas"` |
    | `variantOriginal()` | `"Original"` |
    | `roomNamePrefix()` | `"Cacheta · "` |
    | `teamName()` | `"Mesa"` |
    | `noMod()` | `"sem o mod"` |
    | `otherVersion()` | `"mod de outra versão"` |
    | `needMod()` | `"Todos na sala precisam do mod da Cacheta"` |
    | `timeUp()` | `"Tempo esgotado: o bot jogou por você"` |
    | `leftSeat(name)` | `name .. " saiu; um bot assumiu o lugar"` |
    | `watchNextRound()` | `"Você assiste a partir da próxima rodada"` |
    | `withSeconds(text, s)` | `text .. HINT_SEP .. s .. " s"` |

- [ ] **Step 1: Escrever os testes**

  ```lua
  -- tests/test_roomrules.lua
  t.test("defaults_when_the_room_says_nothing", function()
    t.eq(roomrules.normalize({}), { variant = "original", players = 4, turnSeconds = 30, spectators = true, seeCards = false })
  end)
  t.test("players_snap_to_2_or_4", function()
    t.eq(roomrules.normalize({ players = 2 }).players, 2)
    t.eq(roomrules.normalize({ players = 3 }).players, 4)
    t.eq(roomrules.normalize({ players = 6 }).players, 4)
  end)
  t.test("turn_seconds_snap_to_the_nearest_choice", function()
    t.eq(roomrules.normalize({ turnSeconds = 20 }).turnSeconds, 15)
    t.eq(roomrules.normalize({ turnSeconds = 0 }).turnSeconds, 30)   -- "Padrão" do jogo
    t.eq(roomrules.normalize({ turnSeconds = 60 }).turnSeconds, 60)
    t.eq(roomrules.normalize({ turnSeconds = 100 }).turnSeconds, 60)
  end)
  t.test("settings_list_matches_the_spec_table", function()
    local ids = {}; for i, s in ipairs(roomrules.SETTINGS) do ids[i] = s.id end
    t.eq(ids, { "variant", "players", "turnSeconds", "spectators", "seeCards" })
  end)

  -- tests/test_wire.lua
  t.test("a_message_survives_the_round_trip", function()
    local m = { t = "v", m = "drew", a = table.pack(2, { id = 17, rank = 5, suit = "C" }, "monte", nil) }
    t.eq(wire.decode(wire.encode(m)), m)   -- inclusive a.n == 4 com o nil no fim
  end)
  t.test("negative_and_zero_and_empty_tables", function()
    local m = { a = -7, b = 0, c = {}, d = { { { x = true } } } }
    t.eq(wire.decode(wire.encode(m)), m)
  end)
  t.test("another_protocol_version_is_refused", function()
    local b = wire.encode({ t = "hello" })
    local other = b:sub(1, 1) .. string.char(version.PROTO + 1) .. b:sub(3)
    local msg, err = wire.decode(other); t.eq(msg, nil); t.eq(err, "proto")
  end)
  t.test("truncated_or_garbage_bytes_are_bad", function()
    local b = wire.encode({ t = "hello", s = "abc" })
    t.eq(select(2, wire.decode(b:sub(1, -2))), "bad")
    t.eq(select(2, wire.decode("hello")), "bad")
    t.eq(select(2, wire.decode("")), "bad")
  end)
  t.test("floats_functions_and_huge_messages_do_not_encode", function()
    t.eq(pcall(wire.encode, { x = 1.5 }), false)
    t.eq(pcall(wire.encode, { f = print }), false)
    t.eq(pcall(wire.encode, { s = string.rep("x", 70000) }), false)
  end)

  -- tests/test_seatmap.lua
  t.test("you_are_seat_one_and_the_rest_follow_the_turn", function()
    local m = seatmap.new(3, 4)
    t.eq({ m.toLocal(3), m.toLocal(4), m.toLocal(1), m.toLocal(2) }, { 1, 2, 3, 4 })
    for g = 1, 4 do t.eq(m.toGlobal(m.toLocal(g)), g) end
  end)
  t.test("two_players", function()
    local m = seatmap.new(2, 2); t.eq({ m.toLocal(2), m.toLocal(1) }, { 1, 2 })
  end)
  t.test("a_spectator_keeps_the_table_order", function()
    local m = seatmap.new(nil, 4); for g = 1, 4 do t.eq(m.toLocal(g), g) end
  end)
  ```

  Em `tests/test_texts.lua`, um teste `online_texts_are_the_spec_copy` confere cada linha da tabela acima.

- [ ] **Step 2: Rodar e ver falhar**

  Rode `python3 tests/run.py test_roomrules test_wire test_seatmap test_texts`.

  Esperado: `FALHOU`, com `module 'cacheta.roomrules' not found` (e os equivalentes).

- [ ] **Step 3: Implementar**

  - `wire`:
    - Formato: byte `0xCA` + `string.char(PROTO)` + o valor.
    - Cada valor tem um byte de tipo: falso, verdadeiro, inteiro (`string.pack(">i4")`), string (`">s2"`) e tabela
      (quantidade de pares em `">I2"`, depois chave e valor).
    - Recusa (`error`) número não inteiro, função ou userdata, profundidade acima de 8 e resultado acima de
      65536 bytes.
    - `decode` nunca lança erro: usa `pcall` e confere se consumiu todos os bytes.
  - `roomrules.normalize`:
    - `turnSeconds` ausente ou ≤ 0 vale 30. Os outros valores vão para a opção mais próxima; no empate, a menor.
    - `players` diferente de 2 vale 4.
  - `seatmap`: `toLocal(g) = (g - mine) % n + 1`. Com `mine == nil`, é a identidade.

- [ ] **Step 4: Rodar e ver passar**

  Rode `python3 tests/run.py`. Esperado: `OK <n> testes`.

- [ ] **Step 5: Commit**

  Mensagem: `feat: regras da sala, mensagens e lugares da Cacheta online`.

---

### Task 4: Diretor: plateia, lugares remotos, tempo de jogada e saída

**Files:**
- Modify: `Scripts/cacheta/director.lua`, `tests/fakeview.lua`
- Test: `tests/test_director.lua`

**Interfaces:**
- Consumes: `texts.timeUp`, `texts.leftSeat` e `texts.watchNextRound` (Tarefa 3).
- Produces:
  - `Director.new(opts)` aceita, além do que já aceita:
    - `opts.humans = { [seat] = true }`. O padrão é `{ [humanSeat] = true }`.
    - `opts.audience = { { seat = integer|nil, view = View }, ... }`. O padrão é
      `{ { seat = humanSeat, view = opts.view } }`.
    - `opts.turnSeconds = integer|nil`, em que `nil` é sem limite.
  - `Director:playerDraw(seat, source)`, `playerDiscard(seat, cardId)` e `playerBater(seat)` devolvem `true` ou
    `nil, err`, com `err` em `"inactive"`, `"bot"`, `"not_your_turn"`, `"busy"` ou o erro de `Round`.
    - `humanDraw`, `humanDiscard` e `humanBater` passam a chamar essas funções com `self.humanSeat`.
  - `Director:seatLeft(seat)`: o lugar vira bot, a view daquele lugar sai da plateia e todos recebem
    `notice(texts.leftSeat(nome))`.
    - Se for a vez dele, o bot continua do ponto em que a vez parou.
  - `Director:addWatcher(member)`: o membro recebe `notice(texts.watchNextRound())` e passa a receber chamadas a
    partir do próximo `roundStarted`.
  - **Método novo da view:** `turnTimer(seat, seconds|nil)`, em que `nil` esconde o relógio.
    - Vai para todos em cada `beginTurn`: com `turnSeconds` para lugar humano quando há limite, e `nil` nos outros
      casos.
    - No `endRound` vai `turnTimer(nil, nil)`.
  - **Ponto de vista** (o que vai só para alguns membros da plateia):
    - Status da vez: `yourDraw`/`yourDiscard` para o membro do lugar da vez; `turnOf(nome)` para os outros.
    - `batida` e `winner`: `nil` como nome para o membro do lugar; o nome para os outros.
    - `humanTurn`: as fases `draw` e `discard` só para o membro da vez; `wait` e `over` para todos os membros com
      lugar.
    - `handChanged(seat, ...)`: só para o membro daquele lugar.
    - `notice` de jogada recusada e `timeUp`: só para quem jogou.
    - Todo o resto vai para todos.
    - O tempo de `roundStarted` é o maior devolvido pelas views.
- `fakeview` ganha `M.newClock()`, que devolve `{ after(seconds, fn), advance(seconds) }` e roda o que vencer em
  ordem de tempo. Também ganha os métodos `turnTimer`, `reveal` e `rename` na view falsa.

- [ ] **Step 1: Escrever os testes**

  Use `setup2(opts)`, que devolve `d, A, B, sch, m`. É como o `setup` atual, com estas diferenças:
  - `humans = {[1]=true,[2]=true}`;
  - plateia `A` (lugar 1) e `B` (lugar 2), de `fv.newView()`;
  - `opts.extra` acrescenta membros à plateia;
  - com `opts.turnSeconds`, `sch` é um `fv.newClock()`.

  ```lua
  t.test("two_humans_each_get_their_own_turn_texts", function()      -- firstDealer=4: vez do 1
    local d, A, B, sch = setup2({ firstDealer = 4 }); d:start(); sch.pump()
    t.ok(startsWith(A:last("status").args[1], "Sua vez: compre"))
    t.eq(B:last("status").args[1], texts.turnOf("Alvesz"))
  end)
  t.test("hand_goes_only_to_its_owner", function()
    local d, A, B, sch = setup2({ firstDealer = 4 }); d:start(); sch.pump()
    for _, c in ipairs(A.calls) do if c.name == "handChanged" then t.eq(c.args[1], 1) end end
    for _, c in ipairs(B.calls) do if c.name == "handChanged" then t.eq(c.args[1], 2) end end
  end)
  t.test("remote_seat_plays_through_player_actions", function()     -- firstDealer=1: vez do 2
    local d, A, B, sch, m = setup2({ firstDealer = 1 }); d:start(); sch.pump()
    t.ok(d:playerDraw(2, "monte")); sch.pump()
    t.ok(d:playerDiscard(2, m.round.hands[2][1].id)); sch.pump()
    local seen = false
    for _, c in ipairs(A.calls) do if c.name == "discarded" and c.args[1] == 2 then seen = true end end
    t.ok(seen); t.eq(m.round.turn, 1)              -- os bots 3 e 4 jogaram; vez do humano 1
  end)
  t.test("actions_for_another_seat_are_refused", function()          -- vez do 1
    local d, _, _, sch = setup2({ firstDealer = 4 }); d:start(); sch.pump()
    t.eq(select(2, d:playerDraw(2, "monte")), "not_your_turn")
    t.eq(select(2, d:playerDraw(3, "monte")), "bot")
  end)
  t.test("repeated_draw_is_refused", function()
    local d, A, _, sch, m = setup2({ firstDealer = 4 }); d:start(); sch.pump()
    t.ok(d:playerDraw(1, "monte"))
    t.eq(d:playerDraw(1, "monte"), nil); sch.pump()
    t.eq(d:playerDraw(1, "monte"), nil)
    t.eq(#m.round.hands[1], 10); t.eq(A:count("drew"), 1)
  end)
  t.test("timer_runs_out_and_the_bot_plays_for_the_seat", function()
    local d, A, B, clk, m = setup2({ firstDealer = 4, turnSeconds = 30 }); d:start(); clk.advance(5)
    t.eq(A:last("turnTimer").args, { 1, 30 })
    clk.advance(24); t.eq(m.round.turn, 1); t.eq(A:count("drew"), 0)
    clk.advance(2)
    t.eq(A:last("notice").args[1], texts.timeUp())
    t.ok(B:count("discarded") >= 1); t.ok(m.round.turn ~= 1)
  end)
  t.test("acting_in_time_cancels_the_timer", function()
    local d, A, _, clk, m = setup2({ firstDealer = 4, turnSeconds = 30 }); d:start(); clk.advance(5)
    t.ok(d:playerDraw(1, "monte")); clk.advance(1)
    t.ok(d:playerDiscard(1, m.round.hands[1][1].id)); clk.advance(40)
    for _, c in ipairs(A.calls) do t.ok(not (c.name == "notice" and c.args[1] == texts.timeUp())) end
  end)
  t.test("bots_turns_hide_the_timer", function()
    local d, A, _, clk, m = setup2({ firstDealer = 2, turnSeconds = 30 })  -- vez do 3 (bot)
    d:start(); clk.advance(1)
    local last = A:last("turnTimer"); t.eq(last.args[1], 3); t.eq(last.args[2], nil)
  end)
  t.test("a_seat_that_leaves_on_its_draw_is_played_by_the_bot", function()  -- vez do 2
    local d, A, _, sch, m = setup2({ firstDealer = 1 }); d:start(); sch.pump()
    d:seatLeft(2)
    t.eq(A:last("notice").args[1], texts.leftSeat("Zé")); sch.pump()
    t.ok(m.round.turn ~= 2)
    t.eq(select(2, d:playerDraw(2, "monte")), "bot")
  end)
  t.test("a_seat_that_leaves_after_drawing_is_discarded_by_the_bot", function()
    local d, _, _, sch, m = setup2({ firstDealer = 1 }); d:start(); sch.pump()
    t.ok(d:playerDraw(2, "monte")); sch.pump()
    d:seatLeft(2); sch.pump()
    t.ok(m.round.turn ~= 2 or m.round.result ~= nil); t.ok(#m.round.hands[2] <= 9)
  end)
  t.test("a_seat_that_leaves_during_the_deal_is_a_bot_on_its_turn", function()
    local d, _, B, sch, m = setup2({ firstDealer = 1 }); d:start()
    d:seatLeft(2); sch.pump()
    t.ok(m.round.turn ~= 2)
    for _, c in ipairs(B.calls) do t.ok(not (c.name == "humanTurn" and c.args[1].phase == "draw")) end
  end)
  t.test("a_watcher_starts_at_the_next_round", function()
    local d, _, _, sch = setup2({ firstDealer = 4 }); d:start(); sch.pump()
    local S = fv.newView(); d:addWatcher({ seat = nil, view = S })
    t.eq(S:last("notice").args[1], texts.watchNextRound()); t.eq(S:count("drew"), 0)
  end)
  t.test("a_spectator_reads_every_turn_by_name", function()
    local S = fv.newView()
    local d, _, _, sch = setup2({ firstDealer = 4, extra = { { seat = nil, view = S } } }); d:start(); sch.pump()
    t.eq(S:last("status").args[1], texts.turnOf("Alvesz")); t.eq(S:count("handChanged"), 0)
  end)
  ```

- [ ] **Step 2: Rodar e ver falhar**

  Rode `python3 tests/run.py test_director`. Esperado: os testes novos falham (`attempt to call a nil value
  (method 'playerDraw')`), e os antigos passam.

- [ ] **Step 3: Implementar**

  - Troque cada `self.view:` por um de dois ajudantes:
    - `self:tell(method, ...)`, para todos;
    - `self:tellSeat(seat, method, ...)`, para o membro daquele lugar.
  - Os textos por ponto de vista usam `self:say(function(member) return text end, withCoringa)`.
  - O tempo usa uma ficha de vez (`self.turnToken`, incrementada em `beginTurn` e em `seatLeft`): o
    `schedule(turnSeconds, ...)` só age se a ficha e a vez continuarem as mesmas.
  - Quando o tempo acaba ou o dono sai na vez dele:
    - na fase `draw`, `botDraw(seat)`;
    - na fase `discard`, `botDiscard(seat)`;
    - com `busy = true` antes.

- [ ] **Step 4: Rodar e ver passar**

  Rode `python3 tests/run.py`. Esperado: `OK`, com todos os testes antigos de `test_director` e `test_view`.

- [ ] **Step 5: Commit**

  Mensagem: `feat: diretor com plateia, lugares remotos, tempo de jogada e saída`.

---

### Task 5: Rede pura: aperto de mão, lado do anfitrião, lado do convidado

**Files:**
- Create: `Scripts/cacheta/net/handshake.lua`, `Scripts/cacheta/net/turned.lua`,
  `Scripts/cacheta/net/hostside.lua`, `Scripts/cacheta/net/guestside.lua`
- Test: `tests/test_handshake.lua`, `tests/test_turned.lua`, `tests/test_hostside.lua`,
  `tests/test_guestside.lua`, `tests/test_netloop.lua`

**Interfaces:**
- Consumes: `version`, `wire` e `seatmap` (Tarefa 3); o diretor da Tarefa 4 (`playerDraw`, `playerDiscard`,
  `audience` e `turnTimer`).
- Produces:
  - **Mensagens (PROTO 1):**

    | `t` | De → para | Campos |
    |---|---|---|
    | `hello` | convidado → anfitrião | `mod`, `proto` |
    | `welcome` | anfitrião → convidado | `mod`, `proto`, `cacheta = true`, `rules` |
    | `rules` | anfitrião → convidados | `rules`, ou `rules = false` quando a sala deixa de ser da Cacheta |
    | `start` | anfitrião → convidado | `seat` (global ou nil), `n`, `names = {[global]=nome}`, `rules` |
    | `ready` | convidado → anfitrião | — |
    | `v` | anfitrião → convidado | `m` (um de `VIEW_METHODS`), `a` (`table.pack` dos argumentos) |
    | `act` | convidado → anfitrião | `k = "draw"` com `pile`, ou `k = "discard"` com `id` (id da rede) |
    | `log` | convidado → anfitrião | `line` (só com o eco ligado, Tarefa 6) |

  - `VIEW_METHODS = { "roundStarted", "drew", "discarded", "handChanged", "status", "notice", "seatsChanged",
    "humanTurn", "roundEnded", "matchOver", "turnTimer" }`, exportado por `hostside`.
  - **handshake:**
    - `handshake.hello()` e `handshake.welcome(rules)`;
    - `handshake.judge(msg) -> "ok"|"version"`;
    - `handshake.Roster.new()`, com `:heard(peer, msg)`, `:status(peer) -> "ok"|"version"|"missing"`,
      `:blockers(peers) -> peers` (os que não estão `"ok"`, na ordem de entrada) e `:forget(peer)`.
  - **turned:**
    - `turned.view(view, map) -> view`: cada argumento com lugar vira lugar local. Isso inclui:
      - o argumento `seat`;
      - `round.seats`, `turn`, `dealer` e `hands`;
      - o índice de `seatsChanged`;
      - `result.seat`;
      - o `winnerSeat` de `matchOver`;
      - as chaves de `match.lives`.
    - `turned.round(round, map) -> proxy`: um metatable que lê o round real a cada acesso. Assim a View vê o monte,
      o lixo e as mãos mudarem.
  - **hostside:**
    - `Hostside.new({ send = fun(peer, msg), rand, after = fun(s, fn), permute = fun(n) -> array|nil })`;
    - `:watch(peer, seat|nil, seesAll) -> View`, que entra na plateia do diretor;
    - `:bind(director)`;
    - `:receive(peer, msg)`;
    - `:waitReady(peers, seconds, onGo = fun(missing))`;
    - `:wireId(realId) -> integer`.
  - **guestside:**
    - `Guestside.new({ host = peer, send = fun(peer, msg) })`;
    - `:attach(view, map)`;
    - `:receive(peer, msg)`;
    - `:draw(pile)`, `:discard(wireId)` e `:ready()`;
    - `.round` (a cópia pública, com os **lugares globais**; só a view anexada vê lugares locais, pelo `turned`).
  - **Formato na rede:**
    - Carta visível: `{ id = wireId, rank, suit }`. Carta escondida: `{ id = wireId }`.
    - O id da rede da carta `k` do núcleo é `permute(N)[k]`, com `N = 52 × DECKS`. Sem `permute`, o anfitrião usa
      uma permutação embaralhada com `rand`, nova a cada rodada.
    - O monte vai como número (a quantidade).
    - No convidado, o monte é feito de cartas provisórias com ids negativos únicos. Numa compra do monte, ele chama
      `view:rename(provisória, wireId)` e, se a carta veio com face, `view:reveal(card)`.
    - Num descarte de carta escondida, `view:reveal(card)` vem antes de `view:discarded`.
    - No `drew` com `reshuffled`, o anfitrião dá ids novos (nunca usados na rodada) às cartas de `round.monte` e à
      carta comprada. O convidado transforma as cartas do lixo, menos a do topo, em provisórias escondidas,
      chamando `rename` e depois `reveal({id})`.

- [ ] **Step 1: Escrever os testes**

  ```lua
  -- tests/test_handshake.lua
  t.test("same_version_is_ok_other_versions_are_not", function()
    t.eq(handshake.judge(handshake.hello()), "ok")
    local h = handshake.hello(); h.proto = h.proto + 1; t.eq(handshake.judge(h), "version")
    h = handshake.hello(); h.mod = "0.0.1"; t.eq(handshake.judge(h), "version")
  end)
  t.test("roster_blocks_missing_and_other_versions", function()
    local r = handshake.Roster.new()
    r:heard("A", handshake.hello()); local old = handshake.hello(); old.mod = "2.0.0"; r:heard("B", old)
    t.eq(r:blockers({ "A", "B", "C" }), { "B", "C" }); t.eq(r:status("C"), "missing")
    r:forget("A"); t.eq(r:status("A"), "missing")
  end)

  -- tests/test_turned.lua
  t.test("the_proxy_round_follows_the_real_one", function()
    local r = Round.new({ seats = { 1, 2, 3, 4 }, dealer = 4, rand = rng.new(3) })
    local p = turned.round(r, seatmap.new(2, 4))
    t.eq(p.turn, 4)                      -- vez do 1 global = 4 local
    t.eq(#p.hands[1], #r.hands[2])
    r:draw(1, "monte"); t.eq(#p.hands[4], 10); t.eq(#p.monte, #r.monte)
  end)
  t.test("view_calls_get_local_seats", function()
    local v = fv.newView(); local tv = turned.view(v, seatmap.new(3, 4))
    tv:drew(3, { id = 1 }, "monte", false); t.eq(v:last("drew").args[1], 1)
    tv:seatsChanged({ "a", "b", "c", "d" }); t.eq(v:last("seatsChanged").args[1], { "c", "d", "a", "b" })
    tv:matchOver(4, { lives = { 1, 2, 3, 4 } }); t.eq(v:last("matchOver").args[1], 2)
  end)

  -- tests/test_hostside.lua
  -- Ajudantes:
  --   startRound(opts) -> sent, host, r, view
  --     Hostside.new({ send = grava em sent[peer], rand = rng.new(7), after = noop, permute = opts.permute })
  --     r = Round.new({ seats = {1,2,3,4}, dealer = 4, rand = rng.new(7) })
  --     view = host:watch("B", 2, false); cada { peer, seat, seesAll } de opts.extra também ganha um watch
  --     roundStarted(r, fakeMatch()) em todas as views; devolve a view de "B"
  --   fakeMatch() = { players = { {name="A"}, {name="B"}, {name="C"}, {name="D"} }, lives = { 5, 5, 5, 5 } }
  --   fakeDirector() grava cada chamada como { "playerDraw", seat, pile } ou { "playerDiscard", seat, id }
  --   last(list) = list[#list]
  t.test("guest_round_has_own_hand_and_only_backs_of_others", function()
    local sent, host, r = startRound()
    local pr = sent.B[1].a[1]
    for _, c in ipairs(pr.hands[2]) do t.ok(c.rank and c.suit) end
    for _, s in ipairs({ 1, 3, 4 }) do for _, c in ipairs(pr.hands[s]) do t.eq(c.rank, nil); t.eq(c.suit, nil) end end
    t.eq(pr.monte, #r.monte); t.ok(pr.vira.rank)
  end)
  t.test("ids_on_the_wire_follow_the_round_permutation", function()
    local rev = function(n) local p = {}; for i = 1, n do p[i] = n + 1 - i end; return p end
    local _, host, r = startRound({ permute = rev })
    for _, c in ipairs(r.hands[2]) do t.eq(host:wireId(c.id), 105 - c.id) end
  end)
  t.test("a_new_round_gets_a_new_permutation", function()
    local _, host, _, view = startRound()
    local before = {}; for id = 1, 104 do before[id] = host:wireId(id) end
    view:roundStarted(Round.new({ seats = { 1, 2, 3, 4 }, dealer = 1, rand = rng.new(8) }), fakeMatch())
    local changed = 0; for id = 1, 104 do if host:wireId(id) ~= before[id] then changed = changed + 1 end end
    t.ok(changed > 52)
  end)
  t.test("other_draws_from_the_monte_are_hidden_lixo_draws_are_shown", function()
    local sent, _, r, view = startRound()
    view:drew(3, r.monte[#r.monte], "monte", false); t.eq(last(sent.B).a[2].rank, nil)
    view:drew(3, { id = r.vira.id, rank = 2, suit = "C" }, "lixo", false); t.eq(last(sent.B).a[2].rank, 2)
    view:drew(2, r.monte[#r.monte - 1], "monte", false); t.ok(last(sent.B).a[2].rank)
  end)
  t.test("a_card_reshuffled_from_the_lixo_comes_back_with_a_new_id", function()
    local sent, host, r, view = startRound()
    local old = {}
    for _ = 1, 5 do                              -- 5 descartes públicos
      local c = table.remove(r.hands[1]); table.insert(r.lixo, c); view:discarded(1, c)
      old[host:wireId(c.id)] = true
    end
    -- o reembaralho do Round: o lixo menos o topo vira o monte; depois a compra
    local top = table.remove(r.lixo); r.monte = r.lixo; r.lixo = { top }
    view:drew(3, table.remove(r.monte), "monte", true)
    for _, c in ipairs(r.monte) do t.eq(old[host:wireId(c.id)], nil) end
    local drawn = last(sent.B).a[2]; t.eq(drawn.rank, nil); t.eq(old[drawn.id], nil)
  end)
  t.test("spectators_see_backs_or_everything", function()
    local sent = startRound({ extra = { { "S", nil, false }, { "S2", nil, true } } })
    for _, c in ipairs(sent.S[1].a[1].hands[1]) do t.eq(c.rank, nil) end
    for _, c in ipairs(sent.S2[1].a[1].hands[1]) do t.ok(c.rank) end
  end)
  t.test("batida_melds_travel_with_faces", function()
    local sent, _, r, view = startRound()
    view:roundEnded({ seat = 3, melds = { { r.hands[3][1], r.hands[3][2], r.hands[3][3] } } }, fakeMatch())
    for _, c in ipairs(last(sent.B).a[1].melds[1]) do t.ok(c.rank) end
  end)
  t.test("actions_from_the_seat_owner_reach_the_director", function()
    local _, host, r = startRound(); local d = fakeDirector(); host:bind(d)
    host:receive("B", { t = "act", k = "draw", pile = "lixo" }); t.eq(d.calls[1], { "playerDraw", 2, "lixo" })
    local c = r.hands[2][1]
    host:receive("B", { t = "act", k = "discard", id = host:wireId(c.id) }); t.eq(d.calls[2], { "playerDiscard", 2, c.id })
  end)
  t.test("actions_from_unknown_peers_or_spectators_are_ignored", function()
    local _, host = startRound({ extra = { { "S", nil, false } } }); local d = fakeDirector(); host:bind(d)
    host:receive("X", { t = "act", k = "draw", pile = "monte" })
    host:receive("S", { t = "act", k = "draw", pile = "monte" })
    host:receive("B", { t = "act", k = "discard", id = 99999 })
    host:receive("B", { t = "v", m = "status", a = table.pack("oi") })
    t.eq(#d.calls, 0)
  end)
  t.test("wait_ready_goes_when_everyone_is_ready", function()
    local host, timers, got = Hostside.new({ send = function() end, rand = rng.new(1), after = function(_, fn) end }), nil, nil
    host:waitReady({ "B", "S" }, 20, function(missing) got = missing end)
    host:receive("B", { t = "ready" }); t.eq(got, nil)
    host:receive("S", { t = "ready" }); t.eq(got, {})
  end)
  t.test("wait_ready_times_out_with_the_missing", function()
    local fire; local host = Hostside.new({ send = function() end, rand = rng.new(1), after = function(_, fn) fire = fn end })
    local got; host:waitReady({ "B", "S" }, 20, function(m) got = m end)
    host:receive("B", { t = "ready" }); fire(); t.eq(got, { "S" })
  end)

  -- tests/test_guestside.lua
  -- Ajudantes:
  --   roundMsg() = { t = "v", m = "roundStarted", a = table.pack(publicRound, fakeMatch()) }, com
  --     publicRound = { seats = {1,2,3,4}, dealer = 4, turn = 1, vira, coringaRank, lixo = {}, monte = 5,
  --                     hands = 9 cartas por lugar: as do lugar 2 com face, as outras só { id } }
  --   attached() = Guestside.new({ host = "H", send = noop }), receive("H", roundMsg()),
  --     attach(fv.newView(), seatmap.new(2, 4)); devolve g, v
  t.test("messages_wait_until_the_view_is_attached", function()
    local g = Guestside.new({ host = "H", send = function() end }); local v = fv.newView()
    g:receive("H", roundMsg()); g:receive("H", { t = "v", m = "status", a = table.pack("x") })
    t.eq(#v.calls, 0)
    g:attach(v, seatmap.new(2, 4)); t.eq(v.calls[1].name, "roundStarted"); t.eq(v:last("status").args[1], "x")
  end)
  t.test("only_the_host_can_drive_the_view", function()
    local g, v = attached(); g:receive("X", { t = "v", m = "status", a = table.pack("x") }); t.eq(v:count("status"), 0)
  end)
  t.test("unknown_view_methods_are_ignored", function()
    local g, v = attached(); g:receive("H", { t = "v", m = "dispose", a = table.pack() }); t.eq(v:count("dispose"), 0)
  end)
  t.test("a_hidden_monte_draw_renames_a_placeholder", function()
    local g, v = attached()                       -- roundStarted com monte = 5, mapa seatmap.new(2,4)
    g:receive("H", { t = "v", m = "drew", a = table.pack(3, { id = 40 }, "monte", false) })
    local rn = v:last("rename"); t.ok(rn.args[1] < 0); t.eq(rn.args[2], 40)
    t.eq(#g.round.monte, 4); t.eq(g.round.hands[3][#g.round.hands[3]].id, 40)
  end)
  t.test("a_discard_reveals_the_card", function()
    local g, v = attached()
    g:receive("H", { t = "v", m = "drew", a = table.pack(3, { id = 40 }, "monte", false) })
    g:receive("H", { t = "v", m = "discarded", a = table.pack(3, { id = 40, rank = 7, suit = "H" }) })
    local i, j
    for k, c in ipairs(v.calls) do if c.name == "reveal" then i = k elseif c.name == "discarded" then j = k end end
    t.ok(i and j and i < j); t.eq(g.round.lixo[#g.round.lixo].id, 40)
  end)
  t.test("actions_are_sent_to_the_host", function()
    local out = {}; local g = Guestside.new({ host = "H", send = function(p, m) out[#out + 1] = { p, m } end })
    g:draw("lixo"); g:discard(40); g:ready()
    t.eq(out, { { "H", { t = "act", k = "draw", pile = "lixo" } }, { "H", { t = "act", k = "discard", id = 40 } }, { "H", { t = "ready" } } })
  end)
  ```

  Em `tests/test_netloop.lua`:
  - Monte um `Match` e um `Director` reais (`humans = {[1]=true,[2]=true}`), com a plateia
    `{ {seat=1, view=A}, {seat=2, view=host:watch("B", 2, false)} }`.
  - O laço: o `send` do anfitrião vai para `guest:receive("H", wire.decode(wire.encode(msg)))`, e o `send` do
    convidado vai para `host:receive("B", ...)`. O convidado tem `attach(B, seatmap.new(2, 4))`.
  - Na vez do lugar 2, o convidado joga `draw("monte")` e `discard(o primeiro id da mão dele)`. Na vez do lugar 1,
    `d:humanDraw("monte")` e `d:humanDiscard(o primeiro)`.

  ```lua
  t.test("a_round_played_over_the_wire_keeps_both_sides_in_step", function()
    -- 12 vezes de jogo, depois:
    t.eq(#guest.round.lixo, #m.round.lixo); t.eq(#guest.round.monte, #m.round.monte)
    for s = 1, 4 do t.eq(#guest.round.hands[s], #m.round.hands[s]) end   -- a cópia usa lugares globais
  end)
  t.test("privacy_scan_over_a_whole_match", function()
    -- joga até m.over; varre cada mensagem entregue ao convidado:
    -- nenhuma carta com rank em roundStarted.hands[outro], nem em drew(outro, carta, "monte", _)
    t.eq(leaks, 0)
  end)
  ```

- [ ] **Step 2: Rodar e ver falhar**

  Rode `python3 tests/run.py test_handshake test_turned test_hostside test_guestside test_netloop`.

  Esperado: `FALHOU`, com `module 'cacheta.net.handshake' not found` (e os equivalentes).

- [ ] **Step 3: Implementar os quatro módulos,** com as regras do bloco Interfaces.

  - `hostside` cria o mapa de ids no primeiro `roundStarted` de cada round, com a chave sendo a tabela do round. O
    mapa é compartilhado por todos os `watch`, para o mesmo id valer para todos.
  - `guestside` aplica a mudança na cópia **antes** de chamar a view, como o `Round` faz antes do diretor. Ele usa
    `turned.view` sobre a view anexada.

- [ ] **Step 4: Rodar e ver passar**

  Rode `python3 tests/run.py`. Esperado: `OK`.

- [ ] **Step 5: Commit**

  Mensagem: `feat: rede da Cacheta (aperto de mão, anfitrião, convidado) com cartas privadas`.

---

### Task 6: Canal Steam (`ue/steamnet.lua`)

**Files:**
- Create: `Scripts/cacheta/ue/steamnet.lua`
- Modify: `tests/fakeue.lua` (um `USteamProNetworking` falso: envia, fila de leitura e aceite)
- Test: `tests/test_steamnet.lua`

**Interfaces:**
- Consumes: `gamerefs.net` (Tarefa 2) e `wire` (Tarefa 3).
- Produces:
  - `steamnet.start()` e `steamnet.stop()`: a leitura no relógio, a cada 50 ms, lendo todos os pacotes disponíveis.
  - `steamnet.me() -> peer`, onde `peer` é o SteamID64 em string.
  - `steamnet.peerOf(playerState) -> peer|nil`.
  - `steamnet.allow(peers)`: aceita sessão só desses.
  - `steamnet.send(peer, msg) -> boolean`, que codifica com `wire` e envia confiável no canal do `gamerefs`.
  - `steamnet.onMessage(fn(peer, msg))`: um só tratador.
  - `steamnet.forwardLogs(peer|nil)`: o convidado manda cada linha nova do log como `{t="log", line}`.
    - O anfitrião grava as linhas em `Cacheta-<peer>.log`, ao lado do `Cacheta.log`, só com `CachetaDev : 1`.

- [ ] **Step 1: Escrever os testes**

  ```lua
  t.test("send_encodes_on_the_cacheta_channel_reliably", function()
    local ue = fakeue.install(); steamnet.start()
    t.ok(steamnet.send("765", { t = "hello" }))
    local p = ue.steam.sent[1]
    t.eq(p.peer, "765"); t.eq(p.channel, gamerefs.net.channel); t.eq(p.mode, gamerefs.net.reliable)
    t.eq(wire.decode(p.bytes), { t = "hello" })
  end)
  t.test("poll_delivers_every_waiting_packet_in_order", function()
    local ue = fakeue.install(); local got = {}
    steamnet.onMessage(function(peer, m) got[#got + 1] = { peer, m.t } end); steamnet.start()
    ue.steam.incoming("1", wire.encode({ t = "a" })); ue.steam.incoming("2", wire.encode({ t = "b" }))
    ue.clock.advance(0.05); t.eq(got, { { "1", "a" }, { "2", "b" } })
  end)
  t.test("bad_packets_are_dropped", function()
    local ue = fakeue.install(); local got = 0
    steamnet.onMessage(function() got = got + 1 end); steamnet.start()
    ue.steam.incoming("1", "lixo"); ue.clock.advance(0.05)
    t.eq(got, 0); t.ok(ue.logHas("net: pacote ruim"))
  end)
  t.test("sessions_are_accepted_only_from_room_members", function()
    local ue = fakeue.install(); steamnet.allow({ "1" }); steamnet.start()
    ue.steam.request("1"); ue.steam.request("9")
    t.eq(ue.steam.accepted, { "1" })
  end)
  ```

  Os nomes `ue.steam.*`, `ue.clock.advance` e `ue.logHas` são o que a `fakeue` ganha nesta tarefa. Siga os nomes
  já usados na `fakeue`, se forem outros.

- [ ] **Step 2: Rodar e ver falhar**

  Rode `python3 tests/run.py test_steamnet`. Esperado: `FALHOU`, com `module 'cacheta.ue.steamnet' not found`.

- [ ] **Step 3: Implementar,** com as funções e a conversão de `FSteamID` que a Tarefa 2 gravou em `gamerefs.net`.

- [ ] **Step 4: Rodar e ver passar**

  Rode `python3 tests/run.py`. Esperado: `OK`.

- [ ] **Step 5: Commit**

  Mensagem: `feat: canal Steam P2P da Cacheta com eco de log para testes`.

---

### Task 7: Cacheta na sala (`ue/room.lua`)

**Files:**
- Create: `Scripts/cacheta/ue/room.lua`
- Modify: `Scripts/main.lua` (`room.install()`), `tests/fakeue.lua` (o lobby, o catálogo e a tela da sala, na forma
  que a Tarefa 1 gravou)
- Test: `tests/test_room.lua`

**Interfaces:**
- Consumes:
  - `gamerefs.room` (Tarefa 1);
  - `roomrules`, os `texts` da sala e `handshake` (Tarefas 3 e 5);
  - `steamnet` (Tarefa 6).
- Produces:
  - `room.install()`: liga a leitura da sala no relógio.
  - `room.current() -> nil | { rules = Rules, role = "host"|"guest"|"spectator", host = peer, peers = {peer...} }`.
    Vale do momento em que a Cacheta é escolhida até a volta ao menu, e sobrevive à viagem para a mesa.
  - `room.onChange(fn)`.
- **No anfitrião:**
  - O seletor ganha "Cacheta". Escolher a Cacheta faz `ApplyHostGameModeSelection(carrierMode)`, deixa a variante
    em Paulista e:
    - esconde as configurações de `hiddenSettings`;
    - mostra Variante com a única opção `texts.variantOriginal()`;
    - limita Jogadores a `playerChoices`;
    - limita os lugares a `places`;
    - chama `SetTrucoLobbyTeamDisplayNames` com `texts.teamName()`.
  - Escolher outro modo, ou sair da sala, devolve o catálogo como estava.
  - O nome da sala ganha `texts.roomNamePrefix()` uma vez.
  - Cada `hello` passa pelo `Roster`; cada pessoa fora de `"ok"` aparece com `texts.noMod()` ou
    `texts.otherVersion()`.
  - Ao escolher a Cacheta, e a cada `hello` depois disso, o anfitrião manda `handshake.welcome(rules)` a quem está
    `"ok"`.
  - Ao trocar para outro modo, manda `{t="rules", rules=false}`.
  - Quem sai da sala sai do `Roster` (`forget`).
  - Com bloqueadores, o JOGAR fica segurado (pelo meio de `gamerefs.room.start`) e aparece `texts.needMod()`.
  - Mudança nas regras manda `{t="rules"}` para os convidados.
- **No convidado:**
  - Ao entrar numa sala, manda `hello` ao anfitrião.
  - Com `welcome.cacheta`, troca o painel e o seletor para os textos da Cacheta, só para mostrar.
  - Com `rules = false`, devolve o painel do jogo, e `room.current()` passa a ser `nil`.

- [ ] **Step 1: Escrever os testes**

  ```lua
  t.test("choosing_cacheta_selects_the_truco_room_underneath", function()
    local ue = roomWorld({ host = true }); ue.pickMode("Cacheta")
    t.eq(ue.lobby.selectedMode, gamerefs.room.carrierMode); t.ok(room.current().rules)
  end)
  t.test("cacheta_hides_the_truco_only_settings_and_offers_2_or_4", function()
    local ue = roomWorld({ host = true }); ue.pickMode("Cacheta")
    for _, id in ipairs(gamerefs.room.hiddenSettings) do t.eq(ue.catalog.visible(id), false) end
    t.eq(ue.catalog.choices(gamerefs.room.settings.players), { 2, 4 })
    t.eq(ue.catalog.choiceLabels(gamerefs.room.settings.variant), { texts.variantOriginal() })
  end)
  t.test("choosing_truco_again_restores_the_catalog", function()
    local ue = roomWorld({ host = true }); local before = ue.catalog.snapshot()
    ue.pickMode("Cacheta"); ue.pickMode("Truco"); t.eq(ue.catalog.snapshot(), before)
  end)
  t.test("leaving_the_room_restores_the_catalog", function()
    local ue = roomWorld({ host = true }); local before = ue.catalog.snapshot()
    ue.pickMode("Cacheta"); ue.leaveRoom(); t.eq(ue.catalog.snapshot(), before); t.eq(room.current(), nil)
  end)
  t.test("the_room_name_gets_the_prefix_once", function()
    local ue = roomWorld({ host = true, name = "Bar do Zé" }); ue.pickMode("Cacheta")
    t.eq(ue.roomName(), "Cacheta · Bar do Zé"); ue.tick(); t.eq(ue.roomName(), "Cacheta · Bar do Zé")
  end)
  t.test("a_guest_without_the_mod_blocks_the_start", function()
    local ue = roomWorld({ host = true, guests = { "7" } }); ue.pickMode("Cacheta"); ue.tick()
    t.eq(ue.rosterMark("7"), texts.noMod()); t.eq(ue.startBlocked(), true); t.ok(ue.noticeShown(texts.needMod()))
    ue.hello("7", handshake.hello()); ue.tick()
    t.eq(ue.rosterMark("7"), nil); t.eq(ue.startBlocked(), false)
  end)
  t.test("an_old_mod_is_marked_other_version", function()
    local ue = roomWorld({ host = true, guests = { "7" } }); ue.pickMode("Cacheta")
    local h = handshake.hello(); h.mod = "2.0.0"; ue.hello("7", h); ue.tick()
    t.eq(ue.rosterMark("7"), texts.otherVersion())
  end)
  t.test("rules_follow_the_lobby_values_and_reach_the_guests", function()
    local ue = roomWorld({ host = true, guests = { "7" } }); ue.pickMode("Cacheta")
    ue.lobby.set({ players = 2, turnSeconds = 45, spectators = false, seeCards = false }); ue.tick()
    t.eq(room.current().rules, roomrules.normalize({ players = 2, turnSeconds = 45, spectators = false, seeCards = false }))
    t.eq(ue.lastSent("7").t, "rules")
  end)
  t.test("a_guest_says_hello_and_shows_cacheta_on_welcome", function()
    local ue = roomWorld({ host = false, hostPeer = "1" }); ue.tick()
    t.eq(ue.lastSent("1").t, "hello")
    ue.deliver("1", handshake.welcome(roomrules.normalize({}))); ue.tick()
    t.eq(room.current().role, "guest"); t.ok(ue.panelShowsCacheta())
    ue.deliver("1", { t = "rules", rules = false }); ue.tick()
    t.eq(room.current(), nil); t.eq(ue.panelShowsCacheta(), false)
  end)
  t.test("the_host_welcomes_guests_once_cacheta_is_chosen", function()
    local ue = roomWorld({ host = true, guests = { "7" } }); ue.hello("7", handshake.hello()); ue.tick()
    t.eq(ue.lastSent("7"), nil)
    ue.pickMode("Cacheta"); ue.tick(); t.eq(ue.lastSent("7").t, "welcome")
    ue.pickMode("Truco"); ue.tick(); t.eq(ue.lastSent("7"), { t = "rules", rules = false })
  end)
  ```

  `roomWorld` é o ajudante da `fakeue` desta tarefa. Ele monta o lobby, o catálogo, a tela, o `steamnet` falso e
  as funções `pickMode`, `tick`, `hello`, `deliver` e `lastSent`, todos na forma de `gamerefs.room`.

- [ ] **Step 2: Rodar e ver falhar**

  Rode `python3 tests/run.py test_room`. Esperado: `FALHOU`, com `module 'cacheta.ue.room' not found`.

- [ ] **Step 3: Implementar `ue/room.lua`.**

  - Guarde o estado original de cada descritor tocado (`bVisible`, `Choices` e os textos), para devolver.
  - Tudo roda no relógio, a cada 100 ms, como o `menu.lua`.

- [ ] **Step 4: Rodar e ver passar**

  Rode `python3 tests/run.py`. Esperado: `OK`.

- [ ] **Step 5: Conferir no jogo, com um PC**

  - Abra uma sala privada com senha e escolha a Cacheta. Confira:
    - o painel da tabela do spec;
    - o nome da sala com o prefixo;
    - os lugares limitados.
  - Volte para o Truco e confira que o painel do Truco voltou inteiro. Sem `erro` no log.
  - Capturas: `f3_sala_cacheta` e `f3_sala_truco_volta`.

- [ ] **Step 6: Commit**

  Mensagem: `feat: Cacheta no seletor e no painel da sala, com marca de quem não tem o mod`.

---

### Task 8: Mesa online com um PC (anfitrião e bots)

**Files:**
- Create: `Scripts/cacheta/ue/tablegeom.lua`, extraído de `host.lua`: a mesa a partir do `ACapoteTrucoDeck` e dos
  pawns.
- Create: `Scripts/cacheta/ue/onlinetable.lua`
- Modify:
  - `Scripts/cacheta/ue/host.lua`, que passa a usar `tablegeom`;
  - `ue/cardview.lua`: a face escondida, `setFace(card)` e `rename(fromId, toId)`;
  - `ue/view.lua`: `turnTimer`, `reveal` e `rename`;
  - `ue/hud.lua`: `hud.timer(seconds|nil)`;
  - `Scripts/cacheta/game.lua`: `game.startOnline`;
  - `tests/fakeue.lua`.
- Test: `tests/test_onlinetable.lua`, `tests/test_view.lua`, `tests/test_hud.lua`, `tests/test_host.lua` (sem
  mudança de comportamento)

**Interfaces:**
- Consumes:
  - `gamerefs.online` (Tarefas 1 e 2);
  - `room.current()` (Tarefa 7);
  - o diretor (Tarefa 4);
  - `turned`, `hostside` e `guestside` (Tarefa 5);
  - `steamnet` (Tarefa 6).
- Produces:
  - `tablegeom.build(deck, pawnsInTurnOrderFromYou, opts) -> Table`, com a mesma forma de `Table` do `host.lua`.
    `opts.spectator` deixa `seats[1]` sem "você" e usa `gamerefs.online.spectatorCamera`.
  - `onlinetable.enter({ role, mySeat }, onReady(tbl, seats), { onSeatGone = fun(seat) })`,
    `onlinetable.release()` e `onlinetable.onLeave(fn)`. `onSeatGone` vem quando o `PlayerState` de um lugar some
    (checado a cada 500 ms).
    - `seats[g] = { seat = g, playerState, peer|nil, name, bot }`, em que `g` é a ordem da vez na mesa nativa.
  - `game.startOnline({ role, rules, hostPeer })`:
    - **Anfitrião:** os humanos são os lugares com `peer`.
      - O diretor tem `turnSeconds = rules.turnSeconds`.
      - A plateia é `turned.view(View, seatmap.new(hostSeat, n))`, mais um `watch` por convidado e um
        `watch(peer, nil, rules.seeCards)` por espectador.
      - Manda `start` a cada um, chama `waitReady(peers, 20, go)`, e `go` chama `seatLeft` dos que faltaram e depois
        `director:start()`.
      - Durante a partida, a cada 500 ms, um lugar cujo `PlayerState` sumiu vira bot (`director:seatLeft(seat)`).
        Um espectador que sumiu sai da plateia.
    - **Todos:** `onlinetable.onLeave` (o mapa vai trocar, por exemplo porque o anfitrião saiu) chama
      `game.stop()`.
    - **Convidado:** monta a View, faz `guest:attach(view, seatmap.new(mySeat, n))` e `guest:ready()`. Os controles
      chamam `guest:draw` e `guest:discard`.
    - **Online, a partida não pausa:** o `after` não é o pausável. A pausa abre, e `SAIR DA PARTIDA` sai da sala
      pelo caminho do jogo.

- [ ] **Step 1: Escrever os testes**

  ```lua
  -- tests/test_onlinetable.lua
  t.test("seats_are_listed_from_you_in_turn_order", function()
    local ue = trucoMatch({ players = 4, mine = 2 })        -- ajudante fakeue: deck com Seat0..3 e pawns
    local tbl, seats; onlinetable.enter({ role = "guest", mySeat = 2 }, function(t1, s) tbl, seats = t1, s end); ue.tick()
    t.eq(tbl.seats[1].pawn, seats[2].pawn); t.eq(tbl.seats[2].pawn, seats[3].pawn); t.eq(#tbl.seats, 4)
  end)
  t.test("two_players_sit_facing", function()
    local ue = trucoMatch({ players = 2, mine = 1 }); local tbl
    onlinetable.enter({ role = "host", mySeat = 1 }, function(t1) tbl = t1 end); ue.tick()
    t.eq(#tbl.seats, 2); t.eq(tbl.seats[2].pawn, ue.pawnFacing(tbl.seats[1].pawn))
  end)
  t.test("a_seat_whose_player_left_is_reported", function()
    local ue = trucoMatch({ players = 4, mine = 1 }); local gone = {}
    onlinetable.enter({ role = "host", mySeat = 1 }, function() end, { onSeatGone = function(s) gone[#gone + 1] = s end })
    ue.tick(); ue.dropPlayer(3); ue.clock.advance(0.5); t.eq(gone, { 3 })
  end)
  t.test("the_truco_is_frozen_on_the_host_only", function()
    local ue = trucoMatch({ players = 4, mine = 1 })
    onlinetable.enter({ role = "guest", mySeat = 1 }, function() end); ue.tick(); t.eq(ue.frozen, false)
    onlinetable.release()
    onlinetable.enter({ role = "host", mySeat = 1 }, function() end); ue.tick(); t.eq(ue.frozen, true)
  end)
  t.test("a_spectator_table_has_no_you", function()
    local ue = trucoMatch({ players = 4 }); local tbl
    onlinetable.enter({ role = "spectator" }, function(t1) tbl = t1 end); ue.tick()
    t.eq(tbl.cameraXf().loc, ue.spectatorCameraLoc())
  end)

  -- tests/test_view.lua
  t.test("hidden_cards_get_the_hidden_face_and_reveal_sets_the_real_one", function()
    local v, ue = viewWith(1)                    -- o ajudante que o test_view já tem, ampliado
    local r = publicRound({ hidden = { [2] = true } }); v:roundStarted(r, fakeMatch())
    local hid = r.hands[2][1].id
    t.eq(ue.faceOf(hid), gamerefs.online.hiddenFace)
    v:reveal({ id = hid, rank = 7, suit = "H" }); t.eq(ue.faceOf(hid), cards.atlasIndex({ rank = 7, suit = "H" }))
  end)
  t.test("rename_moves_the_actor_to_the_new_id", function()
    local v, ue = viewWith(1); v:roundStarted(publicRound({ monte = 3 }), fakeMatch())
    local actor = ue.actorOf(-1); v:rename(-1, 40); t.eq(ue.actorOf(40), actor); t.eq(ue.actorOf(-1), nil)
  end)
  t.test("turn_timer_reaches_the_hud", function()
    local v, ue, hudFake = viewWith(1); v:turnTimer(1, 30); t.eq(hudFake.timers, { 30 })
    v:turnTimer(2, nil); t.eq(hudFake.timers, { 30, "fora" })
  end)

  -- tests/test_hud.lua
  t.test("the_timer_uses_the_games_turn_timer", function()
    local ue = timerWorld(true); t.eq(hud.timer(30), true); t.eq(ue.timer.shown, 30)
    hud.timer(nil); t.eq(ue.timer.hidden, 1)
  end)
  t.test("without_the_turn_timer_the_status_counts", function()
    local ue = timerWorld(false); hud.status("Sua vez"); t.eq(hud.timer(30), false)
    ue.clock.advance(1); t.eq(ue.statusText(), texts.withSeconds("Sua vez", 29))
  end)
  ```

  Rode `python3 tests/run.py test_host` antes e depois da extração do `tablegeom`. Esperado: `OK` nos dois.

- [ ] **Step 2: Rodar e ver falhar**

  Rode `python3 tests/run.py test_onlinetable test_view test_hud`. Esperado: os novos falham, e os antigos passam.

- [ ] **Step 3: Implementar.**

  - `tablegeom` é extraído de `host.lua` sem mudar o comportamento offline.
  - A ordem `pawnsInTurnOrderFromYou` vem da ordem da vez na mesa nativa: `toLocal(i+1) = toLocal(i) + 1`.

- [ ] **Step 4: Rodar e ver passar**

  Rode `python3 tests/run.py`. Esperado: `OK`.

- [ ] **Step 5: Conferir no jogo, com um PC**

  - Sala privada com senha, Cacheta, 4 jogadores (você + 3 bots do jogo), tempo de 15 s, e o JOGAR da sala.
  - Confira:
    - a mesa da Cacheta sem nada do Truco;
    - o relógio contando;
    - deixar o tempo acabar faz o bot jogar e mostra `texts.timeUp()`;
    - Esc não para a partida;
    - uma partida inteira até o resultado e a volta, sem `erro` no log e sem dump novo.
  - Capturas: `f3_mesa_online` e `f3_relogio`.
  - Depois, a Cacheta offline pelo menu: confira a entrada e uma rodada, como na fase 2.

- [ ] **Step 6: Commit**

  Mensagem: `feat: mesa da Cacheta online (anfitrião) com relógio de vez e cartas escondidas`.

---

### Task 9: Partida a dois PCs

Precisa do usuário. Cada defeito achado aqui é corrigido com TDD:
1. um teste que falha, no módulo certo;
2. a correção;
3. a suíte inteira passando.

Use `superpowers:systematic-debugging`.

**Files:**
- Modify: o que os defeitos pedirem; `docs/notes/spike-fase3.md` (o roteiro e o resultado de cada sessão)
- Test: os testes dos módulos com defeito

**Interfaces:**
- Consumes: tudo das Tarefas 3 a 8.
- Produces: nada novo. A partida a dois funciona.

- [ ] **Step 1: Pacote novo**

  Rode `tools/pack.ps1` e peça ao usuário para atualizar o segundo PC. Confira a versão: o `hello` do convidado tem
  `mod = "3.0.0"`.

- [ ] **Step 2: Sessão A, jogador e jogador**

  Anfitrião + convidado + 2 bots, com o eco de log ligado. Uma partida inteira.

  Confira com o usuário:
  - o convidado vê a própria mão e o verso das outras;
  - a vez e o relógio aparecem nos dois PCs;
  - organizar a mão funciona no convidado;
  - nenhum `erro` no `Cacheta.log` nem no `Cacheta-<peer>.log`.

- [ ] **Step 3: Sessão B, saídas**

  - O convidado sai no meio: o anfitrião vê `texts.leftSeat` e o bot joga.
  - Nova partida em que o anfitrião sai: o convidado volta sem erro.

- [ ] **Step 4: Sessão C, espectador**

  O convidado entra como espectador, primeiro com "veem as cartas" desligado e depois ligado. Confira o que ele vê
  nos dois casos.

- [ ] **Step 5: Sessão D, sem o mod**

  No segundo PC, `Cacheta : 0` no `mods.txt`. Confira a marca `texts.noMod()` e o JOGAR segurado. Volte para
  `Cacheta : 1`.

- [ ] **Step 6: Commit** de cada correção, com o teste dela, e das notas.

  Mensagem das notas: `docs: sessões a dois PCs da fase 3`.

---

### Task 10: Entrega: roteiro "parece oficial online"

**Files:**
- Modify: `docs/notes/spike-fase3.md` (o resultado de cada item)

**Interfaces:**
- Consumes: tudo.

- [ ] **Step 1: Os 8 itens do critério de pronto do spec,** com dois PCs. Cada item ganha uma captura ou uma linha de
  log nas notas. Um item que falha volta para a Tarefa 9.

- [ ] **Step 2: Suíte inteira**

  Rode `python3 tests/run.py`. Esperado: `OK <n> testes`.

- [ ] **Step 3: Arrumação**

  - `CachetaDev : 0` em `../mods.txt`.
  - Feche só o PID do jogo que você abriu.
  - `ls ../../crash_*.dmp` mostra só o dump antigo.
  - `cmp` de `Onboarding_v1.sav` com o de `SaveGames.bak-fase3`: são iguais.
  - O menu volta para a Sinuca.

- [ ] **Step 4: Commit**

  Mensagem: `docs: entrega da fase 3 (Cacheta online em salas)`.
