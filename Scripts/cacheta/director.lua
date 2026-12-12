-- Conduz a partida: rodadas, vez de cada um, bots e ações do humano. Não conhece a Unreal:
-- fala com uma View e agenda passos com after(segundos, fn).
local config = require("cacheta.config")
local melds = require("cacheta.melds")
local texts = require("cacheta.texts")
local bot = require("cacheta.bot")

local NOTICE_DELAY = 1.5 -- tempo de leitura de um aviso (monte embaralhado, eliminação)

local Director = {}
Director.__index = Director

-- opts = { match, view, after = fun(seconds, fn), humanSeat = integer|nil }
function Director.new(opts)
  return setmetatable({
    match = opts.match,
    view = opts.view,
    after = opts.after,
    humanSeat = opts.humanSeat,
    active = false,
    busy = false,
    gen = 0,
  }, Director)
end

function Director:schedule(seconds, fn)
  local gen = self.gen
  self.after(seconds, function()
    if self.active and self.gen == gen then fn() end
  end)
end

function Director:name(seat) return self.match.players[seat].name end
function Director:isHuman(seat) return seat == self.humanSeat end

-- withCoringa: a linha é da rodada e pode citar o coringa; a view decide (o painel ou o texto).
function Director:status(text, withCoringa)
  self.view:status(text, withCoringa)
end

-- Assentos: nome, vidas, se saiu e se é a vez dele (só durante a rodada).
function Director:refreshSeats()
  local r = self.match.round
  local seats = {}
  for seat = 1, #self.match.players do
    local n = self.match.lives[seat]
    seats[seat] = {
      name = self:name(seat),
      lives = n,
      out = n <= 0,
      turn = r ~= nil and r.result == nil and r.turn == seat,
    }
  end
  self.view:seatsChanged(seats)
end

-- Fase da sua vez para a view (só quando há humano na mesa).
function Director:humanTurn(turn)
  if self.humanSeat then self.view:humanTurn(turn) end
end

function Director:refreshHumanHand()
  local r, seat = self.match.round, self.humanSeat
  if seat and r.hands[seat] then
    self.view:handChanged(seat, melds.sortForDisplay(r.hands[seat], r.coringaRank))
  end
end

function Director:start()
  self.active, self.gen = true, self.gen + 1
  self:startRound()
end

function Director:stop()
  self.active, self.busy, self.gen = false, false, self.gen + 1
end

function Director:startRound()
  local r = self.match:startRound()
  self.busy = true
  local secs = self.view:roundStarted(r, self.match) or 0
  self:humanTurn({ phase = "wait" })
  self:refreshSeats()
  self:refreshHumanHand()
  self:schedule(secs, function() self:beginTurn() end)
end

function Director:beginTurn()
  local r = self.match.round
  local seat = r.turn
  self:refreshSeats()
  if self:isHuman(seat) then
    self:status(texts.yourDraw(), true)
    self.busy = false
    self:humanTurn({ phase = "draw", lixo = #r.lixo > 0 })
  else
    self.busy = true
    self:status(texts.turnOf(self:name(seat)), true)
    self:schedule(config.BOT_DELAY, function() self:botDraw(seat) end)
  end
end

-- Compra (bot ou humano). Devolve true se a rodada seguiu, false se empatou por falta de cartas.
function Director:doDraw(seat, source, after)
  local r = self.match.round
  local card, info = r:draw(seat, source)
  if not card then
    if info == "round_drawn" then
      self:endRound(r.result)
      return true
    end
    return nil, info
  end
  local secs = self.view:drew(seat, card, source, info) or 0
  if self:isHuman(seat) then self:refreshHumanHand() end
  if info then
    self:status(texts.reshuffled())
    secs = secs + NOTICE_DELAY
  end
  self.busy = true
  self:schedule(secs + (self:isHuman(seat) and 0 or config.BOT_DELAY), after)
  return true
end

function Director:doDiscard(seat, cardId)
  local r = self.match.round
  local card
  for _, c in ipairs(r.hands[seat]) do if c.id == cardId then card = c end end
  local ok, err = r:discard(seat, cardId)
  if not ok then return nil, err end
  local secs = self.view:discarded(seat, card) or 0
  if self:isHuman(seat) then self:refreshHumanHand() end
  self.busy = true
  self:schedule(secs + (self:isHuman(seat) and 0 or config.BOT_DELAY), function() self:beginTurn() end)
  return true
end

function Director:doBater(seat, discardId)
  local r = self.match.round
  local res, err = r:bater(seat, discardId)
  if not res then return nil, err end
  self.busy = true
  local secs = 0
  if res.discard then secs = self.view:discarded(seat, res.discard) or 0 end
  if self:isHuman(seat) then self:refreshHumanHand() end
  self:schedule(secs, function() self:endRound(res) end)
  return true
end

function Director:botDraw(seat)
  local r = self.match.round
  local lixoTop = r.lixo[#r.lixo]
  local source = bot.chooseDraw(r.hands[seat], lixoTop, r.coringaRank)
  self:doDraw(seat, source, function() self:botDiscard(seat) end)
end

function Director:botDiscard(seat)
  local r = self.match.round
  if r:canBater(seat) then
    self:doBater(seat)
    return
  end
  local id = bot.chooseDiscard(r.hands[seat], r.coringaRank, r.fromLixo and r.fromLixo.id)
  self:doDiscard(seat, id)
end

function Director:endRound(result)
  self.busy = true
  self:humanTurn({ phase = "over" })
  local m = self.match
  local out = m:finishRound(result)
  if result.draw then
    self:status(texts.drawnRound())
  else
    self:status(texts.batida(not self:isHuman(result.seat) and self:name(result.seat) or nil, result.livesLost))
  end
  local secs = self.view:roundEnded(result, m) or 0
  self:refreshSeats()
  local notices = {}
  for _, seat in ipairs(out.eliminated) do notices[#notices + 1] = texts.out(self:name(seat)) end
  local function nextNotice(i)
    if i <= #notices then
      self:status(notices[i])
      self:schedule(NOTICE_DELAY, function() nextNotice(i + 1) end)
    elseif m.over then
      local w = m.winner
      self:status(texts.winner(not self:isHuman(w) and self:name(w) or nil))
      self.view:matchOver(w, m)
    else
      self:startRound()
    end
  end
  self:schedule(secs, function() nextNotice(1) end)
end

-- Ações do humano ------------------------------------------------------------

function Director:check()
  if not self.active then return nil, "inactive" end
  local r = self.match.round
  if not self.humanSeat or not r or r.turn ~= self.humanSeat then return nil, "not_your_turn" end
  if self.busy then return nil, "busy" end
  return true
end

function Director:humanDraw(source)
  local ok, err = self:check()
  if not ok then return nil, err end
  return self:doDraw(self.humanSeat, source, function()
    local r = self.match.round
    local canBater = r:canBater(self.humanSeat) ~= nil
    self:status(texts.yourDiscard(canBater), true)
    self.busy = false
    self:humanTurn({ phase = "discard", canBater = canBater })
  end)
end

function Director:humanDiscard(cardId)
  local ok, err = self:check()
  if not ok then return nil, err end
  -- batida automática: com as 10 fechadas bate de 10; se as 9 que ficam fecham, bate com esta carta
  local r = self.match.round
  local b = r:canBater(self.humanSeat)
  if b and b.ten then return self:doBater(self.humanSeat) end
  if b and r:closesWithout(self.humanSeat, cardId) then return self:doBater(self.humanSeat, cardId) end
  ok, err = self:doDiscard(self.humanSeat, cardId)
  if ok then
    self:humanTurn({ phase = "wait" })
  elseif err == "cannot_discard_lixo_card" then
    self.view:notice(texts.cantDiscardLixo())
  end
  return ok, err
end

function Director:humanBater()
  local ok, err = self:check()
  if not ok then return nil, err end
  ok, err = self:doBater(self.humanSeat)
  if not ok and err == "not_a_batida" then self.view:notice(texts.cantBater()) end
  return ok, err
end

return Director
