local t = require("t"); local fakeue = require("fakeue")

-- No anfitrião (o servidor), a mão de cada pessoa fica onde ela quer: o jogo manda abaixar sozinho cerca de
-- 1 s depois de o convidado levantar (log da sonda, 2026-12-15), e a mão volta no mesmo quadro.
local SET = "Set Looking At Cards"

local function world()
  local ue = fakeue.new()
  local w = { on = false, calls = {} }
  package.loaded["cacheta.ue.look"] = { isOn = function() return w.on end }
  package.loaded["cacheta.ue.handguard"] = nil
  local guard = require("cacheta.ue.handguard")
  local seats = {}
  for g = 1, 3 do
    local pawn = fakeue.obj({ lookingAtCards = false })
    -- como no servidor: grava o valor, e os ganchos veem a chamada depois do corpo
    pawn[SET] = function(self, on)
      w.calls[#w.calls + 1] = { g, on }
      self.lookingAtCards = on
      for path, fn in pairs(ue.hooks) do
        if path:find(":" .. SET, 1, true) then fn({ get = function() return self end }, { get = function() return on end }) end
      end
    end
    seats[g] = { seat = g, pawn = pawn, peer = (g ~= 3) and tostring(g) or nil }
  end
  return ue, guard, seats, w
end

local function set(seat, on) seat.pawn[SET](seat.pawn, on) end

t.test("a_hand_the_game_lowers_goes_back_up", function()
  local ue, guard, seats = world()
  guard.start(seats, 1)
  guard.want(2, true)
  set(seats[2], false)
  t.eq(seats[2].pawn.lookingAtCards, true)
  t.ok(ue.logHas("lugar 2"))
end)

t.test("a_raise_is_never_held_back", function()
  local _, guard, seats, w = world()
  guard.start(seats, 1)
  set(seats[2], true) -- o Espaço do convidado chega antes do aviso dele
  t.eq(seats[2].pawn.lookingAtCards, true)
  t.eq(#w.calls, 1)
end)

t.test("a_lowering_the_person_asked_for_stays", function()
  local _, guard, seats = world()
  guard.start(seats, 1)
  guard.want(2, true)
  guard.want(2, false)
  t.eq(seats[2].pawn.lookingAtCards, false)
  set(seats[2], false)
  t.eq(seats[2].pawn.lookingAtCards, false)
end)

t.test("the_hosts_own_hand_follows_its_space", function()
  local _, guard, seats, w = world()
  guard.start(seats, 1)
  w.on = true
  set(seats[1], true); set(seats[1], false)
  t.eq(seats[1].pawn.lookingAtCards, true)
  w.on = false
  set(seats[1], false)
  t.eq(seats[1].pawn.lookingAtCards, false)
end)

t.test("bots_and_people_who_left_are_left_alone", function()
  local _, guard, seats = world()
  guard.start(seats, 1)
  set(seats[3], true); set(seats[3], false)
  t.eq(seats[3].pawn.lookingAtCards, false)
  guard.want(2, true); guard.forget(2)
  set(seats[2], false)
  t.eq(seats[2].pawn.lookingAtCards, false)
end)

t.test("the_guard_stops_with_the_match", function()
  local _, guard, seats = world()
  guard.start(seats, 1)
  guard.want(2, true)
  guard.stop()
  set(seats[2], false)
  t.eq(seats[2].pawn.lookingAtCards, false)
  guard.want(2, true)
  t.eq(seats[2].pawn.lookingAtCards, false)
end)
