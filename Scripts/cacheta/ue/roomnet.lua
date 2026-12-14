--[[
  Canal entre os mods pela conexão da sala (gamerefs.net; ruling da Tarefa 6).
  - Convidado → anfitrião: PlayerController:ServerExecRPC(texto). Anfitrião → convidado:
    ClientMessage(texto, "Cacheta", 0) no controle daquele convidado. O anfitrião ouve a si mesmo sem a rede.
  - Texto = prefixo .. base64(wire). Os ganchos só põem numa fila; o relógio esvazia a fila a cada 50 ms.
  - peer = PlayerState.PlayerId em texto. Recebido de fora de allow(peers) é descartado.
  - forwardLogs(peer): o convidado manda as linhas novas do Cacheta.log como {t="log", line}; o anfitrião
    grava em Cacheta-<peer>.log só com "CachetaDev : 1" no mods.txt.
]]
local gamerefs = require("cacheta.ue.gamerefs")
local wire = require("cacheta.net.wire")
local text64 = require("cacheta.net.text64")
local clock = require("cacheta.ue.clock")
local log = require("cacheta.ue.log")
local logpath = require("cacheta.logpath")

local N = gamerefs.net
local roomnet = {}

local function defaultPaths()
  local file = logpath.fromSource(debug.getinfo(1, "S").source)
  local root = file:match("^(.*)/[^/]*$") or "."
  return { log = file, mods = root .. "/Mods/mods.txt", dir = root .. "/" }
end
roomnet.paths = defaultPaths()

local MAX_LINE = 2000

local state = {
  queue = {}, handler = nil, allowed = nil, hooked = false, running = false, ticker = nil,
  last = -math.huge, hostPeer = nil, logPeer = nil, logPos = 0, logRest = "", warned = {},
}

local function valid(o) return o ~= nil and o:IsValid() end

local function localPc()
  for _, pc in ipairs(FindAllOf("PlayerController") or {}) do
    if valid(pc) and pc:IsLocalController() then return pc end
  end
  return nil
end

function roomnet.peerOf(playerState)
  if not valid(playerState) then return nil end
  local id = playerState[N.playerId]
  if id == nil then return nil end
  return tostring(math.tointeger(id) or id)
end

function roomnet.isHost()
  local pc = localPc()
  return pc ~= nil and pc:HasAuthority() == true
end

function roomnet.me()
  local pc = localPc()
  return pc and roomnet.peerOf(pc.PlayerState) or nil
end

local function pcOf(peer)
  for _, pc in ipairs(FindAllOf("PlayerController") or {}) do
    if valid(pc) and roomnet.peerOf(pc.PlayerState) == peer then return pc end
  end
  return nil
end

-- No convidado, quem manda é sempre o anfitrião: o id dele vem do lobby e fica guardado para a mesa.
local function hostPeer()
  local gs = FindFirstOf(N.hostState.gameState)
  local peer = valid(gs) and roomnet.peerOf(gs[N.hostState.field]) or nil
  if peer then state.hostPeer = peer end
  return state.hostPeer or "host"
end

local function ours(text) return type(text) == "string" and text:sub(1, #N.prefix) == N.prefix end
local function push(peer, body) state.queue[#state.queue + 1] = { peer = peer, body = body } end

local function onToHost(ctx, textParam)
  if not state.running or not roomnet.isHost() then return end
  local text = textParam:get():ToString()
  if not ours(text) then return end
  local peer = roomnet.peerOf(valid(ctx:get()) and ctx:get().PlayerState or nil)
  if peer then push(peer, text:sub(#N.prefix + 1)) end
end

local function onToGuest(_, textParam, typeParam)
  if not state.running or roomnet.isHost() then return end
  if typeParam:get():ToString() ~= N.channel then return end
  local text = textParam:get():ToString()
  if ours(text) then push(hostPeer(), text:sub(#N.prefix + 1)) end
end

local function devMode()
  local f = io.open(roomnet.paths.mods, "r")
  if not f then return false end
  local s = f:read("a"); f:close()
  return s:find("CachetaDev%s*:%s*1") ~= nil
end

-- "CachetaDev : 1" no mods.txt deste PC.
function roomnet.devMode() return devMode() end

local function writeGuestLog(peer, line)
  if not (roomnet.isHost() and type(line) == "string" and devMode()) then return end
  local f = io.open(roomnet.paths.dir .. "Cacheta-" .. peer:gsub("[^%w%-]", "_") .. ".log", "a")
  if f then f:write(line, "\n"); f:close() end
end

local function deliver(item)
  if state.allowed and not state.allowed[item.peer] then
    if not state.warned[item.peer] then
      state.warned[item.peer] = true
      log("net: fora da sala: " .. item.peer .. " (descartado)")
    end
    return
  end
  local bytes = text64.decode(item.body)
  local msg, err
  if bytes then msg, err = wire.decode(bytes) end
  if msg == nil then
    log("net: pacote ruim de " .. item.peer .. " (" .. tostring(err or "texto") .. ")")
    return
  end
  if type(msg) == "table" and msg.t == "log" then writeGuestLog(item.peer, msg.line); return end
  if state.handler then
    local ok, e = pcall(state.handler, item.peer, msg)
    if not ok then log("erro: net: " .. tostring(e)) end
  end
end

-- Linhas completas novas do Cacheta.log, a partir de onde parou.
local function newLogLines()
  local f = io.open(roomnet.paths.log, "rb")
  if not f then return {} end
  local size = f:seek("end")
  if size < state.logPos then state.logPos, state.logRest = 0, "" end
  f:seek("set", state.logPos)
  local chunk = f:read("a") or ""
  f:close()
  state.logPos = state.logPos + #chunk
  local text = state.logRest .. chunk
  local lines = {}
  local last = 1
  for line, stop in text:gmatch("([^\n]*)\n()") do
    lines[#lines + 1] = line:gsub("\r$", ""):sub(1, MAX_LINE)
    last = stop
  end
  state.logRest = text:sub(last)
  return lines
end

local function tick(now)
  if not state.running then return true end
  if now - state.last < N.pollSeconds - 1e-9 then return end
  state.last = now
  if state.logPeer then
    for _, line in ipairs(newLogLines()) do roomnet.send(state.logPeer, { t = "log", line = line }) end
  end
  local q = state.queue
  state.queue = {}
  for _, item in ipairs(q) do deliver(item) end
end

function roomnet.start()
  if not state.hooked then
    state.hooked = true
    for path, fn in pairs({ [N.hookToHost] = onToHost, [N.hookToGuest] = onToGuest }) do
      local ok, err = pcall(RegisterHook, path, fn)
      if not ok then log("erro: net: gancho " .. path .. ": " .. tostring(err)) end
    end
  end
  if not state.running then
    state.running = true
    state.ticker = clock.every(tick, { keep = true })
  end
end

function roomnet.stop()
  state.running = false
  if state.ticker then clock.cancel(state.ticker); state.ticker = nil end
  state.queue = {}
end

function roomnet.onMessage(fn) state.handler = fn end

function roomnet.allow(peers)
  if peers == nil then state.allowed = nil; return end
  state.allowed = {}
  for _, p in ipairs(peers) do state.allowed[tostring(p)] = true end
end

function roomnet.send(peer, msg)
  local ok, bytes = pcall(wire.encode, msg)
  if not ok then
    log("erro: net: mensagem não codifica: " .. tostring(bytes))
    return false
  end
  local body = text64.encode(bytes)
  if roomnet.isHost() then
    if peer == roomnet.me() then push(peer, body); return true end
    local pc = pcOf(peer)
    if not pc then return false end
    pc:ClientMessage(N.prefix .. body, FName(N.channel), 0)
    return true
  end
  local pc = localPc()
  if not pc then return false end
  pc:ServerExecRPC(N.prefix .. body)
  return true
end

function roomnet.forwardLogs(peer)
  state.logPeer = peer
  state.logRest = ""
  if not peer then return end
  local f = io.open(roomnet.paths.log, "rb")
  state.logPos = f and f:seek("end") or 0
  if f then f:close() end
end

return roomnet
