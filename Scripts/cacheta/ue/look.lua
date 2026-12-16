--[[
  Olhar a mão (Espaço), como nos outros modos: o seu personagem levanta a mão com as cartas e
  aparecem as setas A/D do jogo. gamerefs.look = "event": o evento do personagem faz tudo
  (spike-fase2 Q2); o Espaço do próprio jogo não chega à mesa da Cacheta.
]]
local gamerefs = require("cacheta.ue.gamerefs")
local localpc = require("cacheta.ue.localpc")
local log = require("cacheta.ue.log")

local look = {}

local state = { on = false, listener = nil }

local function valid(o) return o ~= nil and o:IsValid() end

local function myPawn()
  local pc = localpc.get()
  if not valid(pc) or not valid(pc.Pawn) then return nil end
  return pc.Pawn
end

function look.isOn() return state.on end

function look.set(on)
  on = on and true or false
  if state.on == on then return end
  state.on = on
  if state.listener then
    local ok, err = pcall(state.listener, on)
    if not ok then log("erro: mão: aviso: " .. tostring(err)) end
  end
  local pawn = myPawn()
  if pawn then pawn[gamerefs.lookEvent](pawn, on) end
end

function look.toggle() look.set(not state.on) end

-- fn(on) a cada mudança, antes de a mão mexer (o convidado online avisa o anfitrião); nil desliga.
function look.onChange(fn) state.listener = fn end

-- Fim da partida: abaixa a mão.
function look.reset() look.set(false) end

return look
