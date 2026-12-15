--[[
  Sonda da mão, só com "CachetaDev : 1" no mods.txt: na mesa online, anota no log cada mudança do que
  levanta a mão dos personagens (a variável replicada lookingAtCards e a pose CurrentState de cada lugar,
  o Espaço do mod e o IsTrucoLookingAtHand do controle) e quem chama o evento da mão, o OnRep e os
  eventos do Truco. Diagnóstico do convidado que vê a mão abaixar sozinha; o eco leva o log dele ao
  anfitrião.
  start(seats, mySeat): seats[g] = { pawn }, g na ordem da mesa nativa; stop() no fim da partida.
]]
local roomnet = require("cacheta.ue.roomnet")
local look = require("cacheta.ue.look")
local localpc = require("cacheta.ue.localpc")
local clock = require("cacheta.ue.clock")
local log = require("cacheta.ue.log")

local lookprobe = {}

local CHAR = "/Game/0_Game/Characters/BP_CardCharacter.BP_CardCharacter_C:"
local TRUCO = "/Game/0_Game/Truco/Actors/BP_TrucoCharacter.BP_TrucoCharacter_C:"
local FIELDS = { "lookingAtCards", "CurrentState" }
local MAX_LINES = 500

local state = { active = false, hooked = false }

local function addr(o)
  local ok, a = pcall(function() return o:GetAddress() end)
  return ok and a or o
end

local function say(text)
  if state.lines >= MAX_LINES then return end
  state.lines = state.lines + 1
  log(string.format("olhar: %.2f s, %s", state.now - (state.t0 or state.now), text))
  if state.lines == MAX_LINES then log("olhar: registro cheio, a sonda para de anotar") end
end

local function seatName(g)
  if not g then return "personagem de fora da mesa" end
  return "lugar " .. g .. (g == state.me and " (você)" or "")
end

local function seatOfPawn(pawn)
  local a = addr(pawn)
  for g, s in ipairs(state.seats) do
    if s.pawn ~= nil and addr(s.pawn) == a then return g end
  end
end

local function read(fn)
  local ok, v = pcall(fn)
  if ok then return v end
  return "?"
end

-- O que levanta a mão, agora: por lugar e o daqui (o Espaço do mod e o controle do Truco).
local function snapshot()
  local snap = {}
  for g, s in ipairs(state.seats) do
    for _, f in ipairs(FIELDS) do
      snap[seatName(g) .. ": " .. f] = read(function() return s.pawn[f] end)
    end
  end
  snap["mod quer"] = read(look.isOn)
  snap["IsTrucoLookingAtHand"] = read(function() return localpc.get():IsTrucoLookingAtHand() end)
  return snap
end

local function poll(now)
  if not state.active then return true end
  state.now = now
  state.t0 = state.t0 or now
  local snap = snapshot()
  if state.last then
    local keys = {}
    for k in pairs(snap) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
      if snap[k] ~= state.last[k] then say(k .. " " .. tostring(state.last[k]) .. "→" .. tostring(snap[k])) end
    end
  else
    local parts = {}
    for k, v in pairs(snap) do parts[#parts + 1] = k .. " " .. tostring(v) end
    table.sort(parts)
    say("sonda ligada: " .. table.concat(parts, "; "))
  end
  state.last = snap
  return false
end

-- Ganchos: quem chama o evento da mão e o "Set Looking At Cards", quando chega o OnRep (o valor veio do
-- servidor) e os eventos do Truco no personagem.
local HOOKS = {
  { path = TRUCO .. "BP_OnTrucoLookingAtHandChanged", what = "evento", arg = true },
  { path = CHAR .. "Set Looking At Cards", what = "Set Looking At Cards", arg = true },
  { path = CHAR .. "OnRep_lookingAtCards", what = "OnRep", field = "lookingAtCards" },
  { path = CHAR .. "BP_ApplyServerCardLayout", what = "BP_ApplyServerCardLayout" },
  { path = TRUCO .. "OnTurnChanged_Event", what = "Truco: vez", arg = true },
  { path = TRUCO .. "OnHandStarted_Event", what = "Truco: mão começou" },
  { path = TRUCO .. "ApplyCharacterFromPS", what = "ApplyCharacterFromPS" },
}

local function onHook(h, ctx, arg)
  if not state.active then return end
  local pawn = read(function() return ctx:get() end)
  local text = h.what .. ", " .. seatName(seatOfPawn(pawn))
  if h.arg then text = text .. ": " .. tostring(read(function() return arg:get() end)) end
  if h.field then text = text .. ": " .. h.field .. " " .. tostring(read(function() return pawn[h.field] end)) end
  say(text)
end

local function installHooks()
  if state.hooked then return end
  state.hooked = true
  for _, h in ipairs(HOOKS) do
    local ok, err = pcall(RegisterHook, h.path, function(ctx, arg) onHook(h, ctx, arg) end)
    if not ok then log("olhar: gancho " .. h.path .. ": " .. tostring(err)) end
  end
end

function lookprobe.start(seats, mySeat)
  local ok, dev = pcall(roomnet.devMode)
  if not (ok and dev) then return false end
  lookprobe.stop()
  state.active, state.seats, state.me = true, seats, mySeat
  state.last, state.t0, state.now, state.lines = nil, nil, 0, 0
  installHooks()
  state.ticker = clock.every(poll, { keep = true })
  return true
end

function lookprobe.stop()
  state.active = false
  if state.ticker then clock.cancel(state.ticker); state.ticker = nil end
end

return lookprobe
