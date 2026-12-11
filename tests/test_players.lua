local t = require("t"); local players = require("cacheta.players")

t.test("empty_seat_name_falls_back", function()
  t.eq({ players.botName(nil, 2), players.botName("", 2), players.botName("  ", 3), players.botName("Bete", 2), players.botName(nil, 9) },
       { "Zé", "Zé", "Cida", "Bete", "Bot 9" })
end)
