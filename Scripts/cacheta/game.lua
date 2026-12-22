--[[
  A partida de Cacheta no jogo: leva à mesa (host), cria a partida, o diretor, a view, o HUD
  e liga os controles. game.stop() desfaz tudo e é idempotente.
  Online (fase 3): game.startOnline na mesa do Truco de uma sala (onlinetable). O anfitrião conduz a partida
  (diretor + hostside) e manda "start" a cada convidado e a quem assiste; o convidado entra com o "start" e
  repete na view o que o anfitrião manda (guestside). Online a partida não pausa.
]]
local config = require("cacheta.config")
local rng = require("cacheta.rng")
local Match = require("cacheta.match")
local Director = require("cacheta.director")
local controls = require("cacheta.controls")
local host = require("cacheta.ue.host")
local View = require("cacheta.ue.view")
local safeview = require("cacheta.safeview")
local pausable = require("cacheta.pausable")
local cardview = require("cacheta.ue.cardview")
local names = require("cacheta.players")
local hud = require("cacheta.ue.hud")
local input = require("cacheta.ue.input")
local look = require("cacheta.ue.look")
local lookprobe = require("cacheta.ue.lookprobe")
local handguard = require("cacheta.ue.handguard")
local pausemenu = require("cacheta.ue.pausemenu")
local log = require("cacheta.ue.log")
local clock = require("cacheta.ue.clock")
local gamerefs = require("cacheta.ue.gamerefs")
local onlinetable = require("cacheta.ue.onlinetable")
local room = require("cacheta.ue.room")
local roomnet = require("cacheta.ue.roomnet")
local Hostside = require("cacheta.net.hostside")
local Guestside = require("cacheta.net.guestside")
local turned = require("cacheta.net.turned")
local seatmap = require("cacheta.net.seatmap")

local game = {}

local HUMAN_NAME = "Você"

local state = {
  active = false, entering = false, token = 0, director = nil, view = nil, controls = nil,
  actions = nil,      -- comprar/descartar/bater da sua vez: no diretor (offline e anfitrião) ou na rede
  release = nil,      -- devolve a mesa (host.release offline, onlinetable.release online)
  hostside = nil, guestside = nil,
}
-- Quanto o anfitrião espera o "ready" de cada um antes de começar (quem falta vira bot).
local READY_SECONDS = 20

-- Esperas no relógio único (erros vão para o log pelo agendador). Com o menu de pausa aberto,
-- a partida espera.
local PAUSE_POLL = 0.1
local after = pausable.wrap(function(seconds, fn) clock.after(seconds, fn) end, host.isPaused, PAUSE_POLL)
-- Online a partida não para com a pausa aberta (como os modos online do jogo).
local function onlineAfter(seconds, fn) clock.after(seconds, fn) end


-- Controles: criados uma vez; os handlers falam com a partida da vez (se houver).
local function ensureControls()
  if state.controls then return state.controls end
  state.controls = controls.new({
    onDraw = function(pile) if state.actions then state.actions.draw(pile) end end,
    onDiscard = function(card) if state.actions then state.actions.discard(card) end end,
    onBater = function() if state.actions then state.actions.bater() end end,
    onFocus = function(f) if state.view then state.view:focus(f) end end,
    onReorder = function(id, to) if state.view then state.view:reorder(id, to) end end,
  })
  input.install(state.controls)
  input.setBlocked(host.isPaused)
  return state.controls
end

function game.isActive() return state.active or state.entering end

-- Já na mesa (não só a caminho dela).
function game.isPlaying() return state.active end

local function directorActions(director)
  return {
    draw = function(pile) director:humanDraw(pile) end,
    discard = function(card) director:humanDiscard(card.id) end,
    bater = function() director:humanBater() end,
  }
end

local function safe(view)
  return safeview.wrap(view, function(name, err) log("erro: view." .. name .. ": " .. tostring(err)) end)
end

-- A view da mesa, com a sua mão e a fase da sua vez indo para os controles. Quando a tela de vencedor
-- termina, onEnd(vencedor no seu ponto de vista).
local function makeView(tbl, humanSeat, waitFn, token, onEnd)
  local c = state.controls
  local view = View.new(tbl, {
    humanSeat = humanSeat,
    after = waitFn,
    onHand = function(order) c:setHand(order) end,
    onTurn = function(turn) c:setTurn(turn) end,
  })
  local baseMatchOver = view.matchOver
  view.matchOver = function(v, winner, m)
    local secs = baseMatchOver(v, winner, m)
    v:later(secs, function() if state.token == token then onEnd(winner) end end)
    return secs
  end
  return view
end

-- A view na tela e os controles ligados (só para quem tem lugar).
local function takeTable(view, seated)
  local c = state.controls
  state.view = view
  input.setCandidates(function() return view:candidates() end)
  c:setActive(seated)
  input.setCursor(seated)
end

-- Rede: o "start" do anfitrião faz o convidado entrar; o resto vai para o lado da partida.
local function onNet(peer, msg)
  if type(msg) ~= "table" then return end
  if msg.t == "start" then
    local cur = room.current()
    if cur and cur.role ~= "host" and peer == cur.host and not game.isActive() then
      game.startOnline({ role = cur.role, rules = cur.rules, host = cur.host, start = msg })
    end
    return
  end
  if state.hostside then state.hostside:receive(peer, msg)
  elseif state.guestside then state.guestside:receive(peer, msg) end
end

-- Liga os controles (uma vez, quando o mod carrega).
function game.install()
  ensureControls()
  room.onGame(onNet)
end

-- opts (opcional, para testes): { botsOnly = true, lives = n, seed = n }
function game.start(opts)
  opts = opts or {}
  if game.isActive() then return false end
  local c = ensureControls()
  clock.start()
  state.entering = true
  state.token = state.token + 1
  local token = state.token
  log("partida: indo para a mesa")
  state.release = host.release
  host.enter(function(tbl)
    if state.token ~= token then return end
    state.entering, state.active = false, true
    local humanSeat = (not opts.botsOnly) and 1 or nil
    local players = {}
    for i = 1, config.PLAYERS do
      if i == humanSeat then
        players[i] = { name = HUMAN_NAME, bot = false }
      else
        players[i] = { name = names.botName(tbl.seats[i].name, i), bot = true }
      end
    end
    local cfg = setmetatable({ LIVES = opts.lives or config.LIVES }, { __index = config })
    local match = Match.new({ players = players, rand = rng.new(opts.seed or os.time()), config = cfg })
    -- quando a tela de vencedor termina, a partida acaba e volta ao menu
    local view = makeView(tbl, humanSeat, after, token, function() game.quit() end)
    hud.init(tbl)
    local okPause, errPause = pcall(pausemenu.start, host.isPaused)
    if not okPause then log("erro: pausa: " .. tostring(errPause)) end
    state.director = Director.new({ match = match, view = safe(view), after = after, humanSeat = humanSeat })
    state.actions = directorActions(state.director)
    takeTable(view, true)
    log("partida: começou (" .. (humanSeat and "você + 3 bots" or "só bots") .. ")")
    state.director:start()
  end, function(reason)
    if state.token ~= token then return end
    state.entering = false
    log("partida: não deu para chegar à mesa (" .. tostring(reason) .. ")")
  end)
  return true
end

-- Cada etapa da limpeza roda mesmo se outra falhar.
local function step(name, fn)
  local ok, err = pcall(fn)
  if not ok then log("erro: parar (" .. name .. "): " .. tostring(err)) end
end

function game.stop()
  if not state.active and not state.entering then return end
  state.token = state.token + 1
  state.active, state.entering = false, false
  local director, view, release = state.director, state.view, state.release or host.release
  state.director, state.view, state.actions, state.release = nil, nil, nil, nil
  state.hostside, state.guestside = nil, nil
  step("diretor", function() if director then director:stop() end end)
  step("view", function() if view then view:dispose() end end)
  step("controles", function() if state.controls then state.controls:setActive(false) end end)
  step("alvos", function() input.setCandidates(function() return {} end) end)
  step("guarda da mão", function() handguard.stop() end)
  step("mão", function() look.onChange(nil); look.reset() end)
  step("sonda", function() lookprobe.stop() end)
  step("cursor", function() input.setCursor(false) end)
  step("cartas", function() cardview.destroyAll() end)
  step("pose", function() host.restorePose() end)
  step("textos", function() hud.clear() end)
  step("pausa", function() pausemenu.stop() end)
  step("mesa", function() release() end)
  log("partida encerrada")
end

-- Para o console de dev: a partida em curso.
function game.debug()
  return { director = state.director, view = state.view, controls = state.controls, hostside = state.hostside, guestside = state.guestside }
end

-- Online ------------------------------------------------------------------------------------------

-- A mesa online não abriu: a partida para e o mod fica livre para a próxima mesa.
-- A sonda da mão (CachetaDev : 1): diagnóstico; um erro dela não atrapalha a partida.
local function probe(seats, mySeat)
  local ok, err = pcall(lookprobe.start, seats, mySeat)
  if not ok then log("erro: sonda da mão: " .. tostring(err)) end
end

local function failedFor(token)
  return function()
    if state.token ~= token then return end
    log("erro: partida online: a mesa não abriu")
    game.stop()
  end
end

local function startHost(cur, token)
  local hooks = { onFail = failedFor(token) }
  local entered = onlinetable.enter({ role = "host" }, function(tbl, seats)
    if state.token ~= token then return end
    local n, me = #seats, roomnet.me()
    local hostSeat
    for g, s in ipairs(seats) do if s.peer == me then hostSeat = g end end
    if not hostSeat then
      log("erro: partida online: o anfitrião não tem lugar na mesa")
      return game.stop()
    end
    local players, humans, order, seatOfPeer = {}, {}, {}, {}
    for g, s in ipairs(seats) do
      local human = s.peer ~= nil
      if human then humans[g] = true; seatOfPeer[s.peer] = g end
      players[g] = { name = human and (s.name or "?") or names.botName(s.name, g), bot = not human }
      order[g] = s.playerState.PlayerId
    end
    local match = Match.new({ players = players, rand = rng.fresh(), config = setmetatable({}, { __index = config }) })
    local map = seatmap.new(hostSeat, n)
    local view = makeView(tbl, 1, onlineAfter, token, function(winner)
      local ok, err = pcall(onlinetable.endMatch, map.toGlobal(winner))
      if not ok then log("erro: partida online: fim: " .. tostring(err)) end
      game.stop()
    end)
    hud.init(tbl)
    local hs = Hostside.new({
      send = roomnet.send, rand = rng.fresh(), after = onlineAfter,
      onLook = function(g, on) if state.token == token then handguard.want(g, on) end end,
    })
    local audience = { { seat = hostSeat, view = turned.view(safe(view), map) } }
    local waitFor = {}
    for g, s in ipairs(seats) do
      if s.peer and g ~= hostSeat then
        audience[#audience + 1] = { seat = g, view = hs:watch(s.peer, g, false) }
        waitFor[#waitFor + 1] = s.peer
        roomnet.send(s.peer, { t = "start", seat = g, n = n, order = order })
      end
    end
    if cur.rules.spectators then
      for _, peer in ipairs(onlinetable.audience()) do
        audience[#audience + 1] = { seat = nil, view = hs:watch(peer, nil, cur.rules.seeCards) }
        waitFor[#waitFor + 1] = peer
        roomnet.send(peer, { t = "start", n = n, order = order })
      end
    end
    -- quem pode falar com o anfitrião: a gente da mesa (lida agora, depois da viagem), não a lista da sala
    local talk, seen = {}, {}
    local function canTalk(peer) if peer and not seen[peer] then seen[peer] = true; talk[#talk + 1] = peer end end
    canTalk(roomnet.me())
    for _, s in ipairs(seats) do canTalk(s.peer) end
    if cur.rules.spectators then for _, peer in ipairs(onlinetable.audience()) do canTalk(peer) end end
    roomnet.allow(talk)
    local director = Director.new({
      match = match, after = onlineAfter, humanSeat = hostSeat, humans = humans, audience = audience,
      turnSeconds = cur.rules.turnSeconds,
    })
    hs:bind(director)
    state.entering, state.active = false, true
    state.director, state.hostside, state.actions = director, hs, directorActions(director)
    takeTable(view, true)
    probe(seats, hostSeat)
    local okGuard, guardErr = pcall(handguard.start, seats, hostSeat)
    if not okGuard then log("erro: guarda da mão: " .. tostring(guardErr)) end
    hooks.onSeatGone = function(g)
      if state.token ~= token then return end
      director:seatLeft(g)
      handguard.forget(g)
      for peer, sg in pairs(seatOfPeer) do if sg == g then hs:forget(peer) end end
    end
    hooks.onPeerGone = function(peer) if state.token == token then hs:forget(peer) end end
    log("partida online: " .. n .. " lugares, esperando " .. #waitFor .. " pronto(s)")
    hs:waitReady(waitFor, READY_SECONDS, function(missing)
      if state.token ~= token then return end
      for _, peer in ipairs(missing) do
        log("partida online: " .. peer .. " não ficou pronto")
        if seatOfPeer[peer] then director:seatLeft(seatOfPeer[peer]) end
        hs:forget(peer)
      end
      log("partida online: começou")
      director:start()
    end)
  end, hooks)
  if not entered then hooks.onFail() end
end

local function startGuest(cur, token)
  local msg = cur.start
  local seat = math.type(msg.seat) == "integer" and msg.seat or nil
  local gs = Guestside.new({ host = cur.host, send = roomnet.send, log = log })
  state.guestside = gs
  state.actions = {
    draw = function(pile) gs:draw(pile) end,
    discard = function(card) gs:discard(card.id) end,
    bater = function() gs:bater() end,
  }
  local hooks = { onFail = failedFor(token) }
  local entered = onlinetable.enter({ role = seat and "guest" or "spectator", mySeat = seat, order = msg.order }, function(tbl, seats)
    if state.token ~= token then return end
    local view = makeView(tbl, seat and 1 or nil, onlineAfter, token, function() game.stop() end)
    hud.init(tbl)
    state.entering, state.active = false, true
    takeTable(view, seat ~= nil)
    probe(seats, seat)
    -- o anfitrião é o servidor: com o aviso, ele segura a mão onde você quer (handguard)
    if seat then look.onChange(function(on) gs:look(on) end) end
    gs:attach(safe(view), seatmap.new(seat, math.type(msg.n) == "integer" and msg.n or #seats))
    gs:ready()
    log("partida online: na mesa (" .. (seat and ("lugar " .. seat) or "assistindo") .. ")")
  end, hooks)
  if not entered then hooks.onFail() end
end

-- cur = { role = "host"|"guest"|"spectator", rules, host = peer do anfitrião, start = msg (convidado) }
function game.startOnline(cur)
  if game.isActive() then return false end
  ensureControls()
  clock.start()
  state.entering = true
  state.token = state.token + 1
  local token = state.token
  state.release = onlinetable.release
  onlinetable.onLeave(function()
    if state.token == token then game.stop() end
  end)
  log("partida online: indo para a mesa (" .. tostring(cur.role) .. ")")
  if cur.role == "host" then startHost(cur, token) else startGuest(cur, token) end
  return true
end

-- Vigia a cada quadro: no anfitrião da Cacheta, a mesa do Truco que aparece é parada no primeiro quadro
-- e vira a partida (uma vez por mesa). O convidado espera o "start".
local lastTable = nil
function game.watchOnline()
  local function hosting()
    local c = room.current()
    return c ~= nil and c.role == "host"
  end
  onlinetable.install(hosting)
  clock.every(function()
    if not hosting() or game.isActive() then return false end
    local gs = FindFirstOf(gamerefs.online.gameState)
    -- sem mesa, a próxima pode nascer no mesmo endereço e é outra mesa
    if not (gs and gs:IsValid()) then lastTable = nil; return false end
    local a = gs:GetAddress()
    if a == lastTable then return false end
    lastTable = a
    local ok, err = pcall(game.startOnline, room.current())
    if not ok then log("erro: partida online: " .. tostring(err)) end
    return false
  end, { keep = true })
end

-- Sai da partida (fim da partida ou SAIR DA PARTIDA na pausa) e volta ao menu.
function game.quit()
  local wasAtTable = host.isAtTable()
  game.stop()
  if wasAtTable then host.leave() end
end

return game
