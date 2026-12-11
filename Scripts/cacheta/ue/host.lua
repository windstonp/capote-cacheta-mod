--[[
  Mesa da Cacheta: a mesa do bar do tutorial do Truco (Paulista), parada no primeiro aviso do tutorial.
  Veja docs/notes/spike-mesa.md.

  Xf = { loc = {X,Y,Z}, rot = {Pitch,Yaw,Roll} }
  Table = {
    seats[i] = { xf, mesh, name, pawn, hand }  -- i = 1 é o humano; ordem: você, esquerda, frente, direita
                                               -- hand (bots): frame do leque na mão, verso (+Z) para a mesa
    monte, lixo, vira, center: Xf          -- deitados na mesa (cardview: identidade = face para cima)
    cameraXf() -> Xf                        -- câmera fixa da Cacheta
  }
]]
local log = require("cacheta.ue.log")
local fan_data = require("cacheta.fan_data")
local clock = require("cacheta.ue.clock")

local host = {}

local TABLE_WORLD = "L_Bar"
local TUTORIAL_VARIANT = 0      -- Paulista
local SEATS = 4
local POLL_MS = 300
local SETTLE_TICKS = 4          -- ~1,2 s com tudo pronto antes de assumir a mesa
local TIMEOUT_TICKS = 200       -- ~60 s
-- Pilhas, em cm a partir do centro, no eixo "direita" de quem está no assento 1.
local MONTE_OFFSET, VIRA_OFFSET, LIXO_OFFSET = -10, -23, 11
-- e todas um pouco além do centro, para a sua mão não cobrir as pilhas
local PILES_AHEAD = 7
local TABLE_LIFT = 0.3
-- Câmera: a partir da cabeça do jogador, em direção ao centro e para cima.
local CAM_FORWARD, CAM_UP = 12, 14
-- Ponto para onde a câmera olha: além do centro e um pouco acima, para pegar o rosto de quem está em frente.
local CAM_AIM_AHEAD, CAM_AIM_UP = 25, 12
-- Leque dos bots: a partir do socket da mão, em direção ao centro e para cima.
local BOT_HAND_FORWARD, BOT_HAND_UP = 6, 17
-- Rotação do frame do leque num frame (X para a mesa, Z para cima): +Z do leque para a mesa, +Y para cima.
local BOT_HAND_ROT = { Pitch = 0, Yaw = 90, Roll = -90 }

-- gm: o game mode da mesa que a Cacheta assumiu; se a mesa recarregar (mesmo mapa), ele some.
local state = { tbl = nil, cam = nil, gm = nil, entering = false }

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

local function build(gm)
  local center = gm.TrucoDeck.TableCenter:K2_GetComponentLocation()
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

  -- direção de quem está no assento 1 para o centro, e o "lado direito" dessa visão
  local me = seats[1].pawn.Mesh:GetSocketLocation(FName("head"))
  local dx, dy = center.X - me.X, center.Y - me.Y
  local len = math.sqrt(dx * dx + dy * dy)
  dx, dy = dx / len, dy / len
  local rx, ry = -dy, dx
  -- comprimento da carta (Y local) ao longo da visão; +90 deixa o topo da face virado para longe de você
  local yaw = math.deg(math.atan(dy, dx)) + 90
  local function onTable(offset)
    return {
      loc = {
        X = center.X + rx * offset + dx * PILES_AHEAD,
        Y = center.Y + ry * offset + dy * PILES_AHEAD,
        Z = center.Z + TABLE_LIFT,
      },
      rot = { Pitch = 0, Yaw = yaw, Roll = 0 },
    }
  end

  local camLoc = { X = me.X + dx * CAM_FORWARD, Y = me.Y + dy * CAM_FORWARD, Z = me.Z + CAM_UP }
  local km = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")

  for i = 2, SEATS do
    local sl = seats[i].mesh:GetSocketLocation(FName(fan_data.socket))
    local hx, hy = center.X - sl.X, center.Y - sl.Y
    local hl = math.sqrt(hx * hx + hy * hy)
    hx, hy = hx / hl, hy / hl
    local r = km:ComposeRotators(BOT_HAND_ROT, { Pitch = 0, Yaw = math.deg(math.atan(hy, hx)), Roll = 0 })
    seats[i].hand = {
      loc = { X = sl.X + hx * BOT_HAND_FORWARD, Y = sl.Y + hy * BOT_HAND_FORWARD, Z = sl.Z + BOT_HAND_UP },
      rot = { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll },
    }
  end
  local aim = { X = center.X + dx * CAM_AIM_AHEAD, Y = center.Y + dy * CAM_AIM_AHEAD, Z = center.Z + CAM_AIM_UP }
  local look = km:FindLookAtRotation(camLoc, aim)
  local camRot = { Pitch = look.Pitch, Yaw = look.Yaw, Roll = 0 }

  return {
    seats = seats,
    center = onTable(0),
    monte = onTable(MONTE_OFFSET),
    vira = onTable(VIRA_OFFSET),
    lixo = onTable(LIXO_OFFSET),
    cameraXf = function() return { loc = camLoc, rot = camRot } end,
  }, camLoc, camRot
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
