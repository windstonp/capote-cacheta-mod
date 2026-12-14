local t = require("t"); local scheduler = require("cacheta.scheduler")

t.test("after_runs_when_due_in_order", function()
  local s, log = scheduler.new(), {}
  s:step(10)
  s:after(0.5, function() log[#log + 1] = "b" end)
  s:after(0.2, function() log[#log + 1] = "a" end)
  s:after(0.2, function() log[#log + 1] = "a2" end)
  s:step(10.1); t.eq(log, {})
  s:step(10.3); t.eq(log, { "a", "a2" })
  s:step(11); t.eq(log, { "a", "a2", "b" })
  t.eq(s:pending(), false)
end)

t.test("timer_added_during_step_waits_for_next_step", function()
  local s, n = scheduler.new(), 0
  s:step(0)
  local function again() n = n + 1; s:after(0, again) end
  s:after(0, again)
  s:step(1); t.eq(n, 1)
  s:step(2); t.eq(n, 2)
end)

t.test("tickers_run_every_step_until_done", function()
  local s, seen = scheduler.new(), {}
  s:step(0)
  s:every(function(now) seen[#seen + 1] = now; return now >= 2 end)
  s:step(1); s:step(2); s:step(3)
  t.eq(seen, { 1, 2 })
  t.eq(s:pending(), false)
end)

t.test("cancel_and_clear", function()
  local s, ran = scheduler.new(), false
  s:step(0)
  local h = s:every(function() ran = true end)
  s:cancel(h)
  s:after(0, function() ran = true end)
  s:clear()
  s:step(1)
  t.eq(ran, false)
end)

t.test("errors_are_reported_and_do_not_stop_others", function()
  local s, errs, ok = scheduler.new(), {}, false
  s.onError = function(e) errs[#errs + 1] = e end
  s:step(0)
  s:after(0, function() error("boom") end)
  s:after(0, function() ok = true end)
  s:every(function() error("tick") end)
  s:step(1)
  t.eq(ok, true); t.eq(#errs, 2)
  t.eq(s:pending(), false)
end)

-- Revisão final: um laço que vive a sessão inteira (vigia, canal, congelamento) não pode morrer num erro só.
-- Com keep, o erro vai para o relatório uma vez (até mudar) e o laço segue.
t.test("a_kept_ticker_survives_errors_and_reports_each_new_one_once", function()
  local s, errs, n = scheduler.new(), {}, 0
  s.onError = function(e) errs[#errs + 1] = e end
  s:every(function()
    n = n + 1
    if n <= 3 then error("quebrou", 0) end
    if n == 4 then error("outro", 0) end
    return n >= 6
  end, { keep = true })
  for i = 1, 8 do s:step(i) end
  t.eq(n, 6); t.eq(errs, { "quebrou", "outro" }); t.eq(s:pending(), false)
end)
