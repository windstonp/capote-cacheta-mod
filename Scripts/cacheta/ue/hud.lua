--[[
  HUD da Cacheta no estilo do jogo (gamerefs.hud, kind "own"):
  - Status, dica e aviso: linhas com o widget de objetivo do tutorial (W_TutorialEntry_C), no canto de
    cima à esquerda. Linha vazia some.
  - Assentos: as plaquinhas nativas de cada jogador (CapoteRiveSeatTagComponent), com o nome, as vidas no
    chip de cima e o anel de vez. Acima da cabeça elas ficam fora da câmera do personagem (que olha a
    mesa): o HUD as leva para cima da mesa, perto de cada um, e clear() devolve tudo.
]]
local gamerefs = require("cacheta.ue.gamerefs")
local texts = require("cacheta.texts")
local clock = require("cacheta.ue.clock")
local log = require("cacheta.ue.log")

local hud = {}

local NOTICE_SECONDS = 2.5
-- ESlateVisibility: HitTestInvisible (a linha não pega o clique nas cartas) e Collapsed
local VISIBLE, COLLAPSED = 3, 1
-- Onde ficam as plaquinhas: as dos lados entre o jogador e o centro da mesa, SEAT_UP acima dela (abaixo
-- das linhas do HUD); a da frente ao lado da cabeça (no meio do caminho cobriria o rosto); a sua à frente
-- da câmera, no canto de baixo à esquerda da mesa (f2_t7_tags10).
local SEAT_TOWARD_CENTER, SEAT_UP = 0.5, 32
local FRONT_SEAT, FRONT_SIDE, FRONT_UP = 3, 45, 5
local YOUR_TAG = { X = 60, Y = -34, Z = -3 } -- à frente, à esquerda e abaixo da câmera

-- notice: geração do aviso (o relógio não cancela um after: o de um aviso antigo vê outra geração)
local state = { lines = {}, tags = {}, notice = 0, warned = {} }

local function valid(o) return o ~= nil and o:IsValid() end
local function F() return gamerefs.hud.fields end

-- Uma chamada ao VM ou a um widget; o que falha vai para o log uma vez só.
local function try(what, fn)
  local ok, err = pcall(fn)
  if not ok and not state.warned[what] then
    state.warned[what] = true
    log("erro: hud: " .. what .. ": " .. tostring(err))
  end
  return ok
end

local function setString(vm, k, v) try("plaquinha " .. k, function() vm:SetStringValue(k, v) end) end
local function setBool(vm, k, v) try("plaquinha " .. k, function() vm:SetBoolValue(k, v) end) end

-- Linhas -----------------------------------------------------------------------------------------

local function makeLines()
  local f = F()
  local gm = FindFirstOf("CapoteTrucoGameMode")
  local pc = valid(gm) and gm:GetControllerForSeat(0) or nil
  local cls = StaticFindObject(gamerefs.hud.class)
  if not valid(cls) and LoadAsset then cls = LoadAsset(gamerefs.hud.class) end
  local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
  if not (valid(pc) and valid(cls) and valid(wbl)) then
    log("erro: hud: sem o widget das linhas")
    return
  end
  for i, name in ipairs(f.lines) do
    try("linha " .. name, function()
      local w = wbl:Create(pc, cls, pc)
      w:AddToViewport(f.zorder)
      w:SetPositionInViewport({ X = f.x, Y = f.y + (i - 1) * f.dy }, true)
      w:SetVisibility(COLLAPSED)
      state.lines[name] = w
    end)
  end
end

local function setLine(name, text)
  local w = state.lines[name]
  if not valid(w) then return end
  text = text or ""
  try("linha " .. name, function()
    w[F().text]:SetText(FText(text))
    w:SetVisibility(text == "" and COLLAPSED or VISIBLE)
  end)
end

-- Plaquinhas -------------------------------------------------------------------------------------

-- Eixos de uma rotação sem roll (frente, direita, cima), como na Unreal.
local function axes(r)
  local p, y = math.rad(r.Pitch), math.rad(r.Yaw)
  local cp, sp, cy, sy = math.cos(p), math.sin(p), math.cos(y), math.sin(y)
  return { X = cp * cy, Y = cp * sy, Z = sp }, { X = -sy, Y = cy, Z = 0 }, { X = -sp * cy, Y = -sp * sy, Z = cp }
end

local function spots(tbl)
  local cam = tbl.cameraXf()
  local c = tbl.center.loc
  local dx, dy = c.X - cam.loc.X, c.Y - cam.loc.Y
  local len = math.sqrt(dx * dx + dy * dy)
  local out = {}
  for i, seat in ipairs(tbl.seats) do
    if i == 1 then
      local fwd, right, up = axes(cam.rot)
      local o, l = YOUR_TAG, cam.loc
      out[i] = {
        X = l.X + fwd.X * o.X + right.X * o.Y + up.X * o.Z,
        Y = l.Y + fwd.Y * o.X + right.Y * o.Y + up.Y * o.Z,
        Z = l.Z + fwd.Z * o.X + right.Z * o.Y + up.Z * o.Z,
      }
    elseif i == FRONT_SEAT then
      local head = seat.mesh:GetSocketLocation(FName("head"))
      -- à direita de quem olha da câmera
      out[i] = { X = head.X - dy / len * FRONT_SIDE, Y = head.Y + dx / len * FRONT_SIDE, Z = head.Z + FRONT_UP }
    else
      local s = seat.xf.loc
      out[i] = {
        X = s.X + (c.X - s.X) * SEAT_TOWARD_CENTER,
        Y = s.Y + (c.Y - s.Y) * SEAT_TOWARD_CENTER,
        Z = c.Z + SEAT_UP,
      }
    end
  end
  return out
end

local function tagOf(pawn)
  local name = pawn:GetFullName()
  for _, c in ipairs(FindAllOf(F().tagComponent) or {}) do
    if valid(c) and c:GetOwner():GetFullName() == name then return c end
  end
end

-- Guarda o que o HUD vai mudar na plaquinha (a cor não se lê: fica a dos adversários).
local function save(comp)
  local f = F()
  local vm = comp:GetUserWidgetObject().Board.RiveArtboard.BoundViewModel
  local rel = comp.RelativeLocation
  local tag = { comp = comp, vm = vm, rel = { X = rel.X, Y = rel.Y, Z = rel.Z }, visible = comp:IsVisible(), strings = {}, bools = {} }
  for _, k in ipairs({ f.tagName, f.tagChipText }) do
    try("plaquinha " .. k, function()
      local o = {}
      vm:GetStringValue(k, o)
      tag.strings[k] = o.OutString and o.OutString:ToString() or nil
    end)
  end
  for _, k in ipairs({ f.tagChip, f.tagTurn, f.tagOut, f.tagCard }) do
    try("plaquinha " .. k, function()
      local o = {}
      vm:GetBoolValue(k, o)
      tag.bools[k] = o.OutValue == true
    end)
  end
  return tag
end

local function placeTags(tbl)
  local f = F()
  local at = spots(tbl)
  for i, seat in ipairs(tbl.seats) do
    local comp = tagOf(seat.pawn)
    if comp then
      try("plaquinha " .. i, function()
        local tag = save(comp)
        state.tags[i] = tag
        comp:K2_SetWorldLocation(at[i], false, {}, false)
        comp:SetVisibility(true, true)
        setBool(tag.vm, f.tagCard, false)
        if i > 1 then
          try("plaquinha " .. f.tagColor, function() tag.vm:SetColorValue(f.tagColor, f.opponentColor) end)
        end
      end)
    else
      log("erro: hud: assento " .. i .. " sem plaquinha")
    end
  end
end

-- API --------------------------------------------------------------------------------------------

function hud.init(tbl)
  hud.clear()
  state.warned = {}
  makeLines()
  placeTags(tbl)
end

function hud.status(text) setLine("status", text) end
function hud.hint(text) setLine("hint", text) end

-- O aviso fica NOTICE_SECONDS e some; um aviso novo conta do zero.
function hud.notice(text)
  state.notice = state.notice + 1
  local mine = state.notice
  setLine("notice", text)
  clock.after(NOTICE_SECONDS, function()
    if state.notice == mine then setLine("notice", "") end
  end)
end

-- seats[i] = { name, lives, out, turn }; i = 1 é você
function hud.seats(seats)
  local f = F()
  for i, s in ipairs(seats) do
    local tag = state.tags[i]
    if tag and valid(tag.vm) then
      setString(tag.vm, f.tagName, s.name)
      setString(tag.vm, f.tagChipText, s.out and texts.seatOut() or texts.lives(s.lives))
      setBool(tag.vm, f.tagChip, true)
      setBool(tag.vm, f.tagOut, s.out == true)
      setBool(tag.vm, f.tagTurn, s.turn == true and not s.out)
    end
  end
end

function hud.clear()
  state.notice = state.notice + 1
  for _, w in pairs(state.lines) do
    if valid(w) then try("linhas", function() w:RemoveFromParent() end) end
  end
  for _, tag in pairs(state.tags) do
    if valid(tag.comp) then
      try("plaquinha", function()
        tag.comp:K2_SetRelativeLocation(tag.rel, false, {}, false)
        tag.comp:SetVisibility(tag.visible, true)
      end)
    end
    if valid(tag.vm) then
      for k, v in pairs(tag.strings) do setString(tag.vm, k, v) end
      for k, v in pairs(tag.bools) do setBool(tag.vm, k, v) end
    end
  end
  state.lines, state.tags = {}, {}
end

return hud
