--[[
  Olhar a mão (Espaço), como nos outros modos: o seu personagem levanta a mão com as cartas e
  aparecem as setas A/D do jogo. gamerefs.look = "event": o evento do personagem faz tudo
  (spike-fase2 Q2); o Espaço do próprio jogo não chega à mesa da Cacheta.
]]
local gamerefs = require("cacheta.ue.gamerefs")

local look = {}

local state = { on = false }

local function valid(o) return o ~= nil and o:IsValid() end

local function myPawn()
  local gm = FindFirstOf("CapoteTrucoGameMode")
  if not valid(gm) then return nil end
  local pc = gm:GetControllerForSeat(0)
  if not valid(pc) or not valid(pc.Pawn) then return nil end
  return pc.Pawn
end

function look.isOn() return state.on end

function look.set(on)
  on = on and true or false
  if state.on == on then return end
  state.on = on
  local pawn = myPawn()
  if pawn then pawn[gamerefs.lookEvent](pawn, on) end
end

function look.toggle() look.set(not state.on) end

-- Fim da partida: abaixa a mão.
function look.reset() look.set(false) end

return look
