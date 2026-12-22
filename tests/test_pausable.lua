local t = require("t"); local pausable = require("cacheta.pausable"); local scheduler = require("cacheta.scheduler")

t.test("runs_normally_when_not_paused", function()
  local s, ran = scheduler.new(), false
  local after = pausable.wrap(function(sec, fn) s:after(sec, fn) end, function() return false end, 0.1)
  s:step(0)
  after(1, function() ran = true end)
  s:step(1)
  t.eq(ran, true)
end)

t.test("waits_while_paused_then_runs", function()
  local s, ran, paused = scheduler.new(), false, true
  local after = pausable.wrap(function(sec, fn) s:after(sec, fn) end, function() return paused end, 0.1)
  s:step(0)
  after(1, function() ran = true end)
  s:step(1); t.eq(ran, false)
  s:step(5); t.eq(ran, false)
  paused = false
  s:step(5.1); t.eq(ran, true)
end)

t.test("pause_check_error_counts_as_not_paused", function()
  local s, ran = scheduler.new(), false
  local after = pausable.wrap(function(sec, fn) s:after(sec, fn) end, function() error("sem widget") end, 0.1)
  s:step(0)
  after(0, function() ran = true end)
  s:step(1)
  t.eq(ran, true)
end)
