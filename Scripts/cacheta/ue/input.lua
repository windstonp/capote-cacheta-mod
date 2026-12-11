--[[
  Entrada: clique do mouse, B e F10.
  A carta clicada é escolhida pela tela: os 4 cantos de cada carta clicável são projetados e o
  ponto do mouse é testado contra esses quadriláteros (controls.pick). O Plane da carta tem
  colisão sem espessura e o traço de Visibility atravessa a carta (ver ledger, Tarefa 9).
]]
local controls = require("cacheta.controls")
local cardview = require("cacheta.ue.cardview")
local log = require("cacheta.ue.log")

local input = {}

-- Cantos do /Engine/BasicShapes/Plane (100 × 100 uu, centrado), no espaço local do ator.
local CORNERS = {
  { X = -50, Y = -50, Z = 0 }, { X = 50, Y = -50, Z = 0 }, { X = 50, Y = 50, Z = 0 }, { X = -50, Y = 50, Z = 0 },
}

local state = { c = nil, candidates = function() return {} end, installed = false }

local function valid(o) return o ~= nil and o:IsValid() end
local function km() return StaticFindObject("/Script/Engine.Default__KismetMathLibrary") end

local function playerController()
  local gm = FindFirstOf("CapoteTrucoGameMode")
  if not valid(gm) then return nil end
  local pc = gm:GetControllerForSeat(0)
  return valid(pc) and pc or nil
end

-- fn() -> { { card = Card, target = Target }, ... }, do topo para baixo. Definido pelo jogo (game.lua).
function input.setCandidates(fn) state.candidates = fn end

local function quadOf(pc, actor)
  local t = actor:GetTransform()
  local q = {}
  for i, corner in ipairs(CORNERS) do
    local w = km():TransformLocation(t, corner)
    local s = {}
    if not pc:ProjectWorldLocationToScreen(w, s, false) then return nil end
    q[i] = { X = s.X, Y = s.Y }
  end
  return q
end

-- Alvo no ponto (x, y) do viewport, em pixels.
function input.targetAt(x, y)
  local pc = playerController()
  if not pc then return nil end
  local list = {}
  for _, c in ipairs(state.candidates()) do
    local a = cardview.existing(c.card)
    local q = a and quadOf(pc, a)
    if q then list[#list + 1] = { quad = q, target = c.target } end
  end
  return controls.pick({ X = x, Y = y }, list)
end

local function onClick()
  local c = state.c
  if not c or not c.active then return end
  local pc = playerController()
  if not pc then return end
  local m = {}
  if not pc:GetMousePosition(m, m) then return end
  c:click(input.targetAt(m.LocationX, m.LocationY))
end

local function guarded(name, fn)
  return function()
    ExecuteInGameThread(function()
      local ok, err = pcall(fn)
      if not ok then log("erro: input " .. name .. ": " .. tostring(err)) end
    end)
  end
end

-- Chamado uma vez quando o mod carrega.
function input.install(c)
  state.c = c
  if state.installed then return end
  state.installed = true
  RegisterKeyBind(Key.LEFT_MOUSE_BUTTON, guarded("clique", onClick))
  RegisterKeyBind(Key.B, guarded("B", function() if state.c then state.c:key("B") end end))
  RegisterKeyBind(Key.F10, guarded("F10", function() if state.c then state.c:key("F10") end end))
end

function input.setCursor(on)
  local pc = playerController()
  if pc then
    pc.bShowMouseCursor = on
    pc.bEnableClickEvents = on
  end
end

-- Para testes no console: dispara o que o clique dispararia num ponto do viewport.
function input.clickAt(x, y)
  local c = state.c
  if c and c.active then c:click(input.targetAt(x, y)) end
end

return input
