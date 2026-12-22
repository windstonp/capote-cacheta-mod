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

local function C(id, rank, suit) return { id = id, rank = rank, suit = suit } end
local function batidaHand()
  return { C(1001, 1, "S"), C(1002, 2, "S"), C(1003, 3, "S"), C(1004, 4, "H"), C(1005, 4, "D"),
           C(1006, 4, "C"), C(1007, 7, "C"), C(1008, 8, "C"), C(1009, 9, "C"), C(1010, 13, "D") }
end
local function phases(view)
  local out = {}
  for _, c in ipairs(view.calls) do if c.name == "humanTurn" then out[#out + 1] = c.args[1].phase end end
  return out
end

t.test("human_turn_phases_follow_the_round", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  t.eq(phases(view), { "wait", "draw" })
  t.ok(d:humanDraw("monte")); sch.pump()
  t.eq(view:last("humanTurn").args[1].phase, "discard")
  t.eq(type(view:last("humanTurn").args[1].canBater), "boolean")
  t.ok(d:humanDiscard(m.round.hands[1][1].id))
  t.eq(phases(view)[4], "wait")
end)
t.test("seats_changed_marks_turn", function()
  local d, view, sch = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  local s = view:last("seatsChanged").args[1]
  t.eq({ s[1].name, s[1].lives, s[1].out, s[1].turn, s[2].turn }, { "Alvesz", 5, false, true, false })
end)
t.test("refused_lixo_discard_shows_notice", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  m.round.lixo = { C(1001, 13, "D") }
  t.ok(d:humanDraw("lixo")); sch.pump()
  local ok, err = d:humanDiscard(1001)
  t.eq({ ok, err }, { nil, "cannot_discard_lixo_card" })
  t.eq(view:last("notice").args[1], "Essa carta veio do lixo: descarte outra")
end)
t.test("refused_bater_shows_notice", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  t.ok(d:humanDraw("monte")); sch.pump()
  m.round.hands[1] = { C(1001, 1, "S"), C(1002, 3, "H"), C(1003, 5, "D"), C(1004, 7, "C"), C(1005, 9, "S"),
                       C(1006, 11, "H"), C(1007, 13, "D"), C(1008, 2, "C"), C(1009, 6, "S"), C(1010, 10, "H") }
  local ok, err = d:humanBater()
  t.eq({ ok, err }, { nil, "not_a_batida" })
  t.eq(view:last("notice").args[1], "Ainda não dá para bater")
end)
t.test("human_bater_ends_round_with_lives_lost", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  t.ok(d:humanDraw("monte")); sch.pump()
  local r = m.round
  r.fromLixo = nil; r.hands[1] = batidaHand()
  t.ok(d:humanBater()); sch.pump()
  t.eq(r.result.seat, 1); t.eq(m.lives[1], 5); t.ok(m.lives[2] < 5)
  local p = phases(view); local sawOver = false
  for _, x in ipairs(p) do if x == "over" then sawOver = true end end
  t.ok(sawOver, "humanTurn over")
end)
t.test("reshuffle_notice_then_discard_prompt", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  m.round.monte = {}
  m.round.lixo = { C(1001, 2, "S"), C(1002, 3, "S"), C(1003, 4, "S") }
  t.ok(d:humanDraw("monte")); sch.pump()
  local st = {}
  for _, c in ipairs(view.calls) do if c.name == "status" then st[#st + 1] = c.args[1] end end
  t.eq(st[#st - 1], "O monte acabou: o lixo foi embaralhado")
  t.ok(startsWith(st[#st], "Sua vez: descarte"), st[#st])
end)
t.test("drawn_round_through_director_keeps_lives", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  m.round.monte = {}; m.round.lixo = { C(1001, 2, "S") }
  t.ok(d:humanDraw("monte")); sch.pump()
  t.eq(m.lives, { 5, 5, 5, 5 })
  local saw = false
  for _, c in ipairs(view.calls) do if c.name == "status" and c.args[1] == "Rodada empatada: ninguém perde vida" then saw = true end end
  t.ok(saw, "aviso de empate")
end)
t.test("elimination_notice_names_the_player", function()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  m.lives[2] = 1
  t.ok(d:humanDraw("monte")); sch.pump()
  m.round.fromLixo = nil; m.round.hands[1] = batidaHand()
  t.ok(d:humanBater()); sch.pump()
  local saw = false
  for _, c in ipairs(view.calls) do if c.name == "status" and c.args[1] == "Zé saiu da mesa" then saw = true end end
  t.ok(saw, "aviso de eliminação")
end)

-- Batida automática: o descarte que deixa a mão fechada bate, sem apertar B.
local function discardTurn()
  local d, view, sch, m = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  t.ok(d:humanDraw("monte")); sch.pump()
  local r = m.round
  r.fromLixo = nil; r.coringaRank = 6 -- nenhum 6 nas mãos abaixo
  return d, view, sch, m, r
end
t.test("discarding_the_card_that_closes_the_hand_bates", function()
  local d, view, sch, m, r = discardTurn()
  r.hands[1] = batidaHand()
  t.ok(d:humanDiscard(1010)); sch.pump()
  t.eq(r.result.seat, 1)
  t.eq(r.result.discard.id, 1010)
  t.eq(r.result.ten, false)
  t.eq(m.lives[1], 5); t.ok(m.lives[2] < 5)
end)
t.test("discarding_a_card_that_leaves_the_hand_open_just_discards", function()
  local d, view, sch, m, r = discardTurn()
  r.hands[1] = batidaHand()
  t.ok(d:humanDiscard(1001))
  t.eq(r.result, nil)
  t.eq(r.lixo[#r.lixo].id, 1001)
end)
t.test("discarding_with_all_ten_closed_bates_with_ten", function()
  local d, view, sch, m, r = discardTurn()
  r.hands[1] = { C(1001, 1, "S"), C(1002, 2, "S"), C(1003, 3, "S"), C(1004, 4, "H"), C(1005, 4, "D"),
                 C(1006, 4, "C"), C(1007, 7, "C"), C(1008, 8, "C"), C(1009, 9, "C"), C(1010, 10, "C") }
  t.ok(d:humanDiscard(1003)); sch.pump()
  t.eq(r.result.seat, 1)
  t.eq(r.result.ten, true)
  t.eq(r.result.discard, nil)
end)
t.test("lixo_card_is_still_refused_when_the_rest_would_close", function()
  local d, view, sch, m, r = discardTurn()
  r.hands[1] = batidaHand()
  r.fromLixo = r.hands[1][10]
  local ok, err = d:humanDiscard(1010)
  t.eq({ ok, err }, { nil, "cannot_discard_lixo_card" })
  t.eq(r.result, nil)
end)

-- O director só diz que a linha leva o coringa; quem decide como mostrar é a view (painel ou texto).
t.test("status_lines_with_the_coringa_tell_the_view", function()
  local d, view, sch = setup({ humanSeat = 1, firstDealer = 4 })
  d:start(); sch.pump()
  local last = view:last("status")
  t.eq(last.args[1], "Sua vez: compre do monte ou do lixo")
  t.eq(last.args[2], true)
end)

-- Plateia (fase 3): dois humanos (1 e 2) e dois bots, cada humano com a sua view.
local texts = require("cacheta.texts")
local function setup2(opts)
  local A, B = fv.newView(), fv.newView()
  local sch = opts.turnSeconds and fv.newClock() or fv.newScheduler()
  local players = {}
  for i, name in ipairs({ "Alvesz", "Zé", "Cida", "Tião" }) do players[i] = { name = name, bot = i > 2 } end
  local m = Match.new({ players = players, rand = rng.new(opts.seed or 5), firstDealer = opts.firstDealer })
  local audience = { { seat = 1, view = A }, { seat = 2, view = B } }
  for _, e in ipairs(opts.extra or {}) do audience[#audience + 1] = e end
  local d = Director.new({
    match = m, after = sch.after, humanSeat = 1, humans = { [1] = true, [2] = true },
    audience = audience, turnSeconds = opts.turnSeconds,
  })
  return d, A, B, sch, m
end

t.test("two_humans_each_get_their_own_turn_texts", function()
  local d, A, B, sch = setup2({ firstDealer = 4 }); d:start(); sch.pump()
  t.ok(startsWith(A:last("status").args[1], "Sua vez: compre"), A:last("status").args[1])
  t.eq(B:last("status").args[1], texts.turnOf("Alvesz"))
end)

t.test("hand_goes_only_to_its_owner", function()
  local d, A, B, sch = setup2({ firstDealer = 4 }); d:start(); sch.pump()
  t.ok(A:count("handChanged") > 0); t.ok(B:count("handChanged") > 0)
  for _, c in ipairs(A.calls) do if c.name == "handChanged" then t.eq(c.args[1], 1) end end
  for _, c in ipairs(B.calls) do if c.name == "handChanged" then t.eq(c.args[1], 2) end end
end)

t.test("remote_seat_plays_through_player_actions", function()
  local d, A, _, sch, m = setup2({ firstDealer = 1 }); d:start(); sch.pump()
  t.eq(m.round.turn, 2)
  t.ok(d:playerDraw(2, "monte")); sch.pump()
  t.ok(d:playerDiscard(2, m.round.hands[2][1].id)); sch.pump()
  local seen = false
  for _, c in ipairs(A.calls) do if c.name == "discarded" and c.args[1] == 2 then seen = true end end
  t.ok(seen); t.eq(m.round.turn, 1)
end)

t.test("actions_for_another_seat_are_refused", function()
  local d, _, _, sch = setup2({ firstDealer = 4 }); d:start(); sch.pump()
  t.eq(select(2, d:playerDraw(2, "monte")), "not_your_turn")
  t.eq(select(2, d:playerDraw(3, "monte")), "bot")
end)

t.test("repeated_draw_is_refused", function()
  local d, A, _, sch, m = setup2({ firstDealer = 4 }); d:start(); sch.pump()
  t.ok(d:playerDraw(1, "monte"))
  t.eq(d:playerDraw(1, "monte"), nil); sch.pump()
  t.eq(d:playerDraw(1, "monte"), nil)
  t.eq(#m.round.hands[1], 10); t.eq(A:count("drew"), 1)
end)

t.test("timer_runs_out_and_the_bot_plays_for_the_seat", function()
  local d, A, B, clk, m = setup2({ firstDealer = 4, turnSeconds = 30 }); d:start(); clk.advance(5)
  t.eq(A:last("turnTimer").args, { 1, 30 })
  clk.advance(24); t.eq(m.round.turn, 1); t.eq(A:count("drew"), 0)
  clk.advance(2)
  t.eq(A:last("notice").args[1], texts.timeUp())
  t.ok(B:count("discarded") >= 1); t.ok(m.round.turn ~= 1)
  t.eq(A:last("humanTurn").args[1].phase, "wait")
end)

t.test("acting_in_time_cancels_the_timer", function()
  local d, A, _, clk, m = setup2({ firstDealer = 4, turnSeconds = 30 }); d:start(); clk.advance(5)
  t.ok(d:playerDraw(1, "monte")); clk.advance(1)
  t.ok(d:playerDiscard(1, m.round.hands[1][1].id)); clk.advance(40)
  for _, c in ipairs(A.calls) do t.ok(not (c.name == "notice" and c.args[1] == texts.timeUp())) end
end)

t.test("bots_turns_hide_the_timer", function()
  local d, A, _, clk, m = setup2({ firstDealer = 2, turnSeconds = 30 })
  d:start(); clk.advance(0.5)
  t.eq(m.round.turn, 3)
  local last = A:last("turnTimer"); t.eq(last.args[1], 3); t.eq(last.args[2], nil)
end)

t.test("a_seat_that_leaves_on_its_draw_is_played_by_the_bot", function()
  local d, A, _, sch, m = setup2({ firstDealer = 1 }); d:start(); sch.pump()
  t.eq(m.round.turn, 2)
  d:seatLeft(2)
  t.eq(A:last("notice").args[1], texts.leftSeat("Zé")); sch.pump()
  t.ok(m.round.turn ~= 2)
  t.eq(select(2, d:playerDraw(2, "monte")), "bot")
end)

t.test("a_seat_that_leaves_after_drawing_is_discarded_by_the_bot", function()
  local d, _, _, sch, m = setup2({ firstDealer = 1 }); d:start(); sch.pump()
  t.ok(d:playerDraw(2, "monte")); sch.pump()
  d:seatLeft(2); sch.pump()
  t.ok(m.round.turn ~= 2 or m.round.result ~= nil); t.ok(#m.round.hands[2] <= 9)
end)

t.test("a_seat_that_leaves_while_its_draw_settles_is_discarded_by_the_bot", function()
  local d, _, _, sch, m = setup2({ firstDealer = 1 }); d:start(); sch.pump()
  t.ok(d:playerDraw(2, "monte"))
  d:seatLeft(2); sch.pump()
  t.ok(m.round.turn ~= 2 or m.round.result ~= nil); t.ok(#m.round.hands[2] <= 9)
end)

t.test("a_seat_that_leaves_during_the_deal_is_a_bot_on_its_turn", function()
  local d, _, B, sch, m = setup2({ firstDealer = 1 }); d:start()
  d:seatLeft(2); sch.pump()
  t.ok(m.round.turn ~= 2)
  for _, c in ipairs(B.calls) do t.ok(not (c.name == "humanTurn" and c.args[1].phase == "draw")) end
end)

t.test("a_watcher_starts_at_the_next_round", function()
  local d, _, _, sch = setup2({ firstDealer = 4 }); d:start(); sch.pump()
  local S = fv.newView(); d:addWatcher({ seat = nil, view = S })
  t.eq(S:last("notice").args[1], texts.watchNextRound()); t.eq(S:count("drew"), 0)
  t.ok(d:playerDraw(1, "monte")); sch.pump()
  t.eq(S:count("drew"), 0)
end)

t.test("a_spectator_reads_every_turn_by_name", function()
  local S = fv.newView()
  local d, _, _, sch = setup2({ firstDealer = 4, extra = { { seat = nil, view = S } } }); d:start(); sch.pump()
  t.eq(S:last("status").args[1], texts.turnOf("Alvesz")); t.eq(S:count("handChanged"), 0)
  t.eq(S:count("roundStarted"), 1)
end)

-- Online: só os bots são da mesa; a mão de cada pessoa é dela (o anfitrião não levanta nem abaixa).
t.test("seats_changed_says_who_is_a_bot", function()
  local view, sch = fv.newView(), fv.newScheduler()
  local players = {}
  for i, name in ipairs({ "Alvesz", "Zé", "Cida", "Tião" }) do players[i] = { name = name, bot = i ~= 1 and i ~= 3 } end
  local m = Match.new({ players = players, rand = rng.new(5), firstDealer = 4 })
  local d = Director.new({ match = m, view = view, after = sch.after, humanSeat = 1, humans = { [1] = true, [3] = true } })
  d:start(); sch.pump()
  local s = view:last("seatsChanged").args[1]
  t.eq({ s[1].bot, s[2].bot, s[3].bot, s[4].bot }, { false, true, false, true })
end)
