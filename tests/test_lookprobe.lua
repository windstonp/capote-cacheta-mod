local t = require("t"); local fakeue = require("fakeue")

-- A sonda da mão (só com CachetaDev : 1): cada mudança do que levanta a mão vai para o log, uma vez.

local function world(dev)
  local ue = fakeue.new()
  local w = { on = false, pcLook = false }
  package.loaded["cacheta.ue.roomnet"] = { devMode = function() return dev end }
  package.loaded["cacheta.ue.look"] = { isOn = function() return w.on end }
  local pc = fakeue.obj({ IsTrucoLookingAtHand = function() return w.pcLook end })
  package.loaded["cacheta.ue.localpc"] = { get = function() return pc end }
  package.loaded["cacheta.ue.lookprobe"] = nil
  local probe = require("cacheta.ue.lookprobe")
  local seats = {}
  for g = 1, 2 do seats[g] = { seat = g, pawn = fakeue.obj({ lookingAtCards = false, CurrentState = 2 }) } end
  return ue, probe, seats, w
end

local function count(ue, text)
  local n = 0
  for _, l in ipairs(ue.logs) do if l:find(text, 1, true) then n = n + 1 end end
  return n
end

local function hookFor(ue, name)
  for path, fn in pairs(ue.hooks) do if path:find(name, 1, true) then return fn end end
end

local function param(v) return { get = function() return v end } end

t.test("the_probe_stays_quiet_without_dev_mode", function()
  local ue, probe, seats = world(false)
  probe.start(seats, 2)
  seats[2].pawn.lookingAtCards = true
  fakeue.advance(ue, 1)
  t.eq(#ue.logs, 0)
  t.eq(next(ue.hooks), nil)
end)

t.test("the_probe_logs_each_change_of_a_hand_once", function()
  local ue, probe, seats, w = world(true)
  probe.start(seats, 2)
  fakeue.advance(ue, 0.2)
  seats[2].pawn.lookingAtCards = true; w.on = true
  fakeue.advance(ue, 0.5)
  seats[2].pawn.lookingAtCards = false; seats[2].pawn.CurrentState = 0; w.pcLook = true
  fakeue.advance(ue, 0.5)
  t.eq(count(ue, "lugar 2 (você): lookingAtCards false→true"), 1)
  t.eq(count(ue, "lugar 2 (você): lookingAtCards true→false"), 1)
  t.eq(count(ue, "lugar 2 (você): CurrentState 2→0"), 1)
  t.eq(count(ue, "mod quer false→true"), 1)
  t.eq(count(ue, "IsTrucoLookingAtHand false→true"), 1)
  t.eq(count(ue, "lugar 1: lookingAtCards false→"), 0)
end)

t.test("the_probe_logs_who_calls_the_hand_event_and_the_onrep", function()
  local ue, probe, seats = world(true)
  probe.start(seats, 2)
  local event, onrep = hookFor(ue, ":BP_OnTrucoLookingAtHandChanged"), hookFor(ue, ":OnRep_lookingAtCards")
  t.ok(event ~= nil and onrep ~= nil)
  event(param(seats[2].pawn), param(false))
  seats[1].pawn.lookingAtCards = true
  onrep(param(seats[1].pawn))
  t.ok(ue.logHas("evento, lugar 2 (você): false"))
  t.ok(ue.logHas("OnRep, lugar 1: lookingAtCards true"))
end)

t.test("the_probe_stops_with_the_match", function()
  local ue, probe, seats = world(true)
  probe.start(seats, 2)
  probe.stop()
  local n = #ue.logs
  seats[2].pawn.lookingAtCards = true
  fakeue.advance(ue, 0.5)
  for _, fn in pairs(ue.hooks) do fn(param(seats[2].pawn), param(true)) end
  t.eq(#ue.logs, n)
end)
