--[[
  Entrada: clique do mouse, B e F10, lidos do PlayerController a cada quadro no relógio
  (game thread). RegisterKeyBind roda o callback numa thread do UE4SS: Lua fora da game thread
  no mesmo estado é o que corrompeu o registro na Tarefa 10, então não é usado.
  A carta clicada é escolhida pela tela: os 4 cantos de cada carta clicável são projetados e o
  ponto do mouse é testado contra esses quadriláteros (controls.pick). O Plane da carta tem
  colisão sem espessura e o traço de Visibility atravessa a carta (ver ledger, Tarefa 9).
]]
local controls = require("cacheta.controls")
local cardview = require("cacheta.ue.cardview")
local log = require("cacheta.ue.log")
local clock = require("cacheta.ue.clock")
local presses = require("cacheta.presses")

local input = {}

-- Cantos do /Engine/BasicShapes/Plane (100 × 100 uu, centrado), no espaço local do ator.
local CORNERS = {
  { X = -50, Y = -50, Z = 0 }, { X = 50, Y = -50, Z = 0 }, { X = 50, Y = 50, Z = 0 }, { X = -50, Y = 50, Z = 0 },
}

local state = {
  c = nil, candidates = function() return {} end, blocked = function() return false end, installed = false,
  cursor = false, wasBlocked = false,
}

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

-- fn() -> true enquanto cliques e teclas devem ser ignorados (menu de pausa aberto).
function input.setBlocked(fn) state.blocked = fn end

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

local KEYS = {
  { name = "LeftMouseButton", fire = onClick },
  { name = "B", fire = function() state.c:key("B") end },
  { name = "F10", fire = function() state.c:key("F10") end },
}

local function poll()
  local c = state.c
  if not c or not c.active then return end
  local pc = playerController()
  if not pc then return end
  local blocked = state.blocked()
  -- o menu de pausa pode deixar o modo Game ao fechar (e aí o 1º clique captura o mouse)
  if state.wasBlocked and not blocked and state.cursor then input.setCursor(true) end
  state.wasBlocked = blocked
  for _, k in ipairs(KEYS) do
    k.key = k.key or { KeyName = FName(k.name) }
    -- o detector anda mesmo bloqueado, para um toque da pausa não disparar ao voltar
    if state.presses:update(k.name, pc:IsInputKeyDown(k.key), pc:WasInputKeyJustPressed(k.key)) and not blocked then
      local ok, err = pcall(k.fire)
      if not ok then log("erro: input " .. k.name .. ": " .. tostring(err)) end
    end
  end
end

-- Chamado uma vez quando o mod carrega.
function input.install(c)
  state.c = c
  if state.installed then return end
  state.installed = true
  state.presses = presses.new()
  -- laço longo: um erro só vai para o log (o agendador tiraria um ticker que falha)
  clock.every(function()
    local ok, err = pcall(poll)
    if not ok then log("erro: input: " .. tostring(err)) end
    return false
  end)
end

-- Cursor livre na partida. No modo Game o primeiro clique faz o viewport capturar o mouse e o
-- GetMousePosition para de acompanhar o cursor (Tarefa 11): por isso GameAndUI sem trava.
function input.setCursor(on)
  state.cursor = on
  local pc = playerController()
  if not pc then return end
  pc.bShowMouseCursor = on
  pc.bEnableClickEvents = on
  local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
  if not valid(wbl) then return end
  if on then
    wbl:SetInputMode_GameAndUIEx(pc, nil, 0, false, false) -- 0 = EMouseLockMode::DoNotLock
  else
    wbl:SetInputMode_GameOnly(pc, false)
  end
end

-- Para testes no console: dispara o que o clique dispararia num ponto do viewport.
function input.clickAt(x, y)
  local c = state.c
  if c and c.active then c:click(input.targetAt(x, y)) end
end

return input
