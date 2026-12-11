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
    cameraXf() -> Xf                     -- câmera fixa da Cacheta
  }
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
-- Câmera: a partir da cabeça do jogador, em direção ao centro e para cima.
local CAM_FORWARD, CAM_UP = 12, 14
-- Ponto para onde a câmera olha: além do centro e um pouco acima, para pegar o rosto de quem está em frente.
local CAM_AIM_AHEAD, CAM_AIM_UP = 25, 12

-- gm: o game mode da mesa que a Cacheta assumiu; se a mesa recarregar (mesmo mapa), ele some.
-- poses: { { pawn, value } } com a pose de antes de a Cacheta sentar todos com as cartas.
local state = { tbl = nil, cam = nil, gm = nil, entering = false, poses = {} }

local function valid(o) return o ~= nil and o:IsValid() end

-- O mapa do game mode (FindFirstOf("World") pode achar outro mundo, como o de transição).
local function worldName(gm)
  local w = gm:GetWorld()
  return valid(w) and w:GetFullName() or ""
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

-- Esconde tudo que é do Truco. Pode ser chamado de novo a qualquer momento (o vigia do jogo chama).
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
  for _, c in ipairs(FindAllOf("CapoteRiveSeatTagComponent") or {}) do
    if valid(c) then c:SetVisibility(false, true) end
  end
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

  local camLoc = { X = me.X + dx * CAM_FORWARD, Y = me.Y + dy * CAM_FORWARD, Z = me.Z + CAM_UP }
  local km = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")

  local aim = { X = center.X + dx * CAM_AIM_AHEAD, Y = center.Y + dy * CAM_AIM_AHEAD, Z = center.Z + CAM_AIM_UP }
  local look = km:FindLookAtRotation(camLoc, aim)
  local camRot = { Pitch = look.Pitch, Yaw = look.Yaw, Roll = 0 }

  return {
    seats = seats,
    center = centerXf,
    meldArea = meldArea,
    monte = monte,
    vira = vira,
    lixo = lixoBeside(monte, vira, anchorXf(deck.DiscardAnchor).rot),
    deck = deck,
    cameraXf = function() return { loc = camLoc, rot = camRot } end,
  }, camLoc, camRot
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

local function takeCamera(gm, camLoc, camRot)
  local cls = StaticFindObject("/Script/Engine.CameraActor")
  local cam = gm:GetWorld():SpawnActor(cls, camLoc, camRot)
  -- o SpawnActor embaralha a rotação: acerta depois de criar
  cam:K2_SetActorLocationAndRotation(camLoc, camRot, false, {}, false)
  gm:GetControllerForSeat(0):SetViewTargetWithBlend(cam, 0.5, 0, 0, false)
  return cam
end

-- Leva o jogador à mesa. onReady(tbl) roda na game thread quando a mesa está parada e limpa;
-- onFail(reason), se dado, quando a mesa não fica pronta.
function host.enter(onReady, onFail)
  if state.entering then return false end
  state.entering = true
  state.tbl, state.gm = nil, nil
  FindFirstOf("CapoteGameInstance"):StartTrucoTutorialMatch(TUTORIAL_VARIANT)
  log("host: indo para a mesa")
  local ticks, readyTicks, nextPoll = 0, 0, 0
  -- verifica a cada POLL_MS no relógio único (game thread)
  local poll
  clock.every(function(now)
    local ok, res = pcall(poll, now)
    if ok then return res end
    state.entering = false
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
    if valid(gm) and worldName(gm):find(TABLE_WORLD, 1, true) and allSeated(gm) and tutorialFrozen() then
      readyTicks = readyTicks + 1
      if readyTicks >= SETTLE_TICKS then
        state.entering = false
        host.hideTruco()
        local tbl, camLoc, camRot = build(gm)
        takeCardsPose(tbl)
        state.cam = takeCamera(gm, camLoc, camRot)
        state.tbl, state.gm = tbl, gm
        log("host: mesa pronta (" .. #tbl.seats .. " assentos)")
        local ok, err = pcall(onReady, tbl)
        if not ok then log("erro: host onReady: " .. tostring(err)) end
        return true
      end
    elseif ticks >= TIMEOUT_TICKS then
      state.entering = false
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
  if valid(state.cam) then state.cam:K2_DestroyActor() end
  state.cam, state.tbl, state.gm = nil, nil, nil
  log("host: voltando ao menu")
  FindFirstOf("CapoteGameInstance"):OpenDefaultMainMenuWithTravelLoadingScreen()
end

return host
