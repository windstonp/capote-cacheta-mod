--[[
  A mesa da Cacheta numa partida do Truco de uma sala (Tarefa 8; spike-fase3 Q6).
  - No anfitrião o Truco fica parado: os três flags do game mode são desligados na INSTÂNCIA, no primeiro
    quadro em que ela existe (onlinetable.install vigia a cada quadro; enter também para).
  - Os lugares: no anfitrião, pelo game mode (GetControllerForSeat); no convidado e em quem assiste, pelos
    PlayerState do GameState, na ordem de PlayerIds que o anfitrião mandou (opts.order) ou pelo SeatIndex.
  - enter({ role = "host"|"guest"|"spectator", mySeat, order }, onReady(tbl, seats), hooks)
      seats[g] = { seat = g, playerState, pawn, peer|nil, name, bot }  (g = ordem da vez na mesa nativa)
      hooks = { onSeatGone = fun(g), onPeerGone = fun(peer) }, conferidos a cada gamerefs.online.pollSeconds.
  - onLeave(fn): fn uma vez quando a mesa vai embora (troca de mapa ou o estado do Truco some).
]]
local gamerefs = require("cacheta.ue.gamerefs")
local tablegeom = require("cacheta.ue.tablegeom")
local seatmap = require("cacheta.net.seatmap")
local roomnet = require("cacheta.ue.roomnet")
local host = require("cacheta.ue.host")
local localpc = require("cacheta.ue.localpc")
local clock = require("cacheta.ue.clock")
local log = require("cacheta.ue.log")

local O = gamerefs.online
local TIMEOUT = 60

local onlinetable = {}

local state = { active = false }
local leaveFn, hooked, installed = nil, false, false

local function valid(o) return o ~= nil and o:IsValid() end
local function found(name) local o = FindFirstOf(name); return valid(o) and o or nil end
local function addr(o) local ok, a = pcall(function() return o:GetAddress() end); return ok and a or o end

local function localPc() return localpc.get() end

local function isBot(ps)
  local ok, b = pcall(function() return ps[O.bot] end)
  if ok and b == true then return true end
  local id = ps.PlayerId
  return type(id) == "number" and id < 0
end

-- Para o Truco da instância. Pelos próprios flags, não pelo endereço: o game mode da partida seguinte pode
-- nascer no endereço do anterior.
local function freeze(gm)
  local done = true
  for k, v in pairs(O.freeze.flags) do if gm[k] ~= v then done = false end end
  if done then return end
  for k, v in pairs(O.freeze.flags) do gm[k] = v end
  local gs = found(O.gameState)
  local phase = gs and gs[O.freeze.phase]
  if phase ~= nil and phase ~= O.freeze.idlePhase then
    log("erro: mesa online: o Truco já começou (fase " .. tostring(phase) .. ")")
  else
    log("mesa online: Truco parado")
  end
end

local function players()
  local gs = found(O.gameState)
  local list = {}
  if gs then
    pcall(function() gs.PlayerArray:ForEach(function(_, e) list[#list + 1] = e:get() end) end)
  end
  return list
end

local function pawnOf(ps)
  local ok, p = pcall(function() return ps[O.playerPawn] end)
  return ok and valid(p) and p or nil
end

local function seatOf(g, ps, pawn)
  local bot = isBot(ps)
  local okName, name = pcall(function() return ps:GetPlayerName():ToString() end)
  return {
    seat = g, playerState = ps, pawn = pawn, bot = bot,
    peer = (not bot) and roomnet.peerOf(ps) or nil,
    name = okName and name or nil,
  }
end

-- Os lugares, ou nil se a mesa ainda não está completa.
local function findSeats(opts)
  local seats = {}
  if opts.role == "host" then
    local gm = found(O.gameMode)
    if not gm then return nil end
    for i = 0, gm:GetSeatCount() - 1 do
      local ctl = gm[O.seatController](gm, i)
      if not (valid(ctl) and valid(ctl.Pawn) and valid(ctl.PlayerState)) then return nil end
      seats[i + 1] = seatOf(i + 1, ctl.PlayerState, ctl.Pawn)
    end
    return #seats > 0 and seats or nil
  end
  local all = players()
  if opts.order then
    for g, id in ipairs(opts.order) do
      for _, ps in ipairs(all) do
        local pawn = valid(ps) and ps.PlayerId == id and pawnOf(ps)
        if pawn then seats[g] = seatOf(g, ps, pawn) end
      end
      if not seats[g] then return nil end
    end
    return seats
  end
  for _, ps in ipairs(all) do
    local pawn = valid(ps) and pawnOf(ps)
    if pawn then seats[ps[O.playerSeat] + 1] = seatOf(ps[O.playerSeat] + 1, ps, pawn) end
  end
  local n = 0
  for g in pairs(seats) do n = math.max(n, g) end
  if n < 2 or #seats ~= n then return nil end
  return seats
end

-- Quem está na sala sem lugar (gente, não bot): quem assiste.
local function audienceOf(seats)
  local seated = {}
  for _, s in ipairs(seats) do seated[addr(s.playerState)] = true end
  local out = {}
  for _, ps in ipairs(players()) do
    if valid(ps) and not seated[addr(ps)] and not isBot(ps) then out[#out + 1] = { peer = roomnet.peerOf(ps), ps = ps } end
  end
  return out
end

-- A vista: o próprio personagem (girado para o centro) ou, para quem assiste, uma câmera acima da mesa.
local function takeView(tbl, me, camRot)
  local pc = localPc()
  if not pc then log("erro: mesa online: sem o controle local"); return end
  if me then
    pc:SetViewTargetWithBlend(me.pawn, 0, 0, 0, false)
    pc:SetControlRotation(camRot)
    return
  end
  local ok, err = pcall(function()
    local cls = StaticFindObject("/Script/Engine.CameraActor")
    local xf = tbl.cameraXf()
    local cam = found(O.gameState):GetWorld():SpawnActor(cls, xf.loc, xf.rot)
    state.camera = cam
    pc:SetViewTargetWithBlend(cam, 0, 0, 0, false)
  end)
  if not ok then log("erro: mesa online: câmera de quem assiste: " .. tostring(err)) end
end

local function leave()
  if not state.active then return end
  state.active = false
  log("mesa online: a mesa foi embora")
  if leaveFn then
    local ok, err = pcall(leaveFn)
    if not ok then log("erro: mesa online: saída: " .. tostring(err)) end
  end
end

local function installHooks()
  if hooked then return end
  hooked = true
  RegisterLoadMapPreHook(function() leave() end)
end

local function watch(now)
  if now < state.nextCheck then return end
  state.nextCheck = now + O.pollSeconds
  if not found(O.gameState) then return leave() end
  for _, s in ipairs(state.seats) do
    if not state.gone[s.seat] and not valid(s.playerState) then
      state.gone[s.seat] = true
      log("mesa online: o lugar " .. s.seat .. " ficou vazio")
      if state.hooks.onSeatGone then state.hooks.onSeatGone(s.seat) end
    end
  end
  for _, w in ipairs(state.audience) do
    if not state.goneWatchers[w.peer] and not valid(w.ps) then
      state.goneWatchers[w.peer] = true
      if state.hooks.onPeerGone then state.hooks.onPeerGone(w.peer) end
    end
  end
  pcall(host.hideTruco)
end

-- O seu lugar: o dado, ou (no anfitrião) o do seu PlayerState; quem assiste não tem.
local function mySeatIn(opts, seats)
  if opts.mySeat or opts.role == "spectator" then return opts.mySeat end
  local me = roomnet.me()
  for g, s in ipairs(seats) do if s.peer ~= nil and s.peer == me then return g end end
  return nil
end

local function ready(opts, seats)
  local n = #seats
  local mine = mySeatIn(opts, seats)
  if not mine and opts.role ~= "spectator" then log("erro: mesa online: o seu lugar não foi achado") end
  opts = { role = opts.role, mySeat = mine, order = opts.order }
  local map = seatmap.new(opts.mySeat, n)
  local pawns = {}
  for l = 1, n do pawns[l] = seats[map.toGlobal(l)].pawn end
  host.hideTruco()
  host.trucoKeysOff()
  state.keysOff = true
  local tbl, camRot = tablegeom.build(found(O.deck) or found(O.gameMode).TrucoDeck, pawns, { spectator = opts.mySeat == nil })
  host.takeCardsPose(tbl)
  takeView(tbl, opts.mySeat and seats[opts.mySeat] or nil, camRot)
  state.seats, state.audience = seats, audienceOf(seats)
  log("mesa online: pronta (" .. n .. " lugares, " .. opts.role .. ")")
  return tbl
end

-- A mesa não abriu: quem pediu fica sabendo (hooks.onFail), uma vez.
local function fail(hooks)
  state.active = false
  if hooks and hooks.onFail then
    local ok, err = pcall(hooks.onFail)
    if not ok then log("erro: mesa online: onFail: " .. tostring(err)) end
  end
end

local function poll(now, opts, onReady, deadline)
  if not state.active or state.opts ~= opts then return true end
  if state.seats then
    watch(now)
    return not state.active
  end
  if opts.role == "host" then
    local gm = found(O.gameMode)
    if gm then freeze(gm) end
  end
  local seats = findSeats(opts)
  if not seats or not (found(O.deck) or opts.role == "host") then
    if now > deadline then
      log("erro: mesa online: a mesa não ficou pronta em " .. TIMEOUT .. " s")
      fail(state.hooks)
      return true
    end
    return false
  end
  local tbl = ready(opts, seats)
  state.nextCheck = now + O.pollSeconds
  local ok, err = pcall(onReady, tbl, seats)
  if not ok then
    log("erro: mesa online: onReady: " .. tostring(err))
    fail(state.hooks)
    return true
  end
  return false
end

function onlinetable.enter(opts, onReady, hooks)
  if state.active then return false end
  installHooks()
  state.active, state.opts, state.seats = true, opts, nil
  state.hooks, state.gone, state.goneWatchers, state.audience = hooks or {}, {}, {}, {}
  if opts.role == "host" then
    local gm = found(O.gameMode)
    if gm then freeze(gm) end
  end
  local deadline
  clock.every(function(now)
    deadline = deadline or now + TIMEOUT
    local ok, res = pcall(poll, now, opts, onReady, deadline)
    if ok then return res end
    log("erro: mesa online: " .. tostring(res))
    -- montando a mesa, um erro é a mesa que não abriu; já na mesa, a vigia segue
    if state.active and state.opts == opts and not state.seats then fail(state.hooks); return true end
    return false
  end)
  return true
end

-- Fim da partida (anfitrião): a tela oficial do jogo, com VOLTAR À SALA, para o time do lugar g.
function onlinetable.endMatch(g)
  local gm = found(O.gameMode)
  if not gm then return false end
  local team
  gm.SeatStates:ForEach(function(_, e)
    local st = e:get()
    if st.SeatIndex == g - 1 then team = st.TeamIndex end
  end)
  if team == nil then
    log("erro: mesa online: sem o time do lugar " .. tostring(g))
    return false
  end
  gm[O.freeze.endMatch](gm, team)
  log("mesa online: fim da partida (time " .. team .. ")")
  return true
end

-- Os peers de quem assiste (gente na sala sem lugar), na hora em que a mesa ficou pronta.
function onlinetable.audience()
  local out = {}
  for _, w in ipairs(state.audience or {}) do out[#out + 1] = w.peer end
  return out
end

-- Vigia, a cada quadro, uma mesa do Truco nova para parar (enquanto shouldFreeze() for verdadeiro).
function onlinetable.install(shouldFreeze)
  if installed then return end
  installed = true
  clock.every(function()
    if shouldFreeze() then
      local gm = found(O.gameMode)
      if gm then freeze(gm) end
    end
    return false
  end, { keep = true })
end

function onlinetable.onLeave(fn) leaveFn = fn; installHooks() end

-- Devolve as teclas do Truco e a vista. Pode ser chamado mais de uma vez.
function onlinetable.release()
  state.active, state.opts, state.seats = false, nil, nil
  if state.keysOff then
    state.keysOff = false
    local ok, err = pcall(host.trucoKeysBack)
    if not ok then log("erro: mesa online: teclas: " .. tostring(err)) end
  end
  if valid(state.camera) then pcall(function() state.camera:K2_DestroyActor() end) end
  state.camera = nil
end

return onlinetable
