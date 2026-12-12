-- Uma rodada de Cacheta: dá as cartas, vira, compras, descartes e batida.
local cards = require("cacheta.cards")
local melds = require("cacheta.melds")
local defaults = require("cacheta.config")

local Round = {}
Round.__index = Round

local function nextSeat(seats, seat)
  for i, s in ipairs(seats) do
    if s == seat then return seats[i % #seats + 1] end
  end
  return seats[1]
end

-- opts = { seats = integer[], dealer = integer, rand = fun(n), config = tabela opcional }
function Round.new(opts)
  local cfg = opts.config or defaults
  local self = setmetatable({
    seats = opts.seats,
    dealer = opts.dealer,
    rand = opts.rand,
    config = cfg,
    hands = {},
    lixo = {},
    phase = "draw",
    fromLixo = nil,
    result = nil,
  }, Round)
  local shoe = cards.shuffle(cards.newShoe(cfg.DECKS), opts.rand)
  for _ = 1, cfg.HAND_SIZE do
    for _, seat in ipairs(self.seats) do
      self.hands[seat] = self.hands[seat] or {}
      table.insert(self.hands[seat], table.remove(shoe))
    end
  end
  self.vira = table.remove(shoe)
  self.coringaRank = cards.nextRank(self.vira.rank)
  self.monte = shoe
  self.turn = nextSeat(self.seats, self.dealer)
  return self
end

function Round:draw(seat, source)
  if self.phase == "over" then return nil, "wrong_phase" end
  if seat ~= self.turn then return nil, "not_your_turn" end
  if self.phase ~= "draw" then return nil, "wrong_phase" end
  local reshuffled = false
  local card
  if source == "lixo" then
    if #self.lixo == 0 then return nil, "lixo_empty" end
    card = table.remove(self.lixo)
    self.fromLixo = card
  else
    if #self.monte == 0 then
      -- o lixo, menos a carta do topo, vira o monte
      local top = table.remove(self.lixo)
      self.monte = cards.shuffle(self.lixo, self.rand)
      self.lixo = { top }
      reshuffled = true
      if #self.monte == 0 then
        self.phase = "over"
        self.result = { draw = true }
        return nil, "round_drawn"
      end
    end
    card = table.remove(self.monte)
    self.fromLixo = nil
  end
  table.insert(self.hands[seat], card)
  self.phase = "discard"
  return card, reshuffled
end

local function indexOf(hand, cardId)
  for i, c in ipairs(hand) do
    if c.id == cardId then return i end
  end
  return nil
end

function Round:discard(seat, cardId)
  if seat ~= self.turn then return nil, "not_your_turn" end
  if self.phase ~= "discard" then return nil, "wrong_phase" end
  local i = indexOf(self.hands[seat], cardId)
  if not i then return nil, "card_not_in_hand" end
  if self.fromLixo and self.fromLixo.id == cardId then return nil, "cannot_discard_lixo_card" end
  table.insert(self.lixo, table.remove(self.hands[seat], i))
  self.fromLixo = nil
  self.turn = nextSeat(self.seats, seat)
  self.phase = "draw"
  return true
end

function Round:canBater(seat)
  if seat ~= self.turn or self.phase ~= "discard" then return nil end
  return melds.findBatida(self.hands[seat], self.coringaRank, self.fromLixo and self.fromLixo.id)
end

-- A batida que descarta esta carta: as outras 9 fecham em jogos (a do lixo não pode sair).
function Round:closesWithout(seat, cardId)
  if seat ~= self.turn or self.phase ~= "discard" then return nil end
  if self.fromLixo and self.fromLixo.id == cardId then return nil end
  local rest, card = {}, nil
  for _, c in ipairs(self.hands[seat]) do
    if c.id == cardId then card = c else rest[#rest + 1] = c end
  end
  if not card then return nil end
  local b = melds.findBatida(rest, self.coringaRank)
  if not (b and b.ten) then return nil end
  return { melds = b.melds, discard = card, ten = false }
end

-- discardId: bate descartando esta carta; sem ele, a melhor batida (a de 10, se houver).
function Round:bater(seat, discardId)
  if seat ~= self.turn then return nil, "not_your_turn" end
  if self.phase ~= "discard" then return nil, "wrong_phase" end
  local b
  if discardId then b = self:closesWithout(seat, discardId) else b = self:canBater(seat) end
  if not b then return nil, "not_a_batida" end
  if b.discard then
    local i = indexOf(self.hands[seat], b.discard.id)
    table.insert(self.lixo, table.remove(self.hands[seat], i))
  end
  self.result = {
    seat = seat,
    melds = b.melds,
    discard = b.discard,
    ten = b.ten,
    livesLost = b.ten and self.config.LIVES_LOST_TEN or self.config.LIVES_LOST_NORMAL,
  }
  self.phase = "over"
  return self.result
end

return Round
