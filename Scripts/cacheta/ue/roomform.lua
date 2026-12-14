--[[
  A Cacheta no formulário do CRIAR BAR (decisão do usuário, 13/12). A caixa "Modo de Jogo" usa a lista de
  todas as caixas (gamerefs.room.form): com ela aberta no modo, o mod mostra a opção 3 como "Cacheta". Escolhida:
  - o Truco fica por baixo (vindo de outro modo, o mod abre a caixa e escolhe o Truco, a opção 0);
  - o formulário mostra Cacheta e a variante Original, esconde as linhas só do Truco, usa os nomes da Cacheta
    e volta 6 jogadores para 4;
  - na aba CRIAR BAR, EnabledChannels do serviço de salas fica vazio: o bar é criado no PC de quem cria (Q9).
    Salas de Truco seguem no servidor do jogo;
  - criado o bar, room.expect(true) faz a sala abrir com a Cacheta escolhida.
  Os canais voltam ao desfazer a escolha, ao sair da aba ou da SALAS, e na volta ao menu.
]]
local gamerefs = require("cacheta.ue.gamerefs")
local texts = require("cacheta.texts")
local clock = require("cacheta.ue.clock")
local log = require("cacheta.ue.log")
local rive = require("cacheta.ue.rive")
local room = require("cacheta.ue.room")

local R = gamerefs.room
local F = R.form
local C = R.create
local PERIOD = 0.1
local BUMP_WAIT = 0.5
local MAX_PLAYERS = 4

local roomform = {}

local function fresh()
  return { addr = nil, chosen = false, pending = false, saved = {}, savedOrder = {}, pick = nil, create = nil,
           openWas = nil, switching = false, bumpAt = -math.huge }
end
local state = fresh()
local savedChannels -- os canais de antes, enquanto o mod os deixa vazios
local expecting = false
local installed, lastTick = false, -math.huge

local function valid(o) return o ~= nil and o:IsValid() end

local function channelArray()
  local s = StaticFindObject(C.settings)
  if not valid(s) then return nil end
  local ok, arr = pcall(function() return s[C.channels] end)
  return ok and arr or nil
end

local function emptyChannels()
  if savedChannels then return end
  local arr = channelArray()
  if not arr then return end
  local list = {}
  local ok = pcall(function()
    arr:ForEach(function(_, e) list[#list + 1] = e:get():ToString() end)
    arr:Empty()
  end)
  if ok then savedChannels = list else log("erro: criar bar: não deu para esvaziar os canais") end
end

local function restoreChannels()
  if not savedChannels then return end
  local arr = channelArray()
  if arr then
    local ok = pcall(function() for i, c in ipairs(savedChannels) do arr[i] = c end end)
    if not ok then log("erro: criar bar: não deu para devolver os canais") end
  end
  savedChannels = nil
end

-- Escreve só se mudou (a lista e os campos são do Rive; escrever igual a cada 100 ms não precisa).
local function ensure(vm, path, kind, value)
  if rive.get(vm, path, kind) ~= value then rive.set(vm, path, kind, value) end
end

-- Campo do formulário com o original guardado; se o jogo o reescreveu, o novo valor dele vira o original.
local function put(vm, path, kind, value)
  local cur = rive.get(vm, path, kind)
  if cur == value then return end
  local s = state.saved[path]
  if s then s.value = cur
  else
    state.saved[path] = { kind = kind, value = cur }
    state.savedOrder[#state.savedOrder + 1] = path
  end
  rive.set(vm, path, kind, value)
end

local function restoreFields(vm)
  for i = #state.savedOrder, 1, -1 do
    local path = state.savedOrder[i]
    local s = state.saved[path]
    if s.value ~= nil then rive.set(vm, path, s.kind, s.value) end
  end
  state.saved, state.savedOrder = {}, {}
end

local function option(i) return F.list .. "." .. F.option .. i end
local function bump(vm, path) rive.set(vm, path, "num", (rive.get(vm, path, "num") or 0) + 1) end

local function formMode(fe)
  local ok, js = pcall(function() return fe:ValidationState():ToString() end)
  return ok and type(js) == "string" and js:match('"' .. F.formMode .. '": "([^"]*)"') or nil
end

local function choose(fe, vm)
  state.chosen = true
  log("criar bar: Cacheta escolhida (o bar fica no seu PC)")
  if formMode(fe) ~= R.carrierMode then
    bump(vm, F.modeDrop .. "." .. F.clicks) -- abre a caixa; no próximo passo, a escolha do Truco
    state.switching = true
  end
end

-- restore: o modo do jogo não mudou (Truco escolhido de novo) e os textos dele voltam; outro modo, o jogo
-- reescreveu tudo e os originais guardados não valem mais.
local function unchoose(vm, restore)
  state.chosen, state.pending, state.switching = false, false, false
  if restore then restoreFields(vm) else state.saved, state.savedOrder = {}, {} end
  log("criar bar: Cacheta desfeita")
end

local function showLists(vm, modeOpen, variantOpen)
  if modeOpen then
    local o = option(F.slot)
    ensure(vm, o .. "." .. F.hidden, "num", 0)
    ensure(vm, o .. "." .. F.label, "str", texts.modeName())
    ensure(vm, o .. "." .. F.selected, "bool", state.chosen)
    if state.chosen then
      for i = 0, F.options - 1 do
        if i ~= F.slot then ensure(vm, option(i) .. "." .. F.selected, "bool", false) end
      end
    end
  elseif variantOpen and state.chosen then
    ensure(vm, option(0) .. "." .. F.label, "str", texts.variantOriginal())
    ensure(vm, option(0) .. "." .. F.selected, "bool", true)
    for i = 1, F.options - 1 do ensure(vm, option(i) .. "." .. F.hidden, "num", 1) end
  end
end

local function showForm(vm, now)
  put(vm, F.modeDrop .. "." .. F.value, "str", texts.modeName())
  put(vm, F.variantDrop .. "." .. F.value, "str", texts.variantOriginal())
  for _, id in ipairs(R.hiddenSettings) do
    if F.rows[id] then put(vm, F.rows[id] .. "." .. F.hidden, "num", 1) end
  end
  for key, id in pairs(R.settings) do
    if F.rows[id] then put(vm, F.rows[id] .. "." .. F.label, "str", texts.roomSetting(key)) end
  end
  local playersRow = F.rows[R.settings.players]
  local players = tonumber(rive.get(vm, playersRow .. "." .. F.rowValue, "str") or "")
  if players and players > MAX_PLAYERS and now - state.bumpAt >= BUMP_WAIT then
    bump(vm, playersRow .. "." .. F.rowPrev)
    state.bumpAt = now
  end
  local P = F.preview
  put(vm, P.vm .. "." .. P.mode, "str", texts.modeTitle())
  put(vm, P.vm .. "." .. P.variant, "str", texts.formVariant(math.min(players or MAX_PLAYERS, MAX_PLAYERS)))
end

local function formTick(fe, vm, now)
  local modeOpen = rive.get(vm, F.modeDrop .. "." .. F.open, "bool") == true
  local variantOpen = rive.get(vm, F.variantDrop .. "." .. F.open, "bool") == true
  local pickPath = F.list .. "." .. F.pickClicks
  local pick = rive.get(vm, pickPath, "num")
  if state.pick ~= nil and pick ~= nil and pick ~= state.pick and state.openWas == "mode" then
    local slot = rive.get(vm, F.list .. "." .. F.picked, "num")
    if slot == F.slot then
      if not state.chosen then choose(fe, vm) end
    elseif state.chosen then
      unchoose(vm, slot == F.carrierSlot)
    end
  end
  state.pick = pick
  if state.switching and modeOpen then
    rive.set(vm, F.list .. "." .. F.picked, "num", F.carrierSlot)
    bump(vm, pickPath)
    state.pick = rive.get(vm, pickPath, "num") -- a escolha é do mod: não conta como da pessoa
    state.switching = false
  end
  state.openWas = (modeOpen and "mode") or (variantOpen and "variant") or nil
  showLists(vm, modeOpen, variantOpen)

  local create = rive.get(vm, F.create, "num")
  if state.create ~= nil and create ~= nil and create ~= state.create and state.chosen then
    state.pending = true
    log("criar bar: CRIAR BAR com a Cacheta")
  end
  state.create = create

  if state.chosen then
    showForm(vm, now)
    emptyChannels()
  else
    restoreChannels()
  end
end

local function onForm(fe, vm)
  local ok, shown = pcall(function() return fe[F.widget]:IsVisible() end)
  return ok and shown == true and rive.get(vm, F.tab, "num") == F.createTab
end

local function tick(now)
  if now - lastTick < PERIOD - 1e-6 then return end
  lastTick = now
  local fe = FindFirstOf(F.screen)
  if not valid(fe) then
    if state.addr ~= nil then -- a tela do menu acabou de sair
      if state.pending then
        expecting = true
        room.expect(true)
        log("criar bar: indo para a sala da Cacheta")
      else
        restoreChannels()
      end
      state = fresh()
    end
    return
  end
  if expecting then expecting = false; room.expect(false) end -- de volta ao menu
  local addr = fe:GetAddress()
  if addr ~= state.addr then
    state = fresh()
    state.addr = addr
    restoreChannels()
  end
  local ok, vm = pcall(function() return fe[F.vm] end)
  if not (ok and valid(vm)) then return end
  if not onForm(fe, vm) then
    state.pending, state.openWas = false, nil
    restoreChannels()
    return
  end
  local okTick, err = pcall(formTick, fe, vm, now)
  if not okTick then log("erro: criar bar: " .. tostring(err)) end
end

function roomform.install()
  if installed then return end
  installed = true
  clock.every(function(now) tick(now) end, { keep = true })
end

return roomform
