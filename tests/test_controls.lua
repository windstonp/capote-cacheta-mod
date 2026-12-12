local t = require("t"); local cards = require("cacheta.cards"); local controls = require("cacheta.controls")

local function C(id) return { id = id, rank = id, suit = "S" } end
local function card(id) return { kind = "card", card = C(id) } end
local function rig()
  local log = {}
  local c = controls.new({
    onDraw = function(p) log[#log + 1] = "draw:" .. p end,
    onDiscard = function(x) log[#log + 1] = "discard:" .. x.id end,
    onBater = function() log[#log + 1] = "bater" end,
    onFocus = function(f) log[#log + 1] = "focus:" .. (f == nil and "nil" or (f.card and f.card.id or f.pile)) end,
    onReorder = function(id, to) log[#log + 1] = "move:" .. id .. ">" .. to end,
  })
  c:setActive(true); c:setHand({ C(1), C(2), C(3) })
  return c, log
end

t.test("inactive_controls_ignore_everything", function()
  local c, log = rig(); c:setActive(false)
  c:setTurn({ phase = "discard" }); c:press("confirm"); c:click(card(1)); c:press("bater")
  t.eq(log, {})
end)
t.test("draw_phase_arrows_toggle_piles_and_enter_draws", function()
  local c, log = rig(); c:setTurn({ phase = "draw", lixo = true })
  c:press("right"); c:press("confirm")
  t.eq(log, { "focus:monte", "focus:lixo", "draw:lixo" })
end)
t.test("draw_phase_without_lixo_stays_on_monte", function()
  local c, log = rig(); c:setTurn({ phase = "draw", lixo = false })
  c:press("right"); c:press("confirm")
  t.eq(log, { "focus:monte", "draw:monte" })
end)
t.test("discard_phase_starts_on_rightmost_card_and_enter_discards", function()
  local c, log = rig(); c:setTurn({ phase = "discard" })
  c:press("left"); c:press("confirm")
  t.eq(log, { "focus:3", "focus:2", "discard:2" })
end)
t.test("second_click_on_focused_card_discards", function()
  local c, log = rig(); c:setTurn({ phase = "discard" })
  c:click(card(1)); c:click(card(1))
  t.eq(log, { "focus:3", "focus:1", "discard:1" })
end)
t.test("click_on_card_outside_discard_phase_only_focuses", function()
  local c, log = rig(); c:setTurn({ phase = "wait" })
  c:click(card(2)); c:click(card(2)); c:click({ kind = "pile", pile = "monte" })
  t.eq(log, { "focus:2" })
end)
t.test("click_on_pile_draws_in_draw_phase", function()
  local c, log = rig(); c:setTurn({ phase = "draw", lixo = true })
  c:click({ kind = "pile", pile = "lixo" })
  t.eq(log, { "focus:monte", "draw:lixo" })
end)
t.test("shift_arrows_move_focused_card_and_clamp", function()
  local c, log = rig(); c:setTurn({ phase = "wait" })
  c:click(card(2)); c:press("moveRight")
  c:setHand({ C(1), C(3), C(2) }); c:press("moveRight")
  t.eq(log, { "focus:2", "move:2>3" })
end)
t.test("drag_card_onto_another_moves_it_there", function()
  local c, log = rig(); c:setTurn({ phase = "wait" })
  c:drag(card(1), card(3))
  t.eq(log, { "move:1>3" })
end)
t.test("focus_survives_hand_change", function()
  local c, log = rig(); c:setTurn({ phase = "discard" })
  c:setHand({ C(1), C(2) })
  t.eq(log, { "focus:3", "focus:2" })
end)
t.test("bater_only_in_discard_phase", function()
  local c, log = rig(); c:setTurn({ phase = "wait" }); c:press("bater")
  c:setTurn({ phase = "discard", canBater = true }); c:press("bater")
  t.eq(log, { "focus:3", "bater" })
end)
t.test("over_phase_ignores_everything", function()
  local c, log = rig(); c:setTurn({ phase = "discard" }); c:setTurn({ phase = "over" })
  c:press("left"); c:press("confirm"); c:press("moveLeft"); c:click(card(1)); c:drag(card(1), card(2))
  t.eq(log, { "focus:3", "focus:nil" })
end)
t.test("empty_click_clears_focus", function()
  local c, log = rig(); c:setTurn({ phase = "discard" }); c:click(nil)
  t.eq(log, { "focus:3", "focus:nil" })
end)

local h = cards.hand("7C 9D")
local X, Y = { kind = "card", card = h[1] }, { kind = "card", card = h[2] }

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

-- Revisão final: no começo da rodada o lixo está vazio; um clique numa carta (ou fora delas) tirava
-- o foco das pilhas e A/D/E não faziam mais nada. A/D voltam ao monte.
t.test("draw_phase_arrows_go_back_to_monte_after_a_click_elsewhere", function()
  local c, log = rig(); c:setTurn({ phase = "draw", lixo = false })
  c:click(card(2)); c:press("right"); c:press("confirm")
  c:click(nil); c:press("left"); c:press("confirm")
  t.eq(log, { "focus:monte", "focus:2", "focus:monte", "draw:monte", "focus:nil", "focus:monte", "draw:monte" })
end)
