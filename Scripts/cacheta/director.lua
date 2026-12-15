-- Conduz a partida: rodadas, vez de cada um, bots e jogadas dos humanos. Não conhece a Unreal:
-- fala com uma plateia de views (cada uma do ponto de vista de um lugar, ou de quem assiste) e agenda
-- passos com after(segundos, fn).
local config = require("cacheta.config")
local melds = require("cacheta.melds")
local texts = require("cacheta.texts")
local bot = require("cacheta.bot")

local NOTICE_DELAY = 1.5 -- tempo de leitura de um aviso (monte embaralhado, eliminação)

local Director = {}
Director.__index = Director

--[[
  opts = {
    match, after = fun(seconds, fn),
    view, humanSeat = integer|nil,               -- offline: a view do humano (ou de quem assiste)
    humans = { [seat] = true } | nil,            -- lugares humanos (padrão: o humanSeat)
    audience = { { seat = integer|nil, view } }, -- padrão: { { seat = humanSeat, view = view } }
    turnSeconds = integer|nil,                   -- tempo da vez de um humano (nil = sem limite)
  }
  Ponto de vista: o texto da vez, a fase da vez (humanTurn), a mão (handChanged) e os avisos de jogada
  vão só para o membro do lugar; o resto vai para todos.
]]
function Director.new(opts)
  local humans = opts.humans
  if not humans then
    humans = {}
    if opts.humanSeat then humans[opts.humanSeat] = true end
  end
  return setmetatable({
    match = opts.match,
    after = opts.after,
    humanSeat = opts.humanSeat,
    humans = humans,
    audience = opts.audience or { { seat = opts.humanSeat, view = opts.view } },
    waiting = {},
    turnSeconds = opts.turnSeconds,
    turnToken = 0,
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
function Director:isHuman(seat) return seat ~= nil and self.humans[seat] == true end

-- Plateia ----------------------------------------------------------------------------------------

-- Chama o método em todas as views; devolve o maior tempo devolvido (as animações).
function Director:tell(method, ...)
  local best = 0
  for _, mb in ipairs(self.audience) do
    local r = mb.view[method](mb.view, ...)
    if type(r) == "number" and r > best then best = r end
  end
  return best
end

-- Só a view do lugar (se ele tiver uma).
function Director:tellSeat(seat, method, ...)
  for _, mb in ipairs(self.audience) do
    if mb.seat ~= nil and mb.seat == seat then return mb.view[method](mb.view, ...) end
  end
end

-- Uma linha de status por membro: fn(member) -> texto.
function Director:say(fn, withCoringa)
  for _, mb in ipairs(self.audience) do mb.view:status(fn(mb), withCoringa) end
end

-- withCoringa: a linha é da rodada e pode citar o coringa; a view decide (o painel ou o texto).
function Director:status(text, withCoringa)
  self:say(function() return text end, withCoringa)
end

-- Quem chega no meio assiste a partir da próxima rodada.
function Director:addWatcher(member)
  member.view:notice(texts.watchNextRound())
  self.waiting[#self.waiting + 1] = member
end

-- Assentos: nome, vidas, se saiu, se é a vez dele (só durante a rodada) e se é bot.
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
      bot = not self:isHuman(seat),
    }
  end
  self:tell("seatsChanged", seats)
end

-- Fase da vez para as views dos humanos: com seat, só para ele (draw/discard); sem, para todos com
-- lugar (wait/over).
function Director:humanTurn(turn, seat)
  if seat then
    self:tellSeat(seat, "humanTurn", turn)
    return
  end
  for _, mb in ipairs(self.audience) do
    if mb.seat ~= nil then mb.view:humanTurn(turn) end
  end
end

function Director:refreshHand(seat)
  local r = self.match.round
  if r and r.hands[seat] then
    self:tellSeat(seat, "handChanged", seat, melds.sortForDisplay(r.hands[seat], r.coringaRank))
  end
end

function Director:refreshHumanHand()
  if self.humanSeat then self:refreshHand(self.humanSeat) end
end

function Director:start()
  self.active, self.gen = true, self.gen + 1
  self:startRound()
end

function Director:stop()
  self.active, self.busy, self.gen = false, false, self.gen + 1
end

function Director:startRound()
  for _, mb in ipairs(self.waiting) do self.audience[#self.audience + 1] = mb end
  self.waiting = {}
  local r = self.match:startRound()
  self.busy = true
  local secs = self:tell("roundStarted", r, self.match)
  self:humanTurn({ phase = "wait" })
  self:refreshSeats()
  for seat = 1, #self.match.players do
    if self:isHuman(seat) then self:refreshHand(seat) end
  end
  self:schedule(secs, function() self:beginTurn() end)
end

function Director:beginTurn()
  local r = self.match.round
  local seat = r.turn
  self.turnToken = self.turnToken + 1
  self:refreshSeats()
  if self.turnSeconds then self:tell("turnTimer", seat, self:isHuman(seat) and self.turnSeconds or nil) end
  if self:isHuman(seat) then
    local name = self:name(seat)
    self:say(function(mb) return mb.seat == seat and texts.yourDraw() or texts.turnOf(name) end, true)
    self.busy = false
    self:humanTurn({ phase = "draw", lixo = #r.lixo > 0 }, seat)
    self:startTimer(seat)
  else
    self.busy = true
    self:status(texts.turnOf(self:name(seat)), true)
    self:schedule(config.BOT_DELAY, function() self:botDraw(seat) end)
  end
end

-- Tempo da vez de um humano: quando acaba, o bot joga o resto da vez por ele.
function Director:startTimer(seat)
  if not self.turnSeconds then return end
  local token = self.turnToken
  self:schedule(self.turnSeconds, function()
    local r = self.match.round
    if self.turnToken ~= token or r.turn ~= seat or r.result then return end
    self.turnToken = self.turnToken + 1
    self:tellSeat(seat, "notice", texts.timeUp())
    self:tellSeat(seat, "humanTurn", { phase = "wait" })
    self:botPlays(seat)
  end)
end

-- O bot joga o resto da vez do lugar, do ponto em que ela parou.
function Director:botPlays(seat)
  self.busy = true
  if self.match.round.phase == "draw" then self:botDraw(seat) else self:botDiscard(seat) end
end

-- Um jogador saiu: o lugar passa a ser de um bot.
function Director:seatLeft(seat)
  if not self.humans[seat] then return end
  self.humans[seat] = nil
  for i = #self.audience, 1, -1 do
    if self.audience[i].seat == seat then table.remove(self.audience, i) end
  end
  for i = #self.waiting, 1, -1 do
    if self.waiting[i].seat == seat then table.remove(self.waiting, i) end
  end
  self:tell("notice", texts.leftSeat(self:name(seat)))
  local r = self.match.round
  -- Ocupado na vez dele (distribuição ou compra assentando), o passo pendente vê o bot e segue.
  if self.active and r and not r.result and r.turn == seat and not self.busy then
    self.turnToken = self.turnToken + 1
    self.busy = true
    self:schedule(config.BOT_DELAY, function() self:botPlays(seat) end)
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
  local secs = self:tell("drew", seat, card, source, info)
  if self:isHuman(seat) then self:refreshHand(seat) end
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
  local secs = self:tell("discarded", seat, card)
  if self:isHuman(seat) then self:refreshHand(seat) end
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
  if res.discard then secs = self:tell("discarded", seat, res.discard) end
  if self:isHuman(seat) then self:refreshHand(seat) end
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
  self.turnToken = self.turnToken + 1
  if self.turnSeconds then self:tell("turnTimer", nil, nil) end
  self:humanTurn({ phase = "over" })
  local m = self.match
  local out = m:finishRound(result)
  if result.draw then
    self:status(texts.drawnRound())
  else
    local name = self:name(result.seat)
    self:say(function(mb) return texts.batida(mb.seat ~= result.seat and name or nil, result.livesLost) end)
  end
  local secs = self:tell("roundEnded", result, m)
  self:refreshSeats()
  local notices = {}
  for _, seat in ipairs(out.eliminated) do notices[#notices + 1] = texts.out(self:name(seat)) end
  local function nextNotice(i)
    if i <= #notices then
      self:status(notices[i])
      self:schedule(NOTICE_DELAY, function() nextNotice(i + 1) end)
    elseif m.over then
      local w = m.winner
      local wname = self:name(w)
      self:say(function(mb) return texts.winner(mb.seat ~= w and wname or nil) end)
      self:tell("matchOver", w, m)
    else
      self:startRound()
    end
  end
  self:schedule(secs, function() nextNotice(1) end)
end

-- Jogadas dos humanos ---------------------------------------------------------------------------

function Director:check(seat)
  if not self.active then return nil, "inactive" end
  if seat == nil then return nil, "not_your_turn" end
  if not self:isHuman(seat) then return nil, "bot" end
  local r = self.match.round
  if not r or r.turn ~= seat then return nil, "not_your_turn" end
  if self.busy then return nil, "busy" end
  return true
end

function Director:playerDraw(seat, source)
  local ok, err = self:check(seat)
  if not ok then return nil, err end
  local token = self.turnToken
  return self:doDraw(seat, source, function()
    if self.turnToken ~= token then return end
    -- saiu enquanto a compra assentava: o bot descarta
    if not self:isHuman(seat) then return self:botDiscard(seat) end
    local r = self.match.round
    local canBater = r:canBater(seat) ~= nil
    self:tellSeat(seat, "status", texts.yourDiscard(canBater), true)
    self.busy = false
    self:humanTurn({ phase = "discard", canBater = canBater }, seat)
  end)
end

function Director:playerDiscard(seat, cardId)
  local ok, err = self:check(seat)
  if not ok then return nil, err end
  -- batida automática: com as 10 fechadas bate de 10; se as 9 que ficam fecham, bate com esta carta
  local r = self.match.round
  local b = r:canBater(seat)
  if b and b.ten then return self:doBater(seat) end
  if b and r:closesWithout(seat, cardId) then return self:doBater(seat, cardId) end
  ok, err = self:doDiscard(seat, cardId)
  if ok then
    self:humanTurn({ phase = "wait" }, seat)
  elseif err == "cannot_discard_lixo_card" then
    self:tellSeat(seat, "notice", texts.cantDiscardLixo())
  end
  return ok, err
end

function Director:playerBater(seat)
  local ok, err = self:check(seat)
  if not ok then return nil, err end
  ok, err = self:doBater(seat)
  if not ok and err == "not_a_batida" then self:tellSeat(seat, "notice", texts.cantBater()) end
  return ok, err
end

function Director:humanDraw(source) return self:playerDraw(self.humanSeat, source) end
function Director:humanDiscard(cardId) return self:playerDiscard(self.humanSeat, cardId) end
function Director:humanBater() return self:playerBater(self.humanSeat) end

return Director
