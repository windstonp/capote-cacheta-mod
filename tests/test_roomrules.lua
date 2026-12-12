local t = require("t"); local roomrules = require("cacheta.roomrules")

t.test("defaults_when_the_room_says_nothing", function()
  t.eq(roomrules.normalize({}), { variant = "original", players = 4, turnSeconds = 30, spectators = true, seeCards = false })
end)

t.test("players_snap_to_2_or_4", function()
  t.eq(roomrules.normalize({ players = 2 }).players, 2)
  t.eq(roomrules.normalize({ players = 3 }).players, 4)
  t.eq(roomrules.normalize({ players = 6 }).players, 4)
end)

t.test("turn_seconds_snap_to_the_nearest_choice", function()
  t.eq(roomrules.normalize({ turnSeconds = 20 }).turnSeconds, 15)
  t.eq(roomrules.normalize({ turnSeconds = 0 }).turnSeconds, 30) -- "Padrão" do jogo
  t.eq(roomrules.normalize({ turnSeconds = 60 }).turnSeconds, 60)
  t.eq(roomrules.normalize({ turnSeconds = 100 }).turnSeconds, 60)
end)

t.test("booleans_pass_through", function()
  local r = roomrules.normalize({ spectators = false, seeCards = true })
  t.eq(r.spectators, false); t.eq(r.seeCards, true)
end)

t.test("settings_list_matches_the_spec_table", function()
  local ids = {}
  for i, s in ipairs(roomrules.SETTINGS) do ids[i] = s.id end
  t.eq(ids, { "variant", "players", "turnSeconds", "spectators", "seeCards" })
end)
