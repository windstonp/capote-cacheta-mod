--[[
  Leque de cartas na mão de um personagem, relativo ao socket da mão (gamerefs.hand).
  Fórmula medida nas 3 cartas do Truco (docs/notes/spike-fase2.md, Q3), com o passo encolhendo
  para caber até hand.maxSpread:
    θ_i = center + k·step, com k = i − (n+1)/2
    loc = (R·sin θ − PFS.X, −R·cos θ − PFS.Y, k·PerCardZOffset − PFS.Z), R = MultiCardForwardOffset·FanTransformScale.X
    rot = θ no eixo fanAxis
  PFS = PostFanSubtractOffset. Com 3 cartas dá θ = −36°, −9°, 18°, como no Truco.
]]
local handfan = {}

local function step(n, hand)
  if n <= 1 then return 0 end
  return math.min(hand.step, hand.maxSpread / (n - 1))
end

-- Ângulo de cada carta (graus, no eixo hand.fanAxis), da esquerda para a direita.
function handfan.angles(n, hand)
  local s, out = step(n, hand), {}
  for i = 1, n do out[i] = hand.center + (i - (n + 1) / 2) * s end
  return out
end

-- Transforms relativos ao socket, da esquerda para a direita: { { loc, rot }, ... }.
function handfan.slots(n, hand)
  local cfg = hand.cfg
  local r = cfg.MultiCardForwardOffset * cfg.FanTransformScale.X
  local pfs = cfg.PostFanSubtractOffset
  local out = {}
  for i, a in ipairs(handfan.angles(n, hand)) do
    local th = math.rad(a)
    local k = i - (n + 1) / 2
    local rot = { Pitch = 0, Yaw = 0, Roll = 0 }
    rot[hand.fanAxis] = a
    out[i] = {
      loc = { X = r * math.sin(th) - pfs.X, Y = -r * math.cos(th) - pfs.Y, Z = k * cfg.PerCardZOffset - pfs.Z },
      rot = rot,
    }
  end
  return out
end

-- A mesma carta, subida hand.lift no eixo hand.liftAxis (a carta em foco).
function handfan.lifted(xf, hand)
  local loc = { X = xf.loc.X, Y = xf.loc.Y, Z = xf.loc.Z }
  loc[hand.liftAxis] = loc[hand.liftAxis] + hand.lift
  return { loc = loc, rot = xf.rot }
end

return handfan
