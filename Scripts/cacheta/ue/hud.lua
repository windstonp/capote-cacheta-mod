--[[
  HUD da Cacheta no estilo do jogo (gamerefs.hud, kind "own"):
  - Status, dica e aviso: linhas com o widget de objetivo do tutorial (W_TutorialEntry_C), no canto de
    cima à esquerda. Linha vazia some.
  - Assentos: as plaquinhas nativas de cada jogador (CapoteRiveSeatTagComponent), com o nome, as vidas no
    chip de cima e o anel de vez. As dos outros ficam bem acima da cabeça (a câmera é livre, como no
    Truco); a sua, à frente da câmera. clear() devolve tudo.
  - Coringa: o painel das manilhas do jogo (gamerefs.coringaPanel), com a vira e as 4 cartas do coringa.
]]
local cards = require("cacheta.cards")
local gamerefs = require("cacheta.ue.gamerefs")
local texts = require("cacheta.texts")
local clock = require("cacheta.ue.clock")
local log = require("cacheta.ue.log")

local hud = {}

local NOTICE_SECONDS = 2.5
-- ESlateVisibility: HitTestInvisible (a linha não pega o clique nas cartas) e Collapsed
local VISIBLE, COLLAPSED = 3, 1
-- Onde ficam as plaquinhas: as dos outros HEAD_UP acima do osso Head (que fica na base do crânio; o
-- cabelo passa uns 10 cm dele: f3/bones); a sua à frente da câmera, no canto de baixo à esquerda da mesa
-- (f2_t7_tags10).
local HEAD_BONE, HEAD_UP = "Head", 35
local YOUR_TAG = { X = 60, Y = -34, Z = -3 } -- à frente, à esquerda e abaixo da câmera

-- notice: geração do aviso (o relógio não cancela um after: o de um aviso antigo vê outra geração)
local state = { lines = {}, tags = {}, notice = 0, warned = {}, panel = nil }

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

-- O controle dono dos widgets: o local (no convidado não há game mode) ou o do assento 0 da mesa offline.
local function ownerPc()
  for _, c in ipairs(FindAllOf("PlayerController") or {}) do
    local ok, mine = pcall(function() return c:IsLocalController() end)
    if valid(c) and ok and mine then return c end
  end
  local gm = FindFirstOf("CapoteTrucoGameMode")
  return valid(gm) and gm:GetControllerForSeat(0) or nil
end

local function makeLines()
  local f = F()
  local pc = ownerPc()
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
    else
      local head = seat.mesh:GetSocketLocation(FName(HEAD_BONE))
      out[i] = { X = head.X, Y = head.Y, Z = head.Z + HEAD_UP }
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

-- Coringa ---------------------------------------------------------------------------------------

-- O painel das manilhas do HUD do Truco: a vira, a seta e as 4 cartas do coringa surgem no meio da tela
-- e vão para o canto de cima à direita. Como no Truco, ♦ ♠ ♥ ♣.
local PANEL_SUITS = { "D", "S", "H", "C" }

local function load(path)
  local o = StaticFindObject(path)
  if not valid(o) and LoadAsset then
    local l = LoadAsset(path)
    o = valid(l) and l or StaticFindObject(path)
  end
  return valid(o) and o or nil
end

local function cardTag(card)
  local data = load(cards.assetPath(card))
  return { TagName = FName(data.CardTag.TagName:ToString()) }
end

local function makePanel()
  local P = gamerefs.coringaPanel
  local cls = load(P.class)
  local gm = FindFirstOf("CapoteTrucoGameMode")
  local pc = valid(gm) and gm:GetControllerForSeat(0) or nil
  local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
  if not (cls and valid(pc) and valid(wbl)) then error("sem o painel de manilhas") end
  local w = wbl:Create(pc, cls, pc)
  w:AddToViewport(P.zorder)
  w.TitleText:SetText(FText(texts.coringaTitle()))
  return w
end

-- Canto de cima à direita, pelo tamanho da tela em unidades do Slate (com as âncoras da viewport o
-- painel parava fora da tela: f5_mq).
local function dock(w)
  local P = gamerefs.coringaPanel
  local wl = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
  local size, scale = wl:GetViewportSize(w), wl:GetViewportScale(w)
  w:SetPositionInViewport({ X = size.X / scale - P.right - P.size.X, Y = P.top }, false)
  w:SetDesiredSizeInViewport(P.size)
end

-- A face de uma imagem do painel, do atlas das cartas da mesa.
local function face(w, image, card)
  local P = gamerefs.coringaPanel
  local kml = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary")
  local mid = kml:CreateDynamicMaterialInstance(w, load(P.faceMaterial), FName("Cacheta_" .. image), 0)
  mid:SetTextureParameterValue(FName("Atlas"), load(P.atlas))
  mid:SetScalarParameterValue(FName("VerticalCards"), P.rows)
  mid:SetScalarParameterValue(FName("CardIndex"), cards.atlasIndex(card))
  w[image]:SetBrushFromMaterial(mid)
end

-- Mostra a vira e as 4 cartas do coringa (rank); vira = nil esconde. Devolve se o painel está na tela.
function hud.coringa(vira, rank)
  if not vira then
    if valid(state.panel) then try("coringa", function() state.panel:HideManilhas() end) end
    return false
  end
  return try("coringa", function()
    if not valid(state.panel) then state.panel = makePanel() end
    local w = state.panel
    dock(w)
    local list, tags = {}, {}
    for i, s in ipairs(PANEL_SUITS) do
      list[i] = { rank = rank, suit = s }
      tags[i] = cardTag(list[i])
    end
    w:ShowManilhas(tags, cardTag(vira))
    -- depois do ShowManilhas, que põe as faces do atlas do Truco
    face(w, "ViraImage", vira)
    for i, c in ipairs(list) do face(w, "ManilhaImage" .. (i - 1), c) end
  end)
end

-- API --------------------------------------------------------------------------------------------

function hud.init(tbl)
  hud.clear()
  state.warned = {}
  makeLines()
  placeTags(tbl)
end

-- Relógio de vez (Tarefa 8; spike-fase3 Q7): um WBP_TurnTimer próprio, criado uma vez; o jogo não conta, o
-- mod chama UpdateTimer a cada segundo. Sem o widget, a linha de status ganha os segundos.
local timer = { widget = nil, gen = 0, left = nil, base = nil, usingStatus = false }

local function timerWidget()
  if valid(timer.widget) then return timer.widget end
  local T = gamerefs.online.timer
  local cls = StaticFindObject(T.class)
  if not valid(cls) and LoadAsset then
    local ok, loaded = pcall(LoadAsset, T.class)
    cls = ok and valid(loaded) and loaded or StaticFindObject(T.class)
  end
  local pc = ownerPc()
  local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
  if not (valid(cls) and valid(pc) and valid(wbl)) then return nil end
  try("relógio", function()
    local w = wbl:Create(pc, cls, pc)
    w:AddToViewport(T.zorder)
    timer.widget = w
  end)
  return valid(timer.widget) and timer.widget or nil
end

local function statusWithSeconds()
  local base = timer.base or ""
  if timer.usingStatus and timer.left then return texts.withSeconds(base, timer.left) end
  return base
end

function hud.status(text)
  timer.base = text
  setLine("status", statusWithSeconds())
end

-- Mostra o relógio com seconds (e o rótulo), contando um por segundo até 0; nil esconde.
-- true se o relógio do jogo está na tela; false se a contagem foi para a linha de status.
function hud.timer(seconds, label)
  timer.gen = timer.gen + 1
  if not seconds then
    timer.left = nil
    if timer.usingStatus then
      timer.usingStatus = false
      setLine("status", statusWithSeconds())
    elseif valid(timer.widget) then
      try("relógio", function() timer.widget[gamerefs.online.timer.hide](timer.widget) end)
    end
    return valid(timer.widget)
  end
  local T = gamerefs.online.timer
  local w = timerWidget()
  timer.left = seconds
  local shown = false
  if w then
    shown = try("relógio", function() w[T.show](w, seconds, FText(label or "")) end)
  end
  timer.usingStatus = not shown
  if timer.usingStatus then setLine("status", statusWithSeconds()) end
  local gen, t0 = timer.gen, nil
  clock.every(function(now)
    if timer.gen ~= gen then return true end
    t0 = t0 or now
    local left = math.max(0, seconds - math.floor(now - t0 + 1e-6))
    if left ~= timer.left then
      timer.left = left
      if timer.usingStatus then
        setLine("status", statusWithSeconds())
      elseif valid(timer.widget) then
        try("relógio", function() timer.widget[T.update](timer.widget, left) end)
      end
    end
    return left <= 0
  end)
  return shown
end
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
  timer.gen, timer.left, timer.base, timer.usingStatus = timer.gen + 1, nil, nil, false
  if valid(timer.widget) then try("relógio", function() timer.widget:RemoveFromParent() end) end
  timer.widget = nil
  if valid(state.panel) then try("coringa", function() state.panel:RemoveFromParent() end) end
  state.panel = nil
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
