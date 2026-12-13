--[[
  A mesa da Cacheta a partir do deck do Truco (as âncoras) e dos personagens sentados.
  pawns: na ordem da vez a partir de você (pawns[1] = você). opts.spectator: quem assiste não tem lugar; a
  vista é a gamerefs.online.spectatorCamera, do lado de pawns[1].

  Xf = { loc = {X,Y,Z}, rot = {Pitch,Yaw,Roll} }
  Table = {
    seats[i] = { xf, mesh, name, pawn }
    monte, vira, lixo, center, meldArea: Xf
    deck
    cameraXf() -> Xf
  }
]]
local gamerefs = require("cacheta.ue.gamerefs")

local tablegeom = {}

local TABLE_LIFT = 0.3
-- Jogos abertos no fim da rodada: a partir do centro, para o lado oposto ao do monte.
local MELD_AWAY = 9
-- Lixo: ao lado do monte, do lado oposto ao da vira (a DiscardAnchor do Truco fica atrás do monte e
-- o esconde de quem joga; captura f2_t4_top). A carta girada (-30°) não encosta no monte a 8,5 cm.
local LIXO_SIDE = 8.5

local function valid(o) return o ~= nil and o:IsValid() end

local function xf(loc, rot)
  return { loc = { X = loc.X, Y = loc.Y, Z = loc.Z }, rot = { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll } }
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

local function unit(dx, dy)
  local len = math.sqrt(dx * dx + dy * dy)
  if len < 1e-3 then return 1, 0 end
  return dx / len, dy / len
end

-- Onde fica a vista de quem assiste: atrás de pawns[1], acima da mesa.
function tablegeom.spectatorLoc(center, head)
  local cam = gamerefs.online.spectatorCamera
  local ox, oy = unit(head.X - center.X, head.Y - center.Y)
  return { X = center.X + ox * cam.back, Y = center.Y + oy * cam.back, Z = center.Z + cam.lift }
end

function tablegeom.build(deck, pawns, opts)
  opts = opts or {}
  local center = deck.TableCenter:K2_GetComponentLocation()
  local monte, vira = anchorXf(deck.StackAnchor), anchorXf(deck.ViraAnchor)
  local seats = {}
  for i, pawn in ipairs(pawns) do
    local ps = pawn.PlayerState
    seats[i] = {
      xf = xf(pawn:K2_GetActorLocation(), pawn:K2_GetActorRotation()),
      mesh = pawn.Mesh,
      name = valid(ps) and ps:GetPlayerName():ToString() or nil,
      pawn = pawn,
    }
  end

  -- de onde se olha (a cabeça de quem está em pawns[1], ou a vista de quem assiste) para o centro
  local head = pawns[1].Mesh:GetSocketLocation(FName("head"))
  local eye = opts.spectator and tablegeom.spectatorLoc(center, head) or head
  local dx, dy = unit(center.X - eye.X, center.Y - eye.Y)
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

  local camLoc = { X = eye.X, Y = eye.Y, Z = eye.Z }
  local pitch = opts.spectator and gamerefs.online.spectatorCamera.pitch or gamerefs.cameraPitch
  local camRot = { Pitch = pitch, Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }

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

return tablegeom
