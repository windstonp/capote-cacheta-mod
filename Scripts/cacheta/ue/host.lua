--[[
  Mesa da Cacheta: a mesa do bar do tutorial do Truco (Paulista), parada no primeiro aviso do tutorial.
  Veja docs/notes/spike-mesa.md.

  Xf = { loc = {X,Y,Z}, rot = {Pitch,Yaw,Roll} }
  Table = {
    seats[i] = { xf, mesh, name, pawn }  -- i = 1 é o humano; ordem: você, esquerda, frente, direita
                                         -- mesh: o do personagem (as cartas vão no socket da mão)
    monte, vira: Xf                      -- as âncoras do deck do Truco (cardview: identidade = face para cima)
    lixo: Xf                             -- ao lado do monte, do lado oposto ao da vira
    center: Xf                           -- centro da mesa, com o topo das cartas longe de você
    meldArea: Xf                         -- onde abrem os jogos de quem bateu (longe das pilhas)
    cameraXf() -> Xf                     -- vista inicial do seu personagem (cabeça, olhando a mesa)
  }

  Na entrada, a tela de carregamento do jogo cobre a mesa até ela ficar pronta; na mesa, as teclas
  do Truco ficam desligadas. host.release() desfaz as duas coisas, e host.onLeave(fn) para a partida
  antes de o mapa sair.
]]
local log = require("cacheta.ue.log")
local gamerefs = require("cacheta.ue.gamerefs")
local clock = require("cacheta.ue.clock")

local host = {}

local TABLE_WORLD = "L_Bar"
local TUTORIAL_VARIANT = 0      -- Paulista
local SEATS = 4
local POLL_MS = 300
local SETTLE_TICKS = 4          -- ~1,2 s com tudo pronto antes de assumir a mesa
local TIMEOUT_TICKS = 200       -- ~60 s
local TABLE_LIFT = 0.3
-- Jogos abertos no fim da rodada: a partir do centro, para o lado oposto ao do monte.
local MELD_AWAY = 9
-- Lixo: ao lado do monte, do lado oposto ao da vira (a DiscardAnchor do Truco fica atrás do monte e
-- o esconde de quem joga; captura f2_t4_top). A carta girada (-30°) não encosta no monte a 8,5 cm.
local LIXO_SIDE = 8.5
-- A câmera é a do seu personagem (gamerefs.camera = "pawn"), presa à cabeça e girada pela
-- ControlRotation: o mouse olha em volta, como no Truco. Começa olhando o centro da mesa.

-- gm: o game mode da mesa que a Cacheta assumiu; se a mesa recarregar (mesmo mapa), ele some.
-- poses: { { pawn, value } } com a pose de antes de a Cacheta sentar todos com as cartas.
local state = { tbl = nil, gm = nil, entering = false, poses = {} }

local function valid(o) return o ~= nil and o:IsValid() end

-- O mapa do game mode (FindFirstOf("World") pode achar outro mundo, como o de transição).
local function worldName(gm)
  local w = gm:GetWorld()
  return valid(w) and w:GetFullName() or ""
end

-- O game mode é o da mesa do bar (a viagem pode parar em outro mapa, como o menu).
local function atTableMap(gm)
  return valid(gm) and worldName(gm):find(TABLE_WORLD, 1, true) ~= nil
end

local function xf(loc, rot)
  return { loc = { X = loc.X, Y = loc.Y, Z = loc.Z }, rot = { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll } }
end

-- Menu de pausa do Capote aberto (ele não pausa o mundo: IsGamePaused fica falso). O widget
-- CapoteRivePause fica sempre "visível"; o que muda é o Board dele (Hidden ↔ Visible).
local pause = { widget = nil, lookAgainAt = 0 }
function host.isPaused()
  if not valid(pause.widget) then
    if os.clock() < pause.lookAgainAt then return false end
    pause.lookAgainAt = os.clock() + 1
    pause.widget = FindFirstOf("CapoteRivePause")
    if not valid(pause.widget) then return false end
  end
  local board = pause.widget.Board
  return valid(board) and board:IsVisible()
end

function host.isAtTable()
  return state.tbl ~= nil and valid(state.gm)
end

-- Esconde tudo que é do Truco. Roda uma vez, no escuro, quando a mesa fica pronta: com as teclas do
-- jogo engolidas o tutorial não avança, então nada novo aparece depois.
function host.hideTruco()
  for _, c in ipairs(FindAllOf("CapoteTrucoCard") or {}) do
    if valid(c) then c:SetActorHiddenInGame(true) end
  end
  -- W_Tutorial_C: dicas do tutorial ("aperte Shift...") que aparecem quando o E avança os passos
  for _, name in ipairs({ "CapoteRiveTrucoHud", "CapoteRiveTrucoHudShell", "W_Tutorial_C" }) do
    for _, w in ipairs(FindAllOf(name) or {}) do
      if valid(w) and w:GetVisibility() ~= 1 then w:SetVisibility(1) end
    end
  end
  -- cada passo do tutorial (o E avança) cria um balão novo: esconde todos
  for _, popup in ipairs(FindAllOf("BP_TutorialWidget_C") or {}) do
    if valid(popup) and not popup.bHidden then popup:SetActorHiddenInGame(true) end
  end
  -- as plaquinhas dos assentos ficam: são o HUD da Cacheta (hud.lua)
end

-- Cortina (gamerefs.loading = "loadingScreen", spike-fase2 Q9): a tela de carregamento do jogo,
-- levantada logo depois de o mapa carregar (f2_t6_post), cobre a mesa até a Cacheta ficar pronta.
-- Sem fade de entrada, para nenhum quadro do tutorial aparecer.
local curtain = { up = false, fadeIn = nil }

local function curtainUp()
  local gi = FindFirstOf("CapoteGameInstance")
  if not valid(gi) then return end
  if not curtain.up then
    curtain.fadeIn = gi.TravelLoadingFadeInDuration
    gi.TravelLoadingFadeInDuration = 0
  end
  curtain.up = true
  gi:ShowTravelLoadingScreen() -- de novo a cada mapa: uma troca de mapa tira a tela
end

local function curtainDown()
  if not curtain.up then return end
  curtain.up = false
  local gi = FindFirstOf("CapoteGameInstance")
  if not valid(gi) then return end
  gi:HideTravelLoadingScreen(true)
  if curtain.fadeIn then gi.TravelLoadingFadeInDuration = curtain.fadeIn end
end

-- Teclas do Truco (spike-fase2 Q5): sem o IMC_Truco, F, Q, C, X, G e 1–4 não fazem nada; um
-- contexto da Cacheta por cima de todos engole as ações do jogo nas teclas da Cacheta (Shift mostraria
-- a ordem das cartas do Truco, H o manual). O PlayerController continua vendo as teclas, e o
-- input.lua as lê de lá.
local keysOff = { trucoPriority = nil, swallow = nil, swallowOn = false, made = 0 }

local function inputSubsystem()
  local sub = FindFirstOf("EnhancedInputLocalPlayerSubsystem")
  return valid(sub) and sub or nil
end

-- O contexto é criado uma vez (sob a GameInstance, que dura o jogo todo) e refeito se a Unreal o
-- recolher; cada um com nome novo, para nunca trombar com um que ainda espera a coleta.
local function swallowContext()
  if valid(keysOff.swallow) then return keysOff.swallow end
  local gi = FindFirstOf("CapoteGameInstance")
  keysOff.made = keysOff.made + 1
  local tag = "_" .. keysOff.made
  local ia = StaticConstructObject(StaticFindObject("/Script/EnhancedInput.InputAction"), gi, FName("Cacheta_IA_Swallow" .. tag))
  local imc = StaticConstructObject(StaticFindObject("/Script/EnhancedInput.InputMappingContext"), gi, FName("Cacheta_IMC_Swallow" .. tag))
  for _, key in ipairs(gamerefs.swallow) do imc:MapKey(ia, { KeyName = FName(key) }) end
  keysOff.swallow = imc
  return imc
end

local function trucoKeysOff()
  local sub = inputSubsystem()
  if not sub then return end
  local imc = StaticFindObject(gamerefs.trucoContext.path)
  if gamerefs.trucoContext.remove and keysOff.trucoPriority == nil and valid(imc) then
    local out = {}
    if sub:HasMappingContext(imc, out) then
      keysOff.trucoPriority = out.OutFoundPriority
      sub:RemoveMappingContext(imc, {})
    end
  end
  if #gamerefs.swallow > 0 and not keysOff.swallowOn then
    sub:AddMappingContext(swallowContext(), gamerefs.swallowPriority, {})
    keysOff.swallowOn = true
  end
end

-- O inverso da entrada: o IMC_Truco volta, com a prioridade que tinha, e depois o contexto sai.
local function trucoKeysBack()
  local sub = inputSubsystem()
  if keysOff.trucoPriority ~= nil then
    local priority = keysOff.trucoPriority
    keysOff.trucoPriority = nil
    local imc = StaticFindObject(gamerefs.trucoContext.path)
    if sub and valid(imc) then sub:AddMappingContext(imc, priority, {}) end
  end
  if keysOff.swallowOn then
    keysOff.swallowOn = false
    if sub and valid(keysOff.swallow) then sub:RemoveMappingContext(keysOff.swallow, {}) end
  end
end

-- O tutorial lê o E direto do teclado, fora dos contextos de entrada (sem o IMC_Player ele ainda
-- avança: f2_t6_e). O passo 1 (um diálogo, que o E confirma) vira uma tarefa de entrada que nunca
-- chega (gamerefs.tutorial), travado logo que o mapa carrega, antes de o tutorial começar: o E não
-- tem o que confirmar e a partida do Truco continua congelada (f2_t6_locks_sheet). É só na memória:
-- release() devolve o passo, e o tutorial de verdade continua igual.
local lock = { data = nil, step = nil, type = nil, input = nil }

local function unlockTutorial()
  local step, data = lock.step, lock.data
  if not step then return end
  lock.step, lock.data = nil, nil
  if not valid(data) then return end -- o mapa já saiu e levou o roteiro travado
  step.StepType = lock.type
  step.InputID = lock.input
end

-- Trava o roteiro que o jogo tem agora: se ele recarregou o roteiro depois da trava, a trava velha
-- é devolvida e o roteiro novo é travado.
local function lockTutorial()
  local ref = gamerefs.tutorial
  local data = StaticFindObject(ref.data)
  if not valid(data) then return end
  local step = data[ref.script].Steps[1]
  if lock.step then
    if step.StepType == ref.lockStepType then return end
    unlockTutorial()
  end
  lock.data, lock.step, lock.type, lock.input = data, step, step.StepType, step.InputID
  step.StepType = ref.lockStepType
  step.InputID = FName(ref.lockInputId)
  log("host: tutorial do Truco travado no primeiro passo")
end

-- Saída (gamerefs.leave = "loadmap", spike-fase2 Q12): o gancho de antes da troca de mapa para a
-- partida enquanto o mapa velho ainda existe. Armado só na mesa: a viagem até ela não é saída.
local leave = { fn = nil, armed = false }
local hooked = false

local function installHooks()
  if hooked then return end
  hooked = true
  RegisterLoadMapPostHook(function()
    -- só o mapa da mesa: se a viagem parar em outro (o menu), a tela fica livre
    if state.entering and atTableMap(FindFirstOf("CapoteTrucoGameMode")) then
      local ok, err = pcall(curtainUp)
      if not ok then log("erro: host: cortina: " .. tostring(err)) end
      ok, err = pcall(lockTutorial)
      if not ok then log("erro: host: tutorial: " .. tostring(err)) end
    end
  end)
  RegisterLoadMapPreHook(function()
    if not leave.armed then return end
    leave.armed = false
    log("host: o mapa vai trocar; encerrando a partida")
    local ok, err = pcall(leave.fn)
    if not ok then log("erro: host: saída: " .. tostring(err)) end
  end)
end

-- fn roda uma vez por partida, antes de o mapa da mesa sair.
function host.onLeave(fn)
  leave.fn = fn
  installHooks()
end

-- Devolve as teclas do Truco e o passo do tutorial, e tira a cortina. Pode ser chamado mais de uma vez.
function host.release()
  leave.armed = false
  trucoKeysBack()
  unlockTutorial()
  curtainDown()
end

-- O tutorial fica parado no primeiro aviso; só assume a mesa depois que ele aparece.
local function tutorialFrozen()
  local sub = FindFirstOf("TrucoTutorialSubsystem")
  return valid(sub) and sub:IsGameplayFrozen() and valid(FindFirstOf("BP_TutorialWidget_C"))
end

local function allSeated(gm)
  if gm:GetSeatCount() ~= SEATS then return false end
  for i = 0, SEATS - 1 do
    local ctl = gm:GetControllerForSeat(i)
    if not valid(ctl) or not valid(ctl.Pawn) then return false end
  end
  return true
end

local function anchorXf(comp) return xf(comp:K2_GetComponentLocation(), comp:K2_GetComponentRotation()) end

local function lixoBeside(monte, vira, rot)
  local vx, vy = vira.loc.X - monte.loc.X, vira.loc.Y - monte.loc.Y
  local vl = math.sqrt(vx * vx + vy * vy)
  if vl < 1e-3 then vx, vy, vl = -1, 0, 1 end
  return {
    loc = { X = monte.loc.X - vx / vl * LIXO_SIDE, Y = monte.loc.Y - vy / vl * LIXO_SIDE, Z = monte.loc.Z },
    rot = rot,
  }
end

local function build(gm)
  local deck = gm.TrucoDeck
  local center = deck.TableCenter:K2_GetComponentLocation()
  local monte, vira = anchorXf(deck.StackAnchor), anchorXf(deck.ViraAnchor)
  local seats = {}
  for i = 0, SEATS - 1 do
    local pawn = gm:GetControllerForSeat(i).Pawn
    local ps = pawn.PlayerState
    seats[i + 1] = {
      xf = xf(pawn:K2_GetActorLocation(), pawn:K2_GetActorRotation()),
      mesh = pawn.Mesh,
      name = valid(ps) and ps:GetPlayerName():ToString() or nil,
      pawn = pawn,
    }
  end

  -- direção de quem está no assento 1 para o centro
  local me = seats[1].pawn.Mesh:GetSocketLocation(FName("head"))
  local dx, dy = center.X - me.X, center.Y - me.Y
  local len = math.sqrt(dx * dx + dy * dy)
  dx, dy = dx / len, dy / len
  -- comprimento da carta (Y local) ao longo da visão; +90 deixa o topo da face virado para longe de você
  local yaw = math.deg(math.atan(dy, dx)) + 90
  local centerXf = { loc = { X = center.X, Y = center.Y, Z = center.Z + TABLE_LIFT }, rot = { Pitch = 0, Yaw = yaw, Roll = 0 } }
  local stack = deck.StackAnchor:K2_GetComponentLocation()
  local ax, ay = center.X - stack.X, center.Y - stack.Y
  local al = math.sqrt(ax * ax + ay * ay)
  if al < 1e-3 then ax, ay, al = 0, 0, 1 end
  local meldArea = {
    loc = { X = centerXf.loc.X + ax / al * MELD_AWAY, Y = centerXf.loc.Y + ay / al * MELD_AWAY, Z = centerXf.loc.Z },
    rot = centerXf.rot,
  }

  local camLoc = { X = me.X, Y = me.Y, Z = me.Z }
  local camRot = { Pitch = gamerefs.cameraPitch, Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }

  return {
    seats = seats,
    center = centerXf,
    meldArea = meldArea,
    monte = monte,
    vira = vira,
    lixo = lixoBeside(monte, vira, anchorXf(deck.DiscardAnchor).rot),
    deck = deck,
    cameraXf = function() return { loc = camLoc, rot = camRot } end,
  }, camRot
end

-- Todos sentados com as cartas na mesa, como no Truco (gamerefs.cardsPose).
local function takeCardsPose(tbl)
  local field, value = gamerefs.cardsPose.field, gamerefs.cardsPose.value
  state.poses = {}
  for _, seat in ipairs(tbl.seats) do
    local pawn = seat.pawn
    state.poses[#state.poses + 1] = { pawn = pawn, value = pawn[field] }
    pawn[field] = value
  end
end

-- Devolve a pose de antes (fim da partida).
function host.restorePose()
  local field = gamerefs.cardsPose.field
  for _, p in ipairs(state.poses) do
    if valid(p.pawn) then p.pawn[field] = p.value end
  end
  state.poses = {}
end

-- A vista é a câmera do seu personagem, olhando o centro da mesa (spike-fase2 Q1).
local function takeSeatView(gm, camRot)
  local pc = gm:GetControllerForSeat(0)
  pc:SetViewTargetWithBlend(pc.Pawn, 0, 0, 0, false)
  pc:SetControlRotation(camRot)
end

-- Leva o jogador à mesa. onReady(tbl) roda na game thread quando a mesa está parada e limpa;
-- onFail(reason), se dado, quando a mesa não fica pronta.
function host.enter(onReady, onFail)
  if state.entering then return false end
  installHooks()
  state.entering = true
  state.tbl, state.gm = nil, nil
  local started, startErr = pcall(function()
    FindFirstOf("CapoteGameInstance"):StartTrucoTutorialMatch(TUTORIAL_VARIANT)
  end)
  if not started then
    state.entering = false
    log("erro: host: a mesa não abriu: " .. tostring(startErr))
    if onFail then pcall(onFail, tostring(startErr)) end
    return false
  end
  log("host: indo para a mesa")
  local ticks, readyTicks, nextPoll = 0, 0, 0
  -- verifica a cada POLL_MS no relógio único (game thread)
  local poll
  clock.every(function(now)
    local ok, res = pcall(poll, now)
    if ok then return res end
    state.entering = false
    local okRelease, errRelease = pcall(host.release) -- devolve teclas, tutorial e cortina
    if not okRelease then log("erro: host: devolver: " .. tostring(errRelease)) end
    log("erro: host: " .. tostring(res))
    if onFail then pcall(onFail, tostring(res)) end
    return true
  end)
  poll = function(now)
    if not state.entering then return true end
    if now < nextPoll then return false end
    nextPoll = now + POLL_MS / 1000
    ticks = ticks + 1
    local gm = FindFirstOf("CapoteTrucoGameMode")
    local atTable = atTableMap(gm)
    -- reserva, se o gancho do mapa não travou; só no mapa da mesa (antes, a viagem recarrega o roteiro)
    if atTable then lockTutorial() end
    if atTable and allSeated(gm) and tutorialFrozen() then
      readyTicks = readyTicks + 1
      if readyTicks >= SETTLE_TICKS then
        state.entering = false
        host.hideTruco()
        trucoKeysOff()
        local tbl, camRot = build(gm)
        takeCardsPose(tbl)
        takeSeatView(gm, camRot)
        state.tbl, state.gm = tbl, gm
        leave.armed = leave.fn ~= nil
        log("host: mesa pronta (" .. #tbl.seats .. " assentos)")
        local ok, err = pcall(onReady, tbl)
        if not ok then log("erro: host onReady: " .. tostring(err)) end
        curtainDown() -- a mesa da Cacheta já está montada por trás
        return true
      end
    elseif ticks >= TIMEOUT_TICKS then
      state.entering = false
      host.release()
      log("erro: host: a mesa não ficou pronta em 60 s")
      if onFail then pcall(onFail, "timeout") end
      return true
    end
    return false
  end
  return true
end

-- Recalcula a mesa sem sair dela (mantém a câmera). Para o console de dev.
function host.rebuild()
  local gm = FindFirstOf("CapoteTrucoGameMode")
  if not valid(gm) then return nil end
  state.tbl, state.gm = build(gm), gm
  return state.tbl
end

-- Volta ao menu principal.
function host.leave()
  state.entering = false
  state.tbl, state.gm = nil, nil
  log("host: voltando ao menu")
  FindFirstOf("CapoteGameInstance"):OpenDefaultMainMenuWithTravelLoadingScreen()
end

return host
