--[[
  A Cacheta na sala (Tarefa 7). A sala por baixo é a do Truco (gamerefs.room.carrierMode); o mod mexe nas
  linhas dos VMs da tela da sala (gamerefs.room.picker), guarda o valor original de cada campo que muda e
  devolve tudo ao trocar de modo ou sair da sala.
  - Anfitrião (sala local, com autoridade): o espaço do Dominó vira a Cacheta; escolhida, o painel mostra as
    configurações da Cacheta, as regras seguem os valores do jogo, quem não tem o mod é marcado e segura o
    COMEÇAR; quem disse hello na mesma versão recebe welcome e as mudanças de regras.
  - Quem fala primeiro é o anfitrião: diz hello (a cada HELLO_AGAIN s) a quem ainda não disse. O convidado só
    responde: numa sala do servidor oficial, sem o mod do outro lado, ele não manda nada (revisão final).
  - Convidado: responde o hello do anfitrião; com welcome, mostra o painel da Cacheta só para ver; com
    welcome.echo (anfitrião em modo dev), manda as linhas novas do log (roomnet.forwardLogs).
  - room.current() vale da escolha até a volta ao menu e sobrevive à viagem para a mesa.
  - room.expect(true) (ue/roomform: bar criado com a Cacheta no formulário): o anfitrião chega com ela escolhida.
  - O roomnet tem um tratador só: hello/welcome/rules ficam aqui; o resto vai para room.onGame(fn).
]]
local gamerefs = require("cacheta.ue.gamerefs")
local texts = require("cacheta.texts")
local handshake = require("cacheta.net.handshake")
local roomrules = require("cacheta.roomrules")
local roomnet = require("cacheta.ue.roomnet")
local clock = require("cacheta.ue.clock")
local log = require("cacheta.ue.log")
local rive = require("cacheta.ue.rive")

local R = gamerefs.room
local P = R.picker
local PERIOD = 0.1
local HELLO_AGAIN = 5
local SWITCH_GRACE = 2
local NATIVE_PLAYERS_MAX = 4

local room = {}

local function fresh()
  return {
    current = nil, chosen = false, roster = handshake.Roster.new(), welcomed = {},
    saved = {}, savedOrder = {}, clicks = {}, photoSet = false, switchUntil = -math.huge,
    helloHost = nil, greetedAt = {}, declined = false, inRoom = false,
  }
end
local state = fresh()
local listeners, gameHandler, installed, lastTick = {}, nil, false, -math.huge
-- O bar foi criado com a Cacheta no formulário (ue/roomform): o anfitrião chega à sala com ela escolhida.
local expected = false

local function valid(o) return o ~= nil and o:IsValid() end
local function found(name) local o = FindFirstOf(name); return valid(o) and o or nil end
local function notify() for _, fn in ipairs(listeners) do pcall(fn, state.current) end end

local function rootVm(scr, root)
  local ok, v = pcall(function() return scr[root] end)
  return ok and valid(v) and v or nil
end

-- Escreve um campo da tela guardando o original (uma vez por campo) para devolver depois.
local function put(scr, root, path, kind, value)
  local vm = rootVm(scr, root)
  if not vm then return end
  local key = root .. "." .. path
  if kind ~= "image" then
    local cur = rive.get(vm, path, kind)
    if cur == value then return end
    if state.saved[key] == nil then
      state.saved[key] = { root = root, path = path, kind = kind, value = cur }
      state.savedOrder[#state.savedOrder + 1] = key
    end
  end
  rive.set(vm, path, kind, value)
end

-- Devolve um campo ao original e esquece.
local function unput(scr, root, path)
  local key = root .. "." .. path
  local s = state.saved[key]
  if not s then return end
  local vm = rootVm(scr, root)
  if vm and s.value ~= nil then rive.set(vm, s.path, s.kind, s.value) end
  state.saved[key] = nil
  for i, k in ipairs(state.savedOrder) do if k == key then table.remove(state.savedOrder, i); break end end
end

local function restoreAll(scr)
  if scr then
    for i = #state.savedOrder, 1, -1 do
      local s = state.saved[state.savedOrder[i]]
      local vm = rootVm(scr, s.root)
      if vm and s.value ~= nil then rive.set(vm, s.path, s.kind, s.value) end
    end
  end
  state.saved, state.savedOrder, state.photoSet = {}, {}, false
end

local function send(peer, msg)
  if not roomnet.send(peer, msg) then log("erro: sala: não foi para " .. tostring(peer) .. " (" .. tostring(msg.t) .. ")") end
end

local function selectedMode(gs)
  local ok, m = pcall(function() return gs.SelectedGameModeTag.TagName:ToString() end)
  return ok and m or nil
end

local function isBot(ps)
  local ok, b = pcall(function() return ps[gamerefs.online.bot] end)
  return ok and b == true
end

-- Quem está na sala: peers (sem eu e sem os bots do jogo, que não rodam mod), PlayerState por peer e peer
-- por nome.
local function roomPeople(gs)
  local me = roomnet.me()
  local peers, byPeer, byName = {}, {}, {}
  pcall(function()
    gs.PlayerArray:ForEach(function(_, e)
      local ps = e:get()
      local peer = not isBot(ps) and roomnet.peerOf(ps) or nil
      if peer then
        byPeer[peer] = ps
        local okName, nm = pcall(function() return ps:GetPlayerName():ToString() end)
        if okName and nm then byName[nm] = peer end
        if peer ~= me then peers[#peers + 1] = peer end
      end
    end)
  end)
  return peers, byPeer, byName, me
end

local function seated(gs, peer)
  local yes = false
  pcall(function()
    gs.TrucoLobbySlots:ForEach(function(_, e)
      if roomnet.peerOf(e:get().PlayerState) == peer then yes = true end
    end)
  end)
  return yes
end

local function path(obj, dotted)
  local v = obj
  for part in dotted:gmatch("[^%.]+") do
    if v == nil then return nil end
    local ok, x = pcall(function() return v[part] end)
    if ok then v = x else v = nil end -- (ok and x or nil) perderia o false
  end
  return v
end

local function readRules(scr)
  local V = R.values
  local sub = found(V.subsystem)
  local cfg = sub and path(sub, V.config)
  local native = {}
  if cfg then
    native.players = path(cfg, V.players)
    native.turnSeconds = path(cfg, V.turnSeconds)
    native.spectators = path(cfg, V.spectators)
  end
  local rules = rootVm(scr, P.vm)
  if rules then native.seeCards = rive.get(rules, P.rows[R.settings.seeCards] .. "." .. P.toggle, "bool") end
  return roomrules.normalize(native), native.players
end

local function sameRules(a, b)
  if a == nil or b == nil then return a == b end
  for k, v in pairs(a) do if b[k] ~= v then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

local function modePhoto(scr)
  local tex
  pcall(function()
    scr.ModePhotos:ForEach(function(_, v) local x = v:get(); if not tex and valid(x) then tex = x end end)
  end)
  return tex
end

-- O espaço do Dominó como o cartão da Cacheta.
local function showTile(scr, current)
  local T = P.slot .. "."
  local F = P.fields
  put(scr, P.vm, P.hiddenFlag, "num", 0)
  put(scr, P.vm, T .. F.name, "str", texts.modeTitle())
  put(scr, P.vm, T .. F.line, "str", texts.modeLine())
  put(scr, P.vm, T .. F.art, "num", 1)
  put(scr, P.vm, T .. F.state, "enum", current and P.states.current or P.states.idle)
  if not state.photoSet then
    local tex = modePhoto(scr)
    if tex then put(scr, P.vm, T .. F.photo, "image", tex) end
    state.photoSet = true
  end
end

-- O painel e o cartão da sala com as configurações da Cacheta.
local function applyPanel(scr, rules)
  showTile(scr, true)
  put(scr, P.vm, P.carrierTile .. "." .. P.fields.state, "enum", P.states.idle)
  local S = P.summary
  for _, id in ipairs(R.hiddenSettings) do
    if P.rows[id] then put(scr, P.vm, P.rows[id] .. "." .. P.hidden, "num", 1) end
    if S.rows[id] then put(scr, S.vm, S.rows[id] .. "." .. P.hidden, "num", 1) end
  end
  for key, id in pairs(R.settings) do
    local label = texts.roomSetting(key)
    if P.rows[id] then put(scr, P.vm, P.rows[id] .. "." .. P.label, "str", label) end
    if S.rows[id] then put(scr, S.vm, S.rows[id] .. "." .. P.label, "str", label) end
  end
  put(scr, P.vm, P.tip, "str", texts.roomTip())
  local variant = R.settings.variant
  put(scr, P.vm, P.rows[variant] .. "." .. P.value, "str", texts.variantOriginal())
  if S.rows[variant] then put(scr, S.vm, S.rows[variant] .. ".Value", "str", texts.variantOriginal()) end
  put(scr, S.vm, S.title, "str", texts.modeTitle())
  put(scr, S.vm, S.detail, "str", texts.playersDetail(rules.players))
end

local function welcomeReady(peers)
  for _, peer in ipairs(peers) do
    if not state.welcomed[peer] and state.roster:status(peer) == "ok" then
      send(peer, handshake.welcome(state.current.rules, roomnet.devMode()))
      state.welcomed[peer] = true
    end
  end
end

local function sendToWelcomed(msg)
  for peer in pairs(state.welcomed) do send(peer, msg) end
end

local function choose(scr, gs, me, now)
  if selectedMode(gs) ~= R.carrierMode then
    local gm = found("CapoteLobbyGameMode")
    if gm then pcall(function() gm:ApplyHostGameModeSelection({ TagName = FName(R.carrierMode) }) end) end
    state.switchUntil = now + SWITCH_GRACE
  end
  state.chosen = true
  state.current = { rules = (readRules(scr)), role = "host", host = me, peers = {} }
  log("sala: Cacheta escolhida")
  notify()
end

local function unchoose(scr)
  state.chosen = false
  sendToWelcomed({ t = "rules", rules = false })
  state.welcomed = {}
  restoreAll(scr)
  state.current = nil
  log("sala: Cacheta desfeita")
  notify()
end

-- Marca quem não tem o mod (ou tem outra versão) na lista e segura o COMEÇAR enquanto houver alguém assim.
local function holdStart(scr, gs, peers, byPeer, byName)
  local blockers = state.roster:blockers(peers)
  local blocked = {}
  for _, peer in ipairs(blockers) do blocked[peer] = true end
  local L = R.roster
  for i = 0, L.count - 1 do
    local slot = L.list .. "." .. L.slot .. i
    local vm = rootVm(scr, L.vm)
    local nm = vm and rive.get(vm, slot .. "." .. L.name, "str")
    local peer = nm and byName[nm]
    local statusPath = slot .. "." .. L.status
    if peer and blocked[peer] then
      local mark = state.roster:status(peer) == "version" and texts.otherVersion() or texts.noMod()
      put(scr, L.vm, statusPath, "str", mark)
    else
      unput(scr, L.vm, statusPath)
    end
  end
  for _, peer in ipairs(blockers) do
    local ps = byPeer[peer]
    if ps then
      pcall(function()
        if gs[R.start.isReady](gs, ps) then gs[R.start.setReady](gs, ps, false, {}) end
      end)
    end
  end
  if #blockers > 0 then put(scr, R.start.vm, R.start.status, "str", texts.needMod())
  else unput(scr, R.start.vm, R.start.status) end
end

-- 6 lugares não existe na Cacheta: volta para 4 pelo seletor do jogo.
local function keepPlayers(scr, nativePlayers)
  if type(nativePlayers) == "number" and nativePlayers > NATIVE_PLAYERS_MAX then
    local rules = rootVm(scr, P.vm)
    local sel = P.rows[R.settings.players] .. "." .. P.prev
    local n = rules and rive.get(rules, sel, "num") or 0
    if rules then rive.set(rules, sel, "num", n + 1) end
  end
end

local function readClicks(scr)
  local vm = rootVm(scr, P.vm)
  if not vm then return nil end
  local clicked
  local all = { P.slot }
  for _, k in ipairs(P.tiles) do all[#all + 1] = k end
  for _, k in ipairs(all) do
    local n = rive.get(vm, k .. "." .. P.fields.clicks, "num")
    if n ~= nil then
      if state.clicks[k] ~= nil and n ~= state.clicks[k] and not clicked then clicked = k end
      state.clicks[k] = n
    end
  end
  return clicked
end

local function hostTick(scr, gs, now)
  local peers, byPeer, byName, me = roomPeople(gs)
  local everyone = { me }
  for _, p in ipairs(peers) do everyone[#everyone + 1] = p end
  roomnet.allow(everyone)
  local here = {}
  for _, p in ipairs(peers) do here[p] = true end
  for peer in pairs(state.roster.heardFrom) do
    if not here[peer] then state.roster:forget(peer); state.welcomed[peer] = nil end
  end
  -- o anfitrião fala primeiro: hello a quem ainda não disse hello
  for _, p in ipairs(peers) do
    if state.roster:status(p) == "missing" and now - (state.greetedAt[p] or -math.huge) >= HELLO_AGAIN then
      send(p, handshake.hello())
      state.greetedAt[p] = now
    end
  end

  local clicked = readClicks(scr)
  local mode = selectedMode(gs)
  if (clicked == P.slot or expected) and not state.chosen then
    expected = false
    choose(scr, gs, me, now)
  elseif state.chosen and ((clicked and clicked ~= P.slot) or (mode ~= R.carrierMode and now > state.switchUntil)) then
    unchoose(scr)
  end

  if not state.chosen then
    showTile(scr, false)
    return
  end
  local rules, nativePlayers = readRules(scr)
  keepPlayers(scr, nativePlayers)
  if not sameRules(rules, state.current.rules) then
    state.current.rules = rules
    sendToWelcomed({ t = "rules", rules = rules })
    notify()
  end
  state.current.peers = peers
  applyPanel(scr, rules)
  holdStart(scr, gs, peers, byPeer, byName)
  welcomeReady(peers)
end

local function guestTick(scr, gs, now)
  roomnet.allow(nil)
  if state.current then
    state.current.role = seated(gs, roomnet.me()) and "guest" or "spectator"
    applyPanel(scr, state.current.rules)
  end
end

local function leaveRoom(scr)
  local had = state.current ~= nil
  restoreAll(scr)
  local keep = state.clicks
  roomnet.forwardLogs(nil)
  state = fresh()
  state.clicks = keep
  if had then log("sala: fora da sala"); notify() end
end

local function tick(now)
  if now - lastTick < PERIOD - 1e-6 then return end
  lastTick = now
  local scr = found("CapoteRiveRoom")
  if found("CapoteRiveFrontend") then
    if state.inRoom or state.current or #state.savedOrder > 0 then leaveRoom(scr) end
    return
  end
  local gs = found("CapoteLobbyGameState")
  if not (gs and scr) then return end -- mesa ou viagem: a escolha continua
  state.inRoom = true
  local ok, err = pcall(roomnet.isHost() and hostTick or guestTick, scr, gs, now)
  if not ok then log("erro: sala: " .. tostring(err)) end
end

local function onMessage(peer, msg)
  local t = type(msg) == "table" and msg.t or nil
  if t == "hello" then
    if roomnet.isHost() then
      state.roster:heard(peer, msg)
    elseif state.inRoom then
      state.helloHost = peer
      send(peer, handshake.hello())
    end
  elseif t == "welcome" then
    if not roomnet.isHost() and peer == state.helloHost then
      if handshake.judge(msg) == "ok" and msg.cacheta then
        state.current = { rules = msg.rules, role = "guest", host = peer, peers = {} }
        state.declined = false
        if msg.echo == true then roomnet.forwardLogs(peer) end
        notify()
      end
    end
  elseif t == "rules" then
    if not roomnet.isHost() and peer == state.helloHost then
      if msg.rules == false then
        state.current = nil
        state.declined = true
        restoreAll(found("CapoteRiveRoom"))
        notify()
      elseif type(msg.rules) == "table" and state.current then
        state.current.rules = msg.rules
        notify()
      end
    end
  elseif gameHandler then
    gameHandler(peer, msg)
  end
end

function room.install()
  if installed then return end
  installed = true
  roomnet.start()
  roomnet.onMessage(onMessage)
  clock.every(function(now) tick(now) end, { keep = true })
end

function room.current() return state.current end
function room.expect(on) expected = on == true end
function room.onChange(fn) listeners[#listeners + 1] = fn end
function room.onGame(fn) gameHandler = fn end

return room
