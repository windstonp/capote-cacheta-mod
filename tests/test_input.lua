local t = require("t"); local fakeue = require("fakeue"); local controls = require("cacheta.controls")

local function inMatch()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local wbl = fakeue.widgetLibrary(ue)
  local input = require("cacheta.ue.input")
  local c = controls.new({})
  local paused = false
  input.install(c)
  input.setBlocked(function() return paused end)
  c:setActive(true)
  input.setCursor(true)
  return ue, input, wbl, c, function(v) paused = v end
end

t.test("cursor_mode_comes_back_after_pause_closes", function()
  local ue, _, wbl, _, setPaused = inMatch()
  t.eq(wbl.modes, { "GameAndUI" })
  setPaused(true); fakeue.advance(ue, 0.5)
  setPaused(false); fakeue.advance(ue, 0.5)
  -- o menu de pausa pode deixar o modo Game ao fechar: a partida pede GameAndUI de novo, uma vez
  t.eq(wbl.modes, { "GameAndUI", "GameAndUI" })
end)

t.test("pause_closing_outside_a_match_leaves_input_mode_alone", function()
  local ue, input, wbl, c, setPaused = inMatch()
  c:setActive(false)
  input.setCursor(false)
  setPaused(true); fakeue.advance(ue, 0.5)
  setPaused(false); fakeue.advance(ue, 0.5)
  t.eq(wbl.modes, { "GameAndUI", "GameOnly" })
end)

-- Teclado e mouse falsos no PlayerController; um controle falso anota o que a entrada pede.
local function rigged()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  fakeue.widgetLibrary(ue)
  local input = require("cacheta.ue.input")
  local calls = {}
  local function name(t) return t == nil and "nil" or (t.card and t.card.id or t.pile) end
  local c = {
    active = true,
    press = function(_, a) calls[#calls + 1] = a end,
    click = function(_, t) calls[#calls + 1] = "click:" .. name(t) end,
    drag = function(_, a, b) calls[#calls + 1] = "drag:" .. name(a) .. ">" .. name(b) end,
    key = function(_, k) calls[#calls + 1] = "key:" .. k end,
  }
  local down, mouse = {}, { X = 0 }
  gm.pc.IsInputKeyDown = function(_, k) return down[k.KeyName.name] == true end
  gm.pc.GetMousePosition = function(_, m) m.LocationX, m.LocationY = mouse.X, 0; return true end
  input.install(c)
  input.targetAt = function(x) return x > 0 and { kind = "card", card = { id = x } } or nil end
  local function tap(...)
    for _, k in ipairs({ ... }) do down[k] = true end
    fakeue.advance(ue, 0.1)
    for _, k in ipairs({ ... }) do down[k] = nil end
    fakeue.advance(ue, 0.1)
  end
  return ue, calls, down, mouse, tap
end

t.test("game_keys_press_actions_and_shift_moves", function()
  local _, calls, _, _, tap = rigged()
  tap("A"); tap("D"); tap("E"); tap("B"); tap("Left"); tap("Right")
  tap("LeftShift", "A"); tap("LeftShift", "D")
  t.eq(calls, { "left", "right", "confirm", "bater", "left", "right", "moveLeft", "moveRight" })
end)

t.test("f10_is_not_read_by_the_mod", function()
  local _, calls, _, _, tap = rigged()
  tap("F10")
  t.eq(calls, {})
end)

t.test("mouse_release_on_other_card_drags_else_clicks", function()
  local ue, calls, down, mouse = rigged()
  mouse.X = 1; down.LeftMouseButton = true; fakeue.advance(ue, 0.1)
  mouse.X = 3; down.LeftMouseButton = nil; fakeue.advance(ue, 0.1)
  mouse.X = 2; down.LeftMouseButton = true; fakeue.advance(ue, 0.1)
  down.LeftMouseButton = nil; fakeue.advance(ue, 0.1)
  mouse.X = 0; down.LeftMouseButton = true; fakeue.advance(ue, 0.1)
  down.LeftMouseButton = nil; fakeue.advance(ue, 0.1)
  t.eq(calls, { "drag:1>3", "click:2", "click:nil" })
end)
