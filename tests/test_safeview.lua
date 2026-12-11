local t = require("t"); local safeview = require("cacheta.safeview")

t.test("passes_calls_and_results_through", function()
  local view = { k = 2 }
  function view:drew(seat, card) return self.k + seat + card end
  local v = safeview.wrap(view, function() end)
  t.eq(v:drew(3, 4), 9)
end)

t.test("error_is_reported_and_returns_zero_seconds", function()
  local seen = {}
  local view = {}
  function view:roundStarted() error("sem âncora") end
  local v = safeview.wrap(view, function(name, err) seen[#seen + 1] = name .. ": " .. tostring(err) end)
  t.eq(v:roundStarted(), 0)
  t.eq(#seen, 1)
  t.eq(seen[1]:find("roundStarted: ", 1, true) == 1, true)
  t.eq(seen[1]:find("sem âncora", 1, true) ~= nil, true)
end)

t.test("non_function_fields_are_visible", function()
  local v = safeview.wrap({ humanSeat = 1 }, function() end)
  t.eq(v.humanSeat, 1)
end)
