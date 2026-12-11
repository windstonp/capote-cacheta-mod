--[[
  Textos na mesa (TextRenderActor): nome e vidas de cada assento e uma linha de status no centro.
  O seu rótulo (assento 1) não cabe acima da sua cabeça, que fica atrás da câmera: ele fica
  preso à câmera, no canto de cima à esquerda da sua mão.
]]
local texts = require("cacheta.texts")

local hud = {}

-- Rótulos dos bots dos lados: entre o bot e o centro da mesa (para entrarem na tela), SEAT_UP acima da mesa.
-- O da frente: ao lado da cabeça, à direita na tela (no meio do caminho cobriria o rosto, e acima sai do quadro);
-- maior, porque está mais longe.
local SEAT_TOWARD_CENTER, SEAT_UP, SEAT_SIZE = 0.5, 42, 4.5
local FRONT_SEAT, FRONT_SIDE, FRONT_UP, FRONT_SIZE = 3, 45, 5, 6
local STATUS_SIZE, STATUS_UP, STATUS_AHEAD = 4, 22, 15
local HUMAN_LABEL = { loc = { X = 60, Y = -34, Z = -3 }, rot = { Pitch = 0, Yaw = 180, Roll = 0 } }
local HUMAN_SIZE = 2.6
local WHITE = { R = 255, G = 255, B = 255, A = 255 }
local SHADOW = { R = 0, G = 0, B = 0, A = 255 }
-- Sombra: o mesmo texto em preto, um pouco atrás e deslocado para baixo/direita (fração do tamanho).
local SHADOW_BACK, SHADOW_SHIFT = 0.3, 0.06
local CENTER_H, CENTER_V = 1, 1 -- EHTA_Center, EVRTA_TextCenter

local state = { seats = {}, status = nil, actors = {} }

local function valid(o) return o ~= nil and o:IsValid() end
local function km() return StaticFindObject("/Script/Engine.Default__KismetMathLibrary") end

local function spawnOne(loc, rot, size, color)
  local cls = StaticFindObject("/Script/Engine.TextRenderActor")
  local w = FindFirstOf("GameModeBase"):GetWorld()
  local a = w:SpawnActor(cls, loc, rot)
  a:K2_SetActorLocationAndRotation(loc, rot, false, {}, false)
  local tr = a.TextRender
  tr:SetWorldSize(size)
  tr:SetHorizontalAlignment(CENTER_H)
  tr:SetVerticalAlignment(CENTER_V)
  tr:SetTextRenderColor(color)
  tr:SetText(FText(""))
  state.actors[#state.actors + 1] = a
  return a
end

-- Um texto = { front, shadow }.
local function spawnText(loc, rot, size)
  local back = km():GetForwardVector(rot)  -- o texto olha para +X; a sombra vai para -X
  local right = km():GetRightVector(rot)
  local up = km():GetUpVector(rot)
  local k = size * SHADOW_SHIFT
  local sl = {
    X = loc.X - back.X * SHADOW_BACK + right.X * k - up.X * k,
    Y = loc.Y - back.Y * SHADOW_BACK + right.Y * k - up.Y * k,
    Z = loc.Z - back.Z * SHADOW_BACK + right.Z * k - up.Z * k,
  }
  return { front = spawnOne(loc, rot, size, WHITE), shadow = spawnOne(sl, rot, size, SHADOW) }
end

-- Virado para a câmera: o texto do TextRender aparece para quem olha do +X do ator.
local function facing(loc, camLoc)
  local r = km():FindLookAtRotation(loc, camLoc)
  return { Pitch = r.Pitch, Yaw = r.Yaw, Roll = 0 }
end

local function compose(child, parent)
  local one = { X = 1, Y = 1, Z = 1 }
  local t = km():ComposeTransforms(km():MakeTransform(child.loc, child.rot, one), km():MakeTransform(parent.loc, parent.rot, one))
  local l, r, s = {}, {}, {}
  km():BreakTransform(t, l, r, s)
  return { X = l.X, Y = l.Y, Z = l.Z }, { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll }
end

function hud.init(tbl)
  hud.clear()
  local cam = tbl.cameraXf()
  local c = tbl.center.loc
  local dx, dy = c.X - cam.loc.X, c.Y - cam.loc.Y
  local len = math.sqrt(dx * dx + dy * dy)
  local statusLoc = { X = c.X + dx / len * STATUS_AHEAD, Y = c.Y + dy / len * STATUS_AHEAD, Z = c.Z + STATUS_UP }
  state.status = spawnText(statusLoc, facing(statusLoc, cam.loc), STATUS_SIZE)
  for i, seat in ipairs(tbl.seats) do
    if i == 1 then
      local loc, rot = compose(HUMAN_LABEL, cam)
      state.seats[i] = spawnText(loc, rot, HUMAN_SIZE)
    else
      local s = seat.xf.loc
      local loc
      if i == FRONT_SEAT then
        local head = seat.mesh:GetSocketLocation(FName("head"))
        local rx, ry = -dy / len, dx / len -- direita de quem olha da câmera
        loc = { X = head.X + rx * FRONT_SIDE, Y = head.Y + ry * FRONT_SIDE, Z = head.Z + FRONT_UP }
      else
        loc = {
          X = s.X + (c.X - s.X) * SEAT_TOWARD_CENTER,
          Y = s.Y + (c.Y - s.Y) * SEAT_TOWARD_CENTER,
          Z = c.Z + SEAT_UP,
        }
      end
      state.seats[i] = spawnText(loc, facing(loc, cam.loc), i == FRONT_SEAT and FRONT_SIZE or SEAT_SIZE)
    end
  end
end

local function setText(t, text)
  if not t then return end
  for _, a in ipairs({ t.front, t.shadow }) do
    if valid(a) then a.TextRender:SetText(FText(text or "")) end
  end
end

function hud.status(text) setText(state.status, text) end
function hud.seat(seat, text) setText(state.seats[seat], text) end

-- seats[i] = { name, lives, out, turn }
function hud.seats(seats)
  for i, s in ipairs(seats) do hud.seat(i, s.out and texts.out(s.name) or texts.seat(s.name, s.lives)) end
end

-- Até a Tarefa 7 (HUD do jogo): o aviso usa a linha de status e as dicas não aparecem.
function hud.notice(text) hud.status(text) end
function hud.hint(_) end

function hud.clear()
  for _, a in ipairs(state.actors) do
    if valid(a) then a:K2_DestroyActor() end
  end
  state.seats, state.status, state.actors = {}, nil, {}
end

return hud
