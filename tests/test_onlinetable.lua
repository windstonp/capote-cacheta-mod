local t = require("t"); local fakeue = require("fakeue")

local onlinetable
local function trucoMatch(opts)
  local ue = fakeue.new()
  fakeue.trucoMatch(ue, opts)
  onlinetable = require("cacheta.ue.onlinetable")
  return ue
end

t.test("seats_are_listed_from_you_in_turn_order", function()
  local ue = trucoMatch({ players = 4, mine = 2 })
  local tbl, seats; onlinetable.enter({ role = "guest", mySeat = 2 }, function(t1, s) tbl, seats = t1, s end); ue.tick()
  t.eq(tbl.seats[1].pawn, seats[2].pawn); t.eq(tbl.seats[2].pawn, seats[3].pawn); t.eq(#tbl.seats, 4)
  t.eq(tbl.seats[4].pawn, seats[1].pawn); t.eq(seats[2].pawn, ue.pawns[2])
end)

t.test("seats_know_their_player_and_if_it_is_a_bot", function()
  local ue = trucoMatch({ players = 4, mine = 1, humans = 2 })
  local seats; onlinetable.enter({ role = "host", mySeat = 1 }, function(_, s) seats = s end); ue.tick()
  t.eq(seats[1].peer, "1"); t.eq(seats[1].bot, false); t.eq(seats[2].peer, "2"); t.eq(seats[1].name, "Gente1")
  t.eq(seats[3].peer, nil); t.eq(seats[3].bot, true); t.eq(seats[3].name, "Bot3"); t.eq(seats[3].seat, 3)
  t.eq(seats[3].playerState, ue.pawns[3].PlayerState)
end)

t.test("a_guest_follows_the_hosts_order_of_player_ids", function()
  local ue = trucoMatch({ players = 4, mine = 2 })
  -- a ordem do anfitrião manda, mesmo se o SeatIndex replicado disser outra coisa
  ue.pawns[3].PlayerState.SeatIndex, ue.pawns[4].PlayerState.SeatIndex = 3, 2
  local seats
  onlinetable.enter({ role = "guest", mySeat = 2, order = { 1, 2, -1000, -999 } }, function(_, s) seats = s end); ue.tick()
  t.eq(seats[3].pawn, ue.pawns[3]); t.eq(seats[4].pawn, ue.pawns[4])
end)

t.test("two_players_sit_facing", function()
  local ue = trucoMatch({ players = 2, mine = 1 }); local tbl
  onlinetable.enter({ role = "host", mySeat = 1 }, function(t1) tbl = t1 end); ue.tick()
  t.eq(#tbl.seats, 2); t.eq(tbl.seats[2].pawn, ue.pawnFacing(tbl.seats[1].pawn))
end)

t.test("a_seat_whose_player_left_is_reported", function()
  local ue = trucoMatch({ players = 4, mine = 1 }); local gone = {}
  onlinetable.enter({ role = "host", mySeat = 1 }, function() end, { onSeatGone = function(s) gone[#gone + 1] = s end })
  ue.tick(); ue.dropPlayer(3); ue.clock.advance(0.5); t.eq(gone, { 3 })
  ue.clock.advance(1); t.eq(gone, { 3 })
end)

t.test("the_audience_is_the_people_off_the_seats", function()
  local ue = trucoMatch({ players = 4, mine = 1, spectators = { 9 } }); local gone = {}
  onlinetable.enter({ role = "host", mySeat = 1 }, function() end, { onPeerGone = function(p) gone[#gone + 1] = p end })
  ue.tick()
  t.eq(onlinetable.audience(), { "9" })
  ue.dropSpectator(9); ue.clock.advance(0.5); t.eq(gone, { "9" })
end)

t.test("the_truco_is_frozen_on_the_host_only", function()
  local ue = trucoMatch({ players = 4, mine = 1 })
  onlinetable.enter({ role = "guest", mySeat = 1 }, function() end); ue.tick(); t.eq(ue.isFrozen(), false)
  onlinetable.release()
  onlinetable.enter({ role = "host", mySeat = 1 }, function() end); ue.tick(); t.eq(ue.isFrozen(), true)
end)

t.test("a_new_truco_table_is_frozen_in_its_first_frame", function()
  local ue = trucoMatch({ players = 4, mine = 1 })
  local hosting = false
  onlinetable.install(function() return hosting end)
  ue.tick(); t.eq(ue.isFrozen(), false)
  hosting = true; ue.tick(); t.eq(ue.isFrozen(), true)
end)

t.test("a_table_already_dealing_is_logged", function()
  local ue = trucoMatch({ players = 4, mine = 1, phase = 2 })
  onlinetable.enter({ role = "host", mySeat = 1 }, function() end); ue.tick()
  t.ok(ue.logHas("erro: mesa online: o Truco já começou"))
end)

t.test("a_spectator_table_has_no_you", function()
  local ue = trucoMatch({ players = 4 }); local tbl
  onlinetable.enter({ role = "spectator" }, function(t1) tbl = t1 end); ue.tick()
  t.eq(tbl.cameraXf().loc, ue.spectatorCameraLoc()); t.eq(tbl.seats[1].pawn, ue.pawns[1])
  local cam = ue.localPc.viewTargets[#ue.localPc.viewTargets]
  t.eq(cam.loc, ue.spectatorCameraLoc()); t.eq(ue.logHas("erro"), false)
  onlinetable.release(); t.eq(cam.valid, false)
end)

t.test("the_player_looks_through_their_own_character", function()
  local ue = trucoMatch({ players = 4, mine = 2 })
  onlinetable.enter({ role = "guest", mySeat = 2 }, function() end); ue.tick()
  t.eq(ue.localPc.viewTargets[#ue.localPc.viewTargets], ue.pawns[2])
end)

t.test("the_table_going_away_calls_on_leave_once", function()
  local ue = trucoMatch({ players = 4, mine = 1 }); local left = 0
  onlinetable.onLeave(function() left = left + 1 end)
  onlinetable.enter({ role = "host", mySeat = 1 }, function() end); ue.tick()
  ue.tableGone(); ue.clock.advance(0.5); ue.clock.advance(1)
  t.eq(left, 1)
end)

t.test("leaving_the_map_calls_on_leave", function()
  local ue = trucoMatch({ players = 4, mine = 1 }); local left = 0
  onlinetable.onLeave(function() left = left + 1 end)
  onlinetable.enter({ role = "host", mySeat = 1 }, function() end); ue.tick()
  fakeue.loadMap(ue); ue.clock.advance(1)
  t.eq(left, 1)
end)

t.test("released_tables_say_nothing", function()
  local ue = trucoMatch({ players = 4, mine = 1 }); local left, gone = 0, {}
  onlinetable.onLeave(function() left = left + 1 end)
  onlinetable.enter({ role = "host", mySeat = 1 }, function() end, { onSeatGone = function(s) gone[#gone + 1] = s end })
  ue.tick(); onlinetable.release()
  ue.dropPlayer(3); ue.tableGone(); ue.clock.advance(1)
  t.eq(left, 0); t.eq(gone, {})
end)

t.test("the_host_finds_its_own_seat", function()
  local ue = trucoMatch({ players = 4, mine = 3 }); local tbl
  onlinetable.enter({ role = "host" }, function(t1) tbl = t1 end); ue.tick()
  t.eq(tbl.seats[1].pawn, ue.pawns[3]); t.eq(ue.localPc.viewTargets[#ue.localPc.viewTargets], ue.pawns[3])
end)

t.test("end_match_shows_the_games_end_for_the_winners_team", function()
  local ue = trucoMatch({ players = 4, mine = 1 })
  onlinetable.endMatch(2); onlinetable.endMatch(3)
  t.eq(ue.gm.ended, { 1, 0 })
end)

-- Revisão final: a segunda partida na mesma sala tem um game mode novo, que pode cair no MESMO endereço do
-- anterior. O Truco dele também fica parado.
t.test("a_new_game_mode_at_the_old_address_is_frozen_too", function()
  local ue = trucoMatch({ players = 4, mine = 1 })
  onlinetable.enter({ role = "host", mySeat = 1 }, function() end); ue.tick()
  t.eq(ue.isFrozen(), true)
  onlinetable.release()
  ue.gm.bAutoStartFirstHand, ue.gm.bAutoAdvanceHands, ue.gm.bEnableTurnTimerForHumans = true, true, true
  onlinetable.enter({ role = "host", mySeat = 1 }, function() end); ue.tick()
  t.eq(ue.isFrozen(), true)
end)

-- Revisão final: uma mesa que não fica pronta (o deck ou os pawns não chegam ao convidado) avisa quem
-- pediu (hooks.onFail), uma vez; sem isso o mod ficava preso "entrando" até fechar o jogo.
t.test("a_table_that_never_gets_ready_says_so", function()
  local ue = trucoMatch({ players = 4, mine = 2 })
  ue.first["CapoteTrucoDeck"] = nil
  local failed = 0
  onlinetable.enter({ role = "guest", mySeat = 2 }, function() end, { onFail = function() failed = failed + 1 end })
  fakeue.advance(ue, 61)
  t.ok(ue.logHas("não ficou pronta")); t.eq(failed, 1)
  fakeue.advance(ue, 5); t.eq(failed, 1)
end)

t.test("a_ready_that_breaks_says_so", function()
  local ue = trucoMatch({ players = 4, mine = 1 })
  local failed = 0
  onlinetable.enter({ role = "host", mySeat = 1 }, function() error("quebrou") end, { onFail = function() failed = failed + 1 end })
  ue.tick(); ue.tick()
  t.ok(ue.logHas("onReady")); t.eq(failed, 1)
end)

t.test("the_freeze_watch_survives_an_error", function()
  local ue = trucoMatch({ players = 4, mine = 1 })
  local real, thrown = FindFirstOf, false
  FindFirstOf = function(name)
    if name == "CapoteTrucoGameMode" and not thrown then thrown = true; error("viagem") end
    return real(name)
  end
  onlinetable.install(function() return true end)
  ue.tick(); ue.tick()
  FindFirstOf = real
  t.eq(thrown, true); t.eq(ue.isFrozen(), true)
end)
