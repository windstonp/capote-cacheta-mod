--[[
  Mesa da Cacheta: a mesa do bar do tutorial do Truco (Paulista), parada no primeiro aviso do tutorial.
  Veja docs/notes/spike-mesa.md.

  Xf = { loc = {X,Y,Z}, rot = {Pitch,Yaw,Roll} }
  Table = {
    seats[i] = { xf, mesh, name, pawn }   -- i = 1 é o humano; ordem: você, esquerda, frente, direita
    monte, lixo, vira, center: Xf          -- deitados na mesa, com o verso para cima (Roll 0)
    cameraXf() -> Xf                        -- câmera fixa da Cacheta
  }
]]
local log = require("cacheta.ue.log")

local host = {}

local TABLE_WORLD = "L_Bar"
local TUTORIAL_VARIANT = 0      -- Paulista
local SEATS = 4
local POLL_MS = 300
local SETTLE_TICKS = 4          -- ~1,2 s com tudo pronto antes de assumir a mesa
local TIMEOUT_TICKS = 200       -- ~60 s
-- Pilhas, em cm a partir do centro, no eixo "direita" de quem está no assento 1.
local MONTE_OFFSET, VIRA_OFFSET, LIXO_OFFSET = -8, -19, 8
local TABLE_LIFT = 0.3
-- Câmera: a partir da cabeça do jogador, em direção ao centro e para cima.
local CAM_FORWARD, CAM_UP = 12, 14
-- Ponto para onde a câmera olha: além do centro e um pouco acima, para pegar o rosto de quem está em frente.
local CAM_AIM_AHEAD, CAM_AIM_UP = 25, 12

local state = { tbl = nil, cam = nil, entering = false }

local function valid(o) return o ~= nil and o:IsValid() end

local function worldName()
  local w = FindFirstOf("World")
  return valid(w) and w:GetFullName() or ""
end

local function xf(loc, rot)
  return { loc = { X = loc.X, Y = loc.Y, Z = loc.Z }, rot = { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll } }
end

function host.isAtTable()
  return state.tbl ~= nil and worldName():find(TABLE_WORLD, 1, true) ~= nil
end

-- Esconde tudo que é do Truco. Pode ser chamado de novo a qualquer momento (o vigia do jogo chama).
function host.hideTruco()
  for _, c in ipairs(FindAllOf("CapoteTrucoCard") or {}) do
    if valid(c) then c:SetActorHiddenInGame(true) end
  end
  for _, name in ipairs({ "CapoteRiveTrucoHud", "CapoteRiveTrucoHudShell" }) do
    local w = FindFirstOf(name)
    if valid(w) and w:GetVisibility() ~= 1 then w:SetVisibility(1) end
  end
  local popup = FindFirstOf("BP_TutorialWidget_C")
  if valid(popup) then popup:SetActorHiddenInGame(true) end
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
  local yaw = math.deg(math.atan(dy, dx)) - 90 -- eixo Y local (comprimento da carta) apontando para longe
  local function onTable(offset)
    return {
      loc = { X = center.X + rx * offset, Y = center.Y + ry * offset, Z = center.Z + TABLE_LIFT },
      rot = { Pitch = 0, Yaw = yaw, Roll = 0 },
    }
  end

  local camLoc = { X = me.X + dx * CAM_FORWARD, Y = me.Y + dy * CAM_FORWARD, Z = me.Z + CAM_UP }
  local km = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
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

-- Leva o jogador à mesa. onReady(tbl) roda na game thread quando a mesa está parada e limpa.
function host.enter(onReady)
  if state.entering then return false end
  state.entering = true
  state.tbl = nil
  FindFirstOf("CapoteGameInstance"):StartTrucoTutorialMatch(TUTORIAL_VARIANT)
  log("host: indo para a mesa")
  local ticks, readyTicks = 0, 0
  LoopAsync(POLL_MS, function()
    ExecuteInGameThread(function()
      if not state.entering then return end
      ticks = ticks + 1
      local gm = FindFirstOf("CapoteTrucoGameMode")
      if worldName():find(TABLE_WORLD, 1, true) and valid(gm) and allSeated(gm) and tutorialFrozen() then
        readyTicks = readyTicks + 1
        if readyTicks >= SETTLE_TICKS then
          state.entering = false
          host.hideTruco()
          local tbl, camLoc, camRot = build(gm)
          state.cam = takeCamera(gm, camLoc, camRot)
          state.tbl = tbl
          log("host: mesa pronta (" .. #tbl.seats .. " assentos)")
          local ok, err = pcall(onReady, tbl)
          if not ok then log("erro: host onReady: " .. tostring(err)) end
        end
      elseif ticks >= TIMEOUT_TICKS then
        state.entering = false
        log("erro: host: a mesa não ficou pronta em 60 s")
      end
    end)
    return not state.entering and ticks > 0
  end)
  return true
end

-- Volta ao menu principal.
function host.leave()
  state.entering = false
  if valid(state.cam) then state.cam:K2_DestroyActor() end
  state.cam, state.tbl = nil, nil
  log("host: voltando ao menu")
  FindFirstOf("CapoteGameInstance"):OpenDefaultMainMenuWithTravelLoadingScreen()
end

return host
