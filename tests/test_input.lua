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
