-- Partida de Cacheta: vidas, eliminação, rodízio do carteador e vencedor.
local Round = require("cacheta.round")
local defaults = require("cacheta.config")

local Match = {}
Match.__index = Match

-- opts = { players = { {name, bot} ... }, rand, firstDealer = integer|nil, config = opcional }
function Match.new(opts)
  local cfg = opts.config or defaults
  local self = setmetatable({
    players = opts.players,
    rand = opts.rand,
    config = cfg,
    firstDealer = opts.firstDealer,
    lives = {},
    dealer = nil,
    round = nil,
    over = false,
    winner = nil,
  }, Match)
  for seat = 1, #opts.players do self.lives[seat] = cfg.LIVES end
  return self
end

function Match:alive()
  local out = {}
  for seat = 1, #self.players do
    if self.lives[seat] > 0 then out[#out + 1] = seat end
  end
  return out
end

local function nextAlive(self, seat)
  local n = #self.players
  for step = 1, n do
    local s = (seat - 1 + step) % n + 1
    if self.lives[s] > 0 then return s end
  end
  return seat
end

function Match:startRound()
  local alive = self:alive()
  if self.dealer == nil then
    self.dealer = self.firstDealer or alive[self.rand(#alive)]
  else
    self.dealer = nextAlive(self, self.dealer)
  end
  self.round = Round.new({ seats = alive, dealer = self.dealer, rand = self.rand, config = self.config })
  return self.round
end

function Match:finishRound(result)
  local out = { eliminated = {}, winner = nil }
  if result.draw then return out end
  for _, seat in ipairs(self:alive()) do
    if seat ~= result.seat then
      self.lives[seat] = math.max(0, self.lives[seat] - result.livesLost)
      if self.lives[seat] == 0 then out.eliminated[#out.eliminated + 1] = seat end
    end
  end
  local alive = self:alive()
  if #alive == 1 then
    self.over, self.winner = true, alive[1]
    out.winner = alive[1]
  end
  return out
end

return Match
