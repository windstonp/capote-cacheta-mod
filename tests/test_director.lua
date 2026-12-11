local t = require("t"); local rng = require("cacheta.rng"); local fv = require("fakeview")
local Match = require("cacheta.match"); local Director = require("cacheta.director"); local melds = require("cacheta.melds")

local function setup(opts)
  local view = fv.newView(opts.hooks)
  local sch = fv.newScheduler()
  local human = opts.humanSeat
  local players = {}
  for i, name in ipairs({ "Alvesz", "Zé", "Cida", "Tião" }) do players[i] = { name = name, bot = i ~= human } end
  local m = Match.new({ players = players, rand = rng.new(opts.seed or 5), firstDealer = opts.firstDealer })
  local d = Director.new({ match = m, view = view, after = sch.after, humanSeat = human })
  return d, view, sch, m
end

local function startsWith(s, prefix) return s:sub(1, #prefix) == prefix end

t.test("start_deals_and_prompts_human", function()
  local d, view, sch = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  t.eq(view.calls[1].name, "roundStarted")
  t.ok(startsWith(view:last("status").args[1], "Sua vez: compre"), view:last("status").args[1])
  t.eq(d.active, true); t.eq(d.busy, false)
end)

t.test("human_action_on_bot_turn_is_refused", function()
  local d, view, _, m = setup({ humanSeat = 1, firstDealer = 1 })
  d:start()
  t.eq(m.round.turn, 2)
  local n = #view.calls
  local ok, err = d:humanDraw("monte")
  t.eq(ok, nil); t.eq(err, "not_your_turn"); t.eq(#view.calls, n)
end)

t.test("human_action_while_busy_is_refused", function()
  local d, _, sch = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  d.busy = true
  local ok, err = d:humanDraw("monte")
  t.eq(ok, nil); t.eq(err, "busy")
end)

t.test("human_turn_then_bots_play_back_to_human", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  t.ok(d:humanDraw("monte"))
  sch.pump()
  t.ok(startsWith(view:last("status").args[1], "Sua vez: descarte"), view:last("status").args[1])
  local hc = view:last("handChanged")
  t.eq(hc.args[1], 1)
  local expected = melds.sortForDisplay(m.round.hands[1], m.round.coringaRank)
  local got = {}; for i, c in ipairs(hc.args[2]) do got[i] = c.id end
  local want = {}; for i, c in ipairs(expected) do want[i] = c.id end
  t.eq(got, want)
  t.ok(d:humanDiscard(m.round.hands[1][1].id))
  sch.pump()
  t.eq(m.round.turn, 1)
  t.ok(startsWith(view:last("status").args[1], "Sua vez: compre"), view:last("status").args[1])
  t.eq(view:count("drew"), 4); t.eq(view:count("discarded"), 4)
end)

t.test("director_stop_silences_everything", function()
  local d, view, sch = setup({ humanSeat = 1, firstDealer = 1 })
  d:start()
  d:stop(); d:stop()
  local n = #view.calls
  sch.pump()
  t.eq(#view.calls, n); t.eq(d.active, false)
  local ok, err = d:humanDraw("monte"); t.eq(ok, nil); t.eq(err, "inactive")
end)

t.test("bot_only_matches_finish", function()
  local start = os.clock()
  for seed = 1, 200 do
    local m
    local hooks = {
      roundEnded = function(_, match)
        local r, ids, n = match.round, {}, 0
        local function add(c) assert(not ids[c.id], "id repetido"); ids[c.id] = true; n = n + 1 end
        for _, h in pairs(r.hands) do for _, c in ipairs(h) do add(c) end end
        for _, c in ipairs(r.monte) do add(c) end
        for _, c in ipairs(r.lixo) do add(c) end
        add(r.vira)
        assert(n == 104, "cartas: " .. n)
      end,
      matchOver = function(winner, match) assert(match.lives[winner] > 0, "vencedor sem vida") end,
    }
    local d, view, sch
    d, view, sch, m = setup({ humanSeat = nil, seed = seed, hooks = hooks })
    d:start()
    sch.pump(5000)
    t.eq(view:count("matchOver"), 1, "seed " .. seed)
  end
  local took = os.clock() - start
  t.ok(took < 20, "levou " .. took .. " s")
end)
