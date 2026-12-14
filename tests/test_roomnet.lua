local t = require("t"); local fakeue = require("fakeue")
local wire = require("cacheta.net.wire"); local text64 = require("cacheta.net.text64")
local gamerefs = require("cacheta.ue.gamerefs")

local P = gamerefs.net.prefix
local function asText(msg) return P .. text64.encode(wire.encode(msg)) end
local function unText(text) return wire.decode(text64.decode(text:sub(#P + 1))) end

-- Mundo com a sala: o anfitrião (id 1) e convidados; `me` diz quem é este PC.
local function world(opts)
  local ue = fakeue.new()
  fakeue.room(ue, opts)
  local roomnet = require("cacheta.ue.roomnet")
  local tmp = (os.getenv("TEMP") or ".") .. "/cacheta_roomnet_" .. tostring(os.time()) .. "_" .. tostring(math.random(1e6))
  roomnet.paths = { log = tmp .. "_Cacheta.log", mods = tmp .. "_mods.txt", dir = tmp .. "_" }
  return ue, roomnet
end
local function collect(roomnet)
  local got = {}
  roomnet.onMessage(function(peer, m) got[#got + 1] = { peer, m.t } end)
  return got
end
local function write(path, text) local f = assert(io.open(path, "a")); f:write(text); f:close() end
local function read(path) local f = io.open(path, "r"); if not f then return nil end local s = f:read("a"); f:close(); return s end

t.test("the_host_sends_to_a_guest_by_client_message_on_the_cacheta_channel", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7 } }); roomnet.start()
  t.ok(roomnet.send("7", { t = "hello" }))
  local s = ue.net.sent[1]
  t.eq(s.fn, "ClientMessage"); t.eq(s.to, "7"); t.eq(s.type, gamerefs.net.channel)
  t.eq(unText(s.text), { t = "hello" })
end)

t.test("a_guest_sends_to_the_host_by_server_exec_rpc", function()
  local ue, roomnet = world({ host = false, me = 7, hostId = 1 }); roomnet.start()
  t.ok(roomnet.send("1", { t = "hello" }))
  local s = ue.net.sent[1]
  t.eq(s.fn, "ServerExecRPC"); t.eq(unText(s.text), { t = "hello" })
end)

t.test("the_clock_delivers_every_waiting_message_in_order", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7, 8 } }); local got = collect(roomnet); roomnet.start()
  ue.net.fromGuest(7, asText({ t = "a" })); ue.net.fromGuest(8, asText({ t = "b" }))
  t.eq(got, {})
  fakeue.advance(ue, 0.05); t.eq(got, { { "7", "a" }, { "8", "b" } })
end)

t.test("a_guest_hears_the_host_on_the_cacheta_channel_only", function()
  local ue, roomnet = world({ host = false, me = 7, hostId = 1 }); local got = collect(roomnet); roomnet.start()
  ue.net.fromHost(asText({ t = "welcome" }), "Cacheta"); ue.net.fromHost(asText({ t = "x" }), "Event")
  fakeue.advance(ue, 0.05); t.eq(got, { { "1", "welcome" } })
end)

t.test("bad_messages_are_dropped_and_logged", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7 } }); local got = collect(roomnet); roomnet.start()
  ue.net.fromGuest(7, P .. "@@@@"); ue.net.fromGuest(7, P .. text64.encode("lixo"))
  fakeue.advance(ue, 0.05)
  t.eq(#got, 0); t.ok(ue.logHas("net: pacote ruim"))
end)

t.test("text_without_the_prefix_is_not_ours", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7 } }); local got = collect(roomnet); roomnet.start()
  ue.net.fromGuest(7, "say oi"); fakeue.advance(ue, 0.05)
  t.eq(#got, 0); t.eq(ue.logHas("net: pacote ruim"), false)
end)

t.test("messages_are_taken_only_from_allowed_peers", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7, 9 } }); local got = collect(roomnet)
  roomnet.allow({ "7" }); roomnet.start()
  ue.net.fromGuest(7, asText({ t = "a" })); ue.net.fromGuest(9, asText({ t = "b" }))
  fakeue.advance(ue, 0.05); t.eq(got, { { "7", "a" } })
end)

t.test("the_host_hears_itself_without_the_network", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7 } }); local got = collect(roomnet); roomnet.start()
  t.ok(roomnet.send("1", { t = "x" })); t.eq(#ue.net.sent, 0)
  fakeue.advance(ue, 0.05); t.eq(got, { { "1", "x" } })
end)

t.test("each_side_reads_only_its_incoming_hook", function()
  local ue, roomnet = world({ host = false, me = 7, hostId = 1 }); local got = collect(roomnet); roomnet.start()
  ue.net.fromGuest(7, asText({ t = "eco" })) -- o gancho do RPC de saída dispara no próprio convidado
  fakeue.advance(ue, 0.05); t.eq(got, {})
  local ue2, roomnet2 = world({ host = true, me = 1, guests = { 7 } }); local got2 = collect(roomnet2); roomnet2.start()
  ue2.net.fromHost(asText({ t = "eco" }), "Cacheta") -- o ClientMessage de saída dispara no anfitrião
  fakeue.advance(ue2, 0.05); t.eq(got2, {})
end)

t.test("sending_fails_for_a_peer_outside_the_room_or_an_unencodable_message", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7 } }); roomnet.start()
  t.eq(roomnet.send("99", { t = "x" }), false)
  t.eq(roomnet.send("7", { x = 1.5 }), false)
  t.eq(#ue.net.sent, 0)
end)

t.test("peers_are_player_ids_as_text", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7 } })
  t.eq(roomnet.me(), "1"); t.eq(roomnet.isHost(), true)
  t.eq(roomnet.peerOf(ue.net.playerState(7)), "7"); t.eq(roomnet.peerOf(nil), nil)
end)

t.test("a_guest_forwards_only_new_log_lines", function()
  local ue, roomnet = world({ host = false, me = 7, hostId = 1 }); roomnet.start()
  write(roomnet.paths.log, "velha\n")
  roomnet.forwardLogs("1")
  write(roomnet.paths.log, "nova 1\nnova 2\n")
  fakeue.advance(ue, 0.05)
  t.eq(#ue.net.sent, 2)
  t.eq(unText(ue.net.sent[1].text), { t = "log", line = "nova 1" })
  t.eq(unText(ue.net.sent[2].text), { t = "log", line = "nova 2" })
  roomnet.forwardLogs(nil); write(roomnet.paths.log, "depois\n"); fakeue.advance(ue, 0.05)
  t.eq(#ue.net.sent, 2)
  os.remove(roomnet.paths.log)
end)

t.test("the_host_writes_guest_logs_only_in_dev_mode", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7 } }); local got = collect(roomnet); roomnet.start()
  write(roomnet.paths.mods, "Cacheta : 1\nCachetaDev : 1\n")
  ue.net.fromGuest(7, asText({ t = "log", line = "oi" })); fakeue.advance(ue, 0.05)
  local file = roomnet.paths.dir .. "Cacheta-7.log"
  t.ok((read(file) or ""):find("oi", 1, true) ~= nil, "linha gravada"); t.eq(got, {})
  os.remove(file); os.remove(roomnet.paths.mods)
  write(roomnet.paths.mods, "CachetaDev : 0\n")
  ue.net.fromGuest(7, asText({ t = "log", line = "oi" })); fakeue.advance(ue, 0.05)
  t.eq(read(file), nil); t.eq(got, {})
  os.remove(roomnet.paths.mods)
end)

t.test("a_guest_keeps_the_host_peer_after_the_lobby_is_gone", function()
  local ue, roomnet = world({ host = false, me = 7, hostId = 1 }); local got = collect(roomnet); roomnet.start()
  ue.net.fromHost(asText({ t = "a" }), "Cacheta"); fakeue.advance(ue, 0.05)
  ue.first["CapoteLobbyGameState"] = nil -- a mesa não tem o lobby
  ue.net.fromHost(asText({ t = "b" }), "Cacheta"); fakeue.advance(ue, 0.05)
  t.eq(got, { { "1", "a" }, { "1", "b" } })
end)

-- Revisão final: o que vem de fora da lista vai para o log (uma vez por peer), para a sessão a dois PCs ver.
t.test("drops_from_outside_the_room_are_logged_once", function()
  local ue, roomnet = world({ host = true, me = 1, guests = { 7, 9 } }); collect(roomnet)
  roomnet.allow({ "7" }); roomnet.start()
  ue.net.fromGuest(9, asText({ t = "b" })); ue.net.fromGuest(9, asText({ t = "c" }))
  fakeue.advance(ue, 0.05)
  t.ok(ue.logHas("net: fora da sala: 9"))
  local n = 0
  for _, l in ipairs(ue.logs or {}) do if tostring(l):find("fora da sala", 1, true) then n = n + 1 end end
  t.ok(ue.logs == nil or n == 1, "uma linha só, veio " .. n)
end)
