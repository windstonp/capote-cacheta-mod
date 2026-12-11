-- Demo da Tarefa 8: mesa, sua mão de frente, leques dos bots, monte, lixo e vira.
-- Uso: cat tools/prelude.lua tools/demo_cards.lua | tools/run.sh
local host = require("cacheta.ue.host")
local cardview = require("cacheta.ue.cardview")
local log = require("cacheta.ue.log")
local Round = require("cacheta.round")
local rng = require("cacheta.rng")
local fan = require("cacheta.fan")
local melds = require("cacheta.melds")

local ZERO = { loc = { X = 0, Y = 0, Z = 0 }, rot = { Pitch = 0, Yaw = 0, Roll = 0 } }

local function show(tbl)
  cardview.destroyAll()
  local r = Round.new({ seats = { 1, 2, 3, 4 }, dealer = 4, rand = rng.new(7) })
  -- uma jogada para o lixo não ficar vazio na foto
  local drawn = r:draw(1, "monte"); r:discard(1, drawn.id)
  G.tbl, G.round = tbl, r
  local anchor = cardview.compose(cardview.HUMAN_HAND_OFFSET, tbl.cameraXf())
  local hand = melds.sortForDisplay(r.hands[1], r.coringaRank)
  local slots = fan.slots(#hand)
  for i, c in ipairs(hand) do cardview.place(c, anchor, slots[i], true, 0) end
  for s = 2, 4 do
    local seat = tbl.seats[s]
    local bs = fan.slots(#r.hands[s])
    for i, c in ipairs(r.hands[s]) do cardview.place(c, seat.hand, bs[i], false, 0, cardview.BOT_SCALE) end
  end
  for k, c in ipairs(r.monte) do
    cardview.place(c, tbl.monte, { loc = { X = 0, Y = 0, Z = k * 0.04 }, rot = ZERO.rot }, false, 0)
  end
  cardview.place(r.vira, tbl.vira, ZERO, true, 0)
  for k, c in ipairs(r.lixo) do
    cardview.place(c, tbl.lixo, { loc = { X = 0, Y = 0, Z = k * 0.04 }, rot = ZERO.rot }, true, 0)
  end
  log("demo: cartas na mesa (coringa " .. r.coringaRank .. ")")
end
G.show = show

local w = FindFirstOf("World")
if G.tbl and w:IsValid() and w:GetFullName():find("L_Bar", 1, true) then
  show(G.tbl)
  p("mesa já pronta: cartas recolocadas")
else
  host.enter(function(tbl) local ok, err = pcall(show, tbl); if not ok then log("erro: demo: " .. tostring(err)) end end)
  p("indo para a mesa")
end
