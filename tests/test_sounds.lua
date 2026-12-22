local t = require("t"); local fakeue = require("fakeue")

local function rig()
  local ue = fakeue.new()
  local played, loads = {}, 0
  ue.static["/Script/Engine.Default__GameplayStatics"] = fakeue.obj({
    PlaySound2D = function(_, ctx, s) played[#played + 1] = { ctx = ctx, sound = s.path } end,
  })
  _G.LoadAsset = function(path) loads = loads + 1; return fakeue.obj({ path = path }) end
  local sounds = require("cacheta.ue.sounds")
  local deck = fakeue.obj({})
  sounds.init(deck)
  return sounds, played, function() return loads end, deck
end

t.test("play_loads_the_game_sound_once_and_plays_it_on_the_deck", function()
  local sounds, played, loads, deck = rig()
  local g = require("cacheta.ue.gamerefs")
  sounds.play("deal"); sounds.play("deal"); sounds.play("shuffle")
  t.eq(#played, 3)
  t.eq({ played[1].sound, played[3].sound }, { g.sounds.deal, g.sounds.shuffle })
  t.ok(played[1].ctx == deck, "contexto = deck")
  t.eq(loads(), 2)
end)

t.test("unknown_kind_or_missing_asset_is_silent", function()
  local sounds, played = rig()
  _G.LoadAsset = function() return nil end
  sounds.play("nada"); sounds.play("play")
  t.eq(#played, 0)
end)
