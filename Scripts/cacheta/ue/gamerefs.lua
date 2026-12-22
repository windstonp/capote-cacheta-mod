--[[
  Tudo o que a Cacheta usa do Capote: caminhos, classes, campos e números medidos no jogo.
  Só dados. Cada campo aponta a seção de docs/notes/spike-fase2.md que o decidiu.
  Uma atualização do Capote que mude nomes se ajusta aqui.
]]
local g = {}

-- Q1: a vista do assento é a câmera do próprio personagem (FollowCamera, presa à cabeça), girada pela
-- ControlRotation (o mouse olha em volta). Pitch inicial -22: rostos de todos, pilhas e a ponta da sua mão,
-- como a vista do Truco (f2_q9_lsc, quadro 01; com -40 o rosto de quem está em frente sai do quadro: f2_t5_seat).
g.camera = "pawn"
g.cameraPitch = -22

-- Q2: o Espaço nativo não chega à Cacheta (o tutorial congelado não liga a mão). O evento do personagem
-- BP_OnTrucoLookingAtHandChanged(on) levanta/abaixa a mão (lookingAtCards) e mostra as setas A/D.
g.look = "event"

-- Q3: leque do HandFanConfig do deck, medido com as 3 cartas do Truco presas ao card_socket_l.
g.hand = {
  socket = "card_socket_l",
  cfg = {
    MoveDuration = 0.35,
    MultiCardForwardOffset = 6.0,
    SingleCardForwardOffset = 4.7,
    PostFanSubtractOffset = { X = 0, Y = -5, Z = 0 },
    FanTransformScale = { X = 1.2, Y = 1.0, Z = 2.0 },
    PerCardZOffset = 0.1,
    FanAngleMultiplier = 18.0,
    FanAngleStartIndexOffset = 2.0,
    SingleCardYaw = 90.0,
    RotationOffset = { Pitch = 0, Yaw = -90, Roll = 0 },
  },
  fanAxis = "Yaw",
  -- Medido: com 3 cartas o leque vai de -36° a 18° (centro -9°, passo 27°).
  center = -9,
  step = 27,
  -- Abertura máxima: com 10 cartas, 81° (passo 9°) deixa os índices legíveis (captura f2_q3_ten_81).
  maxSpread = 81,
  -- A carta escolhida sobe 1,5 cm no -Y do socket (captura f2_q3_ten_54).
  liftAxis = "Y",
  lift = -1.5,
  -- As 3 cartas do Truco, relativas ao socket, da esquerda (slot 0) para a direita.
  trucoThree = {
    { loc = { X = -4.232, Y = -0.825, Z = -0.1 }, rot = { Pitch = 0, Yaw = -36, Roll = 0 } },
    { loc = { X = -1.126, Y = -2.111, Z = 0.0 }, rot = { Pitch = 0, Yaw = -9, Roll = 0 } },
    { loc = { X = 2.225, Y = -1.848, Z = 0.1 }, rot = { Pitch = 0, Yaw = 18, Roll = 0 } },
  },
}

-- Q3 (Tarefa 4): pose dos personagens à mesa. CurrentState (CharacterState) escolhe a pose base da
-- animação: 0 sentado à toa, 1 em pé, 2 sentado com as cartas na mesa (CardsIdle, como no Truco).
-- Com 2, o evento de olhar levanta e abaixa a mão (em 0, nos bots, não levanta). Captura f2_t4ws/f2_t4vs.
g.cardsPose = { field = "CurrentState", value = 2 }
g.lookEvent = "BP_OnTrucoLookingAtHandChanged"

-- Q3: a carta do Truco na mão mede 5,5 × 8,0 cm; a do 21 da Bete, 18,3 × 26,7. scale multiplica a
-- escala própria da carta do 21 (no mundo). Na identidade a face fica para o jogador (faceFix nulo).
g.card = { scale = 0.298, faceFix = { Pitch = 0, Yaw = 0, Roll = 0 } }

-- Q4: a entrada do Truco é ligada em C++ (ganchos não disparam com teclas reais): lemos as teclas.
-- São as do IMC_Player do jogo; Enter é o chat do jogo e fica de fora.
g.input = "keys"
g.keys = {
  left = "A", right = "D", confirm = "E", look = "SpaceBar", bater = "B", shift = "LeftShift", pause = "Escape",
  cursor = "LeftAlt",
}
-- Setas também funcionam (não estão mapeadas no jogo); o Alt da direita também mostra o cursor.
g.keyAliases = { left = "Left", right = "Right", cursor = "RightAlt" }
-- O mouse gira a câmera como no Truco (o clique esquerdo confirma, como o E), também com a mão
-- levantada; segurando Alt ele vira cursor e a câmera para, para clicar e arrastar cartas.
g.mouse = "whileAlt"

-- Q5: teclas do jogo que a Cacheta usa ou que mostrariam outro modo, engolidas por um contexto de
-- entrada criado pelo mod (prioridade alta). O E deixa de avançar o tutorial (não surgem balões).
g.trucoContext = { path = "/Game/0_Game/Input/Truco/IMC_Truco.IMC_Truco", remove = true }
g.swallow = { "E", "A", "D", "SpaceBar", "LeftShift", "H" }
g.swallowPriority = 1000
g.bubbles = "none"
-- Tarefa 6: o tutorial lê o E direto do teclado (nenhum contexto o engole). O passo 1 do roteiro
-- (diálogo) vira InputTask (ETrucoTutorialStepType 7) com um InputID que nunca chega.
g.tutorial = {
  data = "/Game/0_Game/Truco/Data/DA_TrucoTutorial.DA_TrucoTutorial",
  script = "PaulistaScript",
  lockStepType = 7,
  lockInputId = "CachetaPartida",
}
g.bubbleClass = "/Game/0_Game/Shared/Tutorial/BP_TutorialWidget.BP_TutorialWidget_C"

-- Q6: o HUD do Capote não liga sem uma partida de Capote, e o do Truco tem placar de times.
-- Status, dica e aviso: linhas do objetivo do tutorial (estilo do jogo). Assentos: plaquinhas 3D.
g.hud = {
  kind = "own",
  class = "/Game/0_Game/Shared/Tutorial/W_TutorialEntry.W_TutorialEntry_C",
  fields = {
    text = "TextBlock_105",
    lines = { "status", "hint", "notice" },
    -- posição na tela (pixels sem DPI): canto superior esquerdo, uma linha abaixo da outra
    x = 60, y = 120, dy = 70,
    zorder = 20,
    -- plaquinhas (Tarefa 7): CapoteRiveSeatTagComponent → widget → Board.RiveArtboard.BoundViewModel
    -- (SeatPlate, artboard TrucoTag). "ANTENOR · 5 VIDAS" não cabe na pílula (f2_t7_tags4): o nome fica
    -- nela e as vidas vão no chip de cima (o do PARCEIRO, com outro texto: f2_t7_tags9). eliminated
    -- escurece a pílula; cardShown é a carta do 21 da Bete.
    tagComponent = "CapoteRiveSeatTagComponent",
    tagName = "Name", tagTurn = "Turn", tagChip = "partner", tagChipText = "partnerLabel",
    tagOut = "eliminated", tagCard = "cardShown", tagColor = "teamColor",
    -- azul dos adversários: no Truco a Bete, em frente, é do seu time e fica vermelha (f2_t7_tags5)
    opponentColor = { R = 0.03, G = 0.15, B = 0.75, A = 1 },
  },
}

-- Coringa: o painel das manilhas do HUD do Truco (WBP_ManilhaPanel; no WBP_MainHUD fica no canto de cima
-- à direita, 35 da direita e 50 do topo, 320 × 128). O atlas dele é o do Truco (MI_CardFace_Truco_UI, 40
-- cartas): as imagens usam o M_CardFace_UI com o atlas das cartas da mesa (4 colunas × 13 linhas).
g.coringaPanel = {
  class = "/Game/0_Game/Shared/UI/HUD/WBP_ManilhaPanel.WBP_ManilhaPanel_C",
  faceMaterial = "/Game/0_Game/Materials/M_CardFace_UI.M_CardFace_UI",
  atlas = "/Game/0_Game/Textures/Atlas_Betejack_2.Atlas_Betejack_2",
  rows = 13,
  right = 35, top = 50, size = { X = 320, Y = 128 },
  zorder = 20,
}

-- Q7: textos da pausa no VM do Board (CapoteRivePause.Board.RiveArtboard.BoundViewModel).
-- fields: trocados por texts.pauseText. truco: os textos da mesa, trocados pelos da Cacheta (texts.PAUSE).
g.pause = {
  vm = "Board",
  fields = { "Leave.Label", "dialogTitle", "dialogLine", "kindValue" },
  -- COMO JOGAR fica o manual do jogo (os desenhos da aba do Truco não trocam por texto: f2_t6_how)
  truco = { "modeTitle", "playersHint", "summary", "s0", "s1", "p0.roleLabel" },
}

-- Q8: com o F10 fora das teclas do console do UE4SS, o próprio jogo abre e fecha a TV.
g.tv = "native"
g.tvKey = "F10"

-- Q9: a tela de carregamento do jogo (CapoteGameInstance Show/HideTravelLoadingScreen) segura a
-- entrada até a mesa ficar pronta. Reserva: SetManualCameraFade (só a cena; a interface fica).
g.loading = "loadingScreen"

-- Q10: ImportFileAsTexture2D + SetImageValue("Image") no bloco do seletor.
g.menuImage = "import"
g.menuImageField = "Image"

-- Q11: os sons do deck estão vazios no tutorial; estes são os MetaSounds de carta do jogo.
g.sounds = {
  shuffle = "/Game/0_Game/Sound/MS_Shuffle.MS_Shuffle",
  deal = "/Game/0_Game/Sound/MS_CardDealing.MS_CardDealing",
  play = "/Game/0_Game/Sound/MS_PlayCard.MS_PlayCard",
  select = "/Game/0_Game/Sound/MS_CardSelection.MS_CardSelection",
  take = "/Game/0_Game/Sound/MS_TakeCards.MS_TakeCards",
}

-- Q12: RegisterLoadMapPreHook dispara antes do mapa sair, e chamar a Unreal dentro dele funciona.
g.leave = "loadmap"

-- Fase 3 (spike-fase3, Tarefa 1): a sala local e a mesa online.
-- A sala da Cacheta é uma sala LOCAL (o anfitrião é o servidor): na dedicada o Truco roda no servidor do jogo
-- e o mod não para a partida nem passa mensagens. O painel é mexido pelas linhas do VM, não pelo catálogo.
g.room = {
  carrierMode = "Game.Mode.Truco",
  -- ids do catálogo (rooms_form_rules), para os nomes; o mod lê e muda os valores pelo painel (abaixo)
  settings = { variant = "Truco.Variant", players = "Truco.PlayerCount", turnSeconds = "Shared.TurnSeconds",
               spectators = "Shared.AllowSpectators", seeCards = "Shared.SpectatorsSeeCards" },
  hiddenSettings = { "Truco.TournamentMode", "Truco.BaralhoLimpo", "Truco.ResponseSeconds" },
  playerChoices = { 2, 4 },
  -- Criar a sala local: com EnabledChannels vazio (só na memória) IsDedicatedRoomCreationAvailable dá false
  -- e o CRIAR BAR cai no caminho local (falta conferir o código do bar). Plano B, testado: abrir o lobby local.
  create = {
    settings = "/Script/Capote.Default__CapoteRoomServiceSettings", channels = "EnabledChannels",
    library = "/Script/Capote.Default__CapoteRoomServiceLibrary", check = "IsDedicatedRoomCreationAvailable",
    openLobby = "OpenDefaultLobbyWithTravelLoadingScreen", listen = true,
    password = "/Script/Capote.Default__CapoteListenLobbyAccessSubsystem", setPassword = "SetHostedLobbyPassword",
  },
  -- O formulário do CRIAR BAR (CapoteRiveFrontend.RoomsVM; só na SALAS, Rooms:IsVisible(), e na aba 1). A
  -- lista cList é de todas as caixas: o jogo a enche ao abrir cada uma, e uma escolha muda pickedSlot e sobe
  -- pickClicks. Na caixa do modo: o0 Truco, o1 Capote, o2 Sinuca e o3…o7 escondidos; a escolha de o3 o jogo
  -- ignora (só fecha a lista). O modo do rascunho está em rooms_form_mode, no ValidationState.
  form = {
    screen = "CapoteRiveFrontend", vm = "RoomsVM", widget = "Rooms", tab = "TabIndex", createTab = 1,
    modeDrop = "cModeDrop", variantDrop = "cVariantDrop", open = "Open", value = "Value", clicks = "clicks",
    list = "cList", option = "o", options = 8, slot = 3, carrierSlot = 0,
    picked = "pickedSlot", pickClicks = "pickClicks", hidden = "Hidden", label = "Label", selected = "Selected",
    rows = { ["Truco.TournamentMode"] = "s0", ["Truco.BaralhoLimpo"] = "s1", ["Shared.AllowSpectators"] = "s2",
             ["Shared.SpectatorsSeeCards"] = "s3", ["Truco.PlayerCount"] = "s4", ["Shared.TurnSeconds"] = "s5",
             ["Truco.ResponseSeconds"] = "s6" },
    rowValue = "sel.Value", rowPrev = "sel.prevClicks",
    preview = { vm = "Preview", mode = "Mode", variant = "Variant" },
    create = "Create.clicks", formMode = "rooms_form_mode",
  },
  -- Os lugares (CapoteEnvironmentInfo): todos têm a mesa do Truco; e0 (BAR da Copa) é evento escondido.
  places = {
    vm = "PlacesVM",
    ids = { "Bar_Sunset", "Bar_Night", "Beach_Day", "Beach_Night" },
    tiles = { Bar_Sunset = "c0", Bar_Night = "C1", Beach_Day = "C2", Beach_Night = "c3" },
  },
  -- O seletor (CUSTOMIZAR → MODOS, CapoteRiveRoom.RulesVM): o espaço do Dominó vira a Cacheta. Clique real sobe
  -- mDomino.clicks e o jogo não faz nada; o mod marca State "current" na Cacheta e "idle" no Truco.
  picker = {
    vm = "RulesVM", slot = "mDomino", hiddenFlag = "dominoHidden", carrierTile = "mTruco",
    tiles = { "mTruco", "mCapote", "mSinuca", "mBetejack" },
    fields = { name = "Name", line = "line", photo = "photo", state = "State", art = "artHidden", clicks = "clicks" },
    states = { current = "current", idle = "idle", locked = "locked" },
    -- linhas do painel (RulesVM) e do cartão da sala (VM); o jogo reescreve modeDetail e r0.sel.Value a
    -- cada mudança: o mod compara e regrava
    rows = { ["Truco.Variant"] = "r0", ["Truco.TournamentMode"] = "r1", ["Truco.BaralhoLimpo"] = "R2",
             ["Shared.AllowSpectators"] = "r3", ["Shared.SpectatorsSeeCards"] = "r4", ["Truco.PlayerCount"] = "r5",
             ["Shared.TurnSeconds"] = "r6", ["Truco.ResponseSeconds"] = "r7" },
    summary = { vm = "VM", title = "modeTitle", detail = "modeDetail",
                rows = { ["Truco.Variant"] = "l0", ["Truco.TournamentMode"] = "l1", ["Truco.BaralhoLimpo"] = "l2",
                         ["Shared.AllowSpectators"] = "l3", ["Shared.SpectatorsSeeCards"] = "l4",
                         ["Truco.PlayerCount"] = "l5" } },
    hidden = "Hidden", label = "Label", value = "sel.Value",
    -- seletores respondem a contadores do VM (4 → 6 → 4; tempo 15/30/45/60 sem dar a volta);
    -- os botões liga/desliga respondem a tog.On
    next = "sel.nextClicks", prev = "sel.prevClicks", toggle = "tog.On",
    tip = "tipText", footnote = "footnote",
  },
  -- Leitura dos valores no anfitrião, no lugar (sem GetConfig()): CapoteMatchConfigSubsystem.CurrentConfig.
  -- "veem as cartas" vem do painel (IsSpectatorCardPrivacyEnabled não acompanha o botão).
  values = {
    subsystem = "CapoteMatchConfigSubsystem", config = "CurrentConfig",
    players = "PlayerCount", turnSeconds = "PresetConfig.SecondsToPlay",
    spectators = "LobbySettings.bAllowSpectators", seeCards = "r4",
  },
  -- A lista da sala (VM.Lineup.sN): o texto "sem o mod" vai em StatusTag.Status.
  roster = { vm = "VM", list = "Lineup", slot = "s", count = 6, name = "Name", status = "StatusTag.Status",
             bot = "bot", you = "you", organizer = "organizer" },
  -- COMEÇAR (VM.Start) só liga com todos prontos: o anfitrião segura deixando quem bloqueia "não pronto".
  -- Os botões da sala não respondem ao contador do VM (clique real).
  start = { vm = "VM", button = "Start", disabled = "Disabled", badge = "badge", status = "Status",
            gameState = "CapoteLobbyGameState", setReady = "SetTrucoLobbyPlayerReady", isReady = "IsLobbyPlayerReady" },
  -- Sala local não tem nome nem código à mostra: o "nome" da Cacheta é o título do cartão da sala.
  name = { vm = "VM", field = "modeTitle", barName = false },
}

g.online = {
  gameMode = "CapoteTrucoGameMode", gameState = "CapoteTrucoGameState",
  deck = "CapoteTrucoDeck",
  -- Lugar → controle → PlayerState: gm:GetControllerForSeat(i) (bots: BP_TrucoAIController_C, PlayerId < 0).
  seatController = "GetControllerForSeat",
  -- Parar o Truco: no primeiro quadro em que o game mode novo existe (fase 0, sem cartas), desligar na
  -- INSTÂNCIA. O CDO volta a true na viagem e o LoadMap não dispara (viagem sem recarregar o mapa).
  freeze = {
    flags = { bAutoStartFirstHand = false, bAutoAdvanceHands = false, bEnableTurnTimerForHumans = false },
    phase = "CurrentPhase", idlePhase = 0,
    endMatch = "EndMatch",
  },
  -- Face escondida: material dinâmico com o verso no lugar do atlas (o índice fora de 0–51 dá a volta).
  hiddenFace = {
    material = "MI_Card_Atlas_BeteJack", useAtlas = "UseAtlas", atlasParam = "Atlas Texture",
    back = "/Game/0_Game/Textures/T_cardBack_Blue_02.T_cardBack_Blue_02",
    atlas = "/Game/0_Game/Textures/Atlas_Betejack_2.Atlas_Betejack_2",
  },
  -- Relógio: um WBP_TurnTimer próprio na tela (o do WBP_MainHUD não aparece no Truco). O jogo não conta:
  -- o mod chama UpdateTimer a cada segundo. Layout padrão: faixa no topo, como o do jogo.
  timer = {
    class = "/Game/0_Game/Shared/UI/HUD/WBP_TurnTimer.WBP_TurnTimer_C", zorder = 30,
    show = "ShowTimer", update = "UpdateTimer", hide = "HideTimer",
  },
  -- Lugares no convidado (sem game mode): GameState.PlayerArray, PlayerState.SeatIndex (0 = o primeiro da
  -- vez) e o personagem em PawnPrivate. Com a ordem do anfitrião (PlayerIds), ela vale.
  playerSeat = "SeatIndex", playerPawn = "PawnPrivate", bot = "bIsABot",
  -- Vista de quem assiste: atrás do primeiro lugar, acima da mesa (a confirmar com dois PCs, Tarefa 9).
  spectatorCamera = { back = 90, lift = 120, pitch = -45 },
  -- Mudanças de lugar (saída de quem estava na mesa) e fim do mapa: conferidos a cada 500 ms.
  pollSeconds = 0.5,
}

-- O canal entre os mods (spike-fase3, Q10): a conexão da própria sala. Convidado → anfitrião pelo
-- ServerExecRPC (no Shipping não faz nada no servidor), anfitrião → convidado pelo ClientMessage com o tipo
-- "Cacheta" (nada aparece na tela). Ganchos leem o texto; quem é quem: PlayerState.PlayerId.
g.net = {
  kind = "rpc",
  toHost = "ServerExecRPC", toGuest = "ClientMessage",
  hookToHost = "/Script/Engine.PlayerController:ServerExecRPC",
  hookToGuest = "/Script/Engine.PlayerController:ClientMessage",
  channel = "Cacheta", prefix = "cacheta ",
  playerId = "PlayerId", hostState = { gameState = "CapoteLobbyGameState", field = "LobbyHostPlayerState" },
  pollSeconds = 0.05,
}

return g
