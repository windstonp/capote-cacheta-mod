--[[
  Entrada: as teclas do jogo (gamerefs.keys: A/D, E, B, Shift, Espaço) e o mouse, lidos do
  PlayerController a cada quadro no relógio (game thread). O F10 é do jogo (a TV do bar).
  O Espaço levanta a mão (look) sem prender a câmera. Com gamerefs.mouse = "whileAlt", o mouse gira
  a câmera como no Truco e o clique esquerdo confirma (como o E); segurando Alt ele vira cursor
  (para clicar e arrastar cartas) e a câmera para.
  RegisterKeyBind roda o callback numa thread do UE4SS: Lua fora da game thread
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
local gamerefs = require("cacheta.ue.gamerefs")
local look = require("cacheta.ue.look")

local input = {}

-- Cantos do /Engine/BasicShapes/Plane (100 × 100 uu, centrado), no espaço local do ator.
local CORNERS = {
  { X = -50, Y = -50, Z = 0 }, { X = 50, Y = -50, Z = 0 }, { X = 50, Y = 50, Z = 0 }, { X = -50, Y = 50, Z = 0 },
}

local state = {
  c = nil, candidates = function() return {} end, blocked = function() return false end, installed = false,
  cursor = false, wasBlocked = false, lookFrozen = false, alt = false,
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

local function mouseTarget(pc)
  local m = {}
  if not pc:GetMousePosition(m, m) then return nil end
  return input.targetAt(m.LocationX, m.LocationY)
end

-- Botão esquerdo: guarda o alvo ao apertar; ao soltar sobre outra carta é arrasto, senão clique.
local function onMousePress(pc) state.mouseFrom = mouseTarget(pc) end
local function onMouseRelease(pc)
  local from = state.mouseFrom
  state.mouseFrom = nil
  local to = mouseTarget(pc)
  if from and to and from.kind == "card" and to.kind == "card" and from.card.id ~= to.card.id then
    state.c:drag(from, to)
  else
    state.c:click(from)
  end
end

-- O cursor aparece se a partida quer cursor (setCursor) e o modo do mouse deixa (Alt segurado).
local function cursorWanted()
  return state.cursor and (gamerefs.mouse == "always" or state.alt)
end

-- Com o cursor na tela a câmera fica parada: no modo GameAndUI o viewport captura o mouse enquanto
-- o botão está apertado, e o arrasto de uma carta giraria a câmera (f2_t5_d1). Na Unreal ignorar o
-- olhar é um contador, por isso só se pede na troca.
local function freezeLook(pc, on)
  if state.lookFrozen == on then return end
  state.lookFrozen = on
  pc:SetIgnoreLookInput(on)
end

local function applyCursor()
  local on = cursorWanted() and true or false
  local pc = playerController()
  if not pc then state.lookFrozen = false; return end -- o contador morreu com o controller
  freezeLook(pc, on)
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

local K = gamerefs.keys
local function shiftDown(pc) return pc:IsInputKeyDown(state.shiftKey) end
local function side(dir)
  return function(pc) state.c:press(shiftDown(pc) and (dir == "left" and "moveLeft" or "moveRight") or dir) end
end

local KEYS = {
  { name = K.left, fire = side("left") },
  { name = K.right, fire = side("right") },
  { name = gamerefs.keyAliases.left, fire = side("left") },
  { name = gamerefs.keyAliases.right, fire = side("right") },
  { name = K.confirm, fire = function() state.c:press("confirm") end },
  { name = K.bater, fire = function() state.c:press("bater") end },
  { name = K.look, fire = function() look.toggle() end },
}
local MOUSE = { KeyName = FName("LeftMouseButton") }
local ALTS = { K.cursor, gamerefs.keyAliases.cursor }

local function altDown(pc)
  state.altKeys = state.altKeys or { { KeyName = FName(ALTS[1]) }, { KeyName = FName(ALTS[2]) } }
  return pc:IsInputKeyDown(state.altKeys[1]) or pc:IsInputKeyDown(state.altKeys[2])
end

local function poll()
  local c = state.c
  if not c or not c.active then return end
  local pc = playerController()
  if not pc then return end
  local blocked = state.blocked()
  -- o menu de pausa pode deixar o modo Game ao fechar (e aí o 1º clique captura o mouse)
  if state.wasBlocked and not blocked and state.cursor then applyCursor() end
  state.wasBlocked = blocked
  -- Alt mostra o cursor enquanto está segurado; com a pausa aberta só anota (a volta reaplica)
  local alt = altDown(pc) and true or false
  if alt ~= state.alt then
    state.alt = alt
    if not blocked then applyCursor() end
  end
  state.shiftKey = state.shiftKey or { KeyName = FName(K.shift) }
  for _, k in ipairs(KEYS) do
    k.key = k.key or { KeyName = FName(k.name) }
    -- o detector anda mesmo bloqueado, para um toque da pausa não disparar ao voltar
    if state.presses:update(k.name, pc:IsInputKeyDown(k.key), pc:WasInputKeyJustPressed(k.key)) and not blocked then
      local ok, err = pcall(k.fire, pc)
      if not ok then log("erro: input " .. k.name .. ": " .. tostring(err)) end
    end
  end
  -- sem cursor o mouse gira a câmera e o clique confirma; com cursor, clica ou arrasta a carta
  local mdown = pc:IsInputKeyDown(MOUSE)
  if state.presses:update("LeftMouseButton", mdown, mdown and pc:WasInputKeyJustPressed(MOUSE)) and not blocked then
    local ok, err
    if cursorWanted() then
      state.mouseHeld = true
      ok, err = pcall(onMousePress, pc)
    else
      ok, err = pcall(function() state.c:press("confirm") end)
    end
    if not ok then log("erro: input clique: " .. tostring(err)) end
  end
  local down = mdown and cursorWanted()
  if state.mouseHeld and not down then
    state.mouseHeld = false
    if not blocked then
      local ok, err = pcall(onMouseRelease, pc)
      if not ok then log("erro: input clique: " .. tostring(err)) end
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

-- A partida quer cursor (on) ou não. Com o cursor, GameAndUI sem trava: no modo Game o primeiro
-- clique faz o viewport capturar o mouse e o GetMousePosition para de acompanhar o cursor (fase 1).
function input.setCursor(on)
  state.cursor = on
  applyCursor()
end

-- Para testes no console: dispara o que o clique dispararia num ponto do viewport.
function input.clickAt(x, y)
  local c = state.c
  if c and c.active then c:click(input.targetAt(x, y)) end
end

return input
