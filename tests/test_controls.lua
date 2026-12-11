local t = require("t"); local cards = require("cacheta.cards"); local controls = require("cacheta.controls")

local function setup()
  local calls = {}
  local function rec(name) return function(arg) calls[#calls + 1] = { name, arg } end end
  local c = controls.new({ onDraw = rec("draw"), onSelect = rec("select"), onDiscard = rec("discard"), onBater = rec("bater"), onQuit = rec("quit") })
  return c, calls
end
local h = cards.hand("7C 9D")
local X, Y = { kind = "card", card = h[1] }, { kind = "card", card = h[2] }

t.test("inactive_controls_ignore_everything", function()
  local c, calls = setup()
  c:click({ kind = "pile", pile = "monte" }); c:click(X); c:key("B"); c:key("F10")
  t.eq(#calls, 0)
end)

t.test("pile_click_draws", function()
  local c, calls = setup(); c:setActive(true)
  c:click({ kind = "pile", pile = "monte" }); c:click({ kind = "pile", pile = "lixo" })
  t.eq(calls, { { "draw", "monte" }, { "draw", "lixo" } })
end)

t.test("first_click_selects_second_discards", function()
  local c, calls = setup(); c:setActive(true)
  c:click(X); c:click(X)
  t.eq(calls, { { "select", h[1] }, { "discard", h[1] } })
  c:click(X)
  t.eq(calls[3], { "select", h[1] })
end)

t.test("clicking_other_card_moves_selection", function()
  local c, calls = setup(); c:setActive(true)
  c:click(X); c:click(Y)
  t.eq(calls, { { "select", h[1] }, { "select", h[2] } })
end)

t.test("keys_route", function()
  local c, calls = setup(); c:setActive(true)
  c:key("B"); c:key("F10"); c:key("E")
  t.eq(calls, { { "bater" }, { "quit" } })
end)

t.test("nil_click_and_reactivation_clear_selection", function()
  local c, calls = setup(); c:setActive(true)
  c:click(X); c:click(nil); c:click(X)
  t.eq(calls, { { "select", h[1] }, { "select", h[1] } })
  c:setActive(false); c:setActive(true); c:click(X)
  t.eq(calls[3], { "select", h[1] })
end)

local function quad(x1, y1, x2, y2) return { { X = x1, Y = y1 }, { X = x2, Y = y1 }, { X = x2, Y = y2 }, { X = x1, Y = y2 } } end

t.test("pick_finds_point_inside_quad", function()
  local list = { { quad = quad(0, 0, 10, 10), target = X }, { quad = quad(20, 0, 30, 10), target = Y } }
  t.eq(controls.pick({ X = 5, Y = 5 }, list), X)
  t.eq(controls.pick({ X = 25, Y = 9 }, list), Y)
  t.eq(controls.pick({ X = 15, Y = 5 }, list), nil)
end)

t.test("pick_prefers_first_on_overlap_and_handles_rotation", function()
  local list = { { quad = quad(5, 0, 15, 10), target = Y }, { quad = quad(0, 0, 10, 10), target = X } }
  t.eq(controls.pick({ X = 7, Y = 5 }, list), Y)
  t.eq(controls.pick({ X = 2, Y = 5 }, list), X)
  -- losango (quadrado girado 45°), em ordem horária e anti-horária
  local diamond = { { X = 10, Y = 0 }, { X = 20, Y = 10 }, { X = 10, Y = 20 }, { X = 0, Y = 10 } }
  local reversed = { diamond[4], diamond[3], diamond[2], diamond[1] }
  t.eq(controls.pick({ X = 10, Y = 10 }, { { quad = diamond, target = X } }), X)
  t.eq(controls.pick({ X = 1, Y = 1 }, { { quad = diamond, target = X } }), nil)
  t.eq(controls.pick({ X = 10, Y = 10 }, { { quad = reversed, target = X } }), X)
end)
