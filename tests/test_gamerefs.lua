local t = require("t"); local g = require("cacheta.ue.gamerefs")
local function oneOf(v, set) for _, s in ipairs(set) do if v == s then return true end end return false end

t.test("gamerefs_has_every_decision", function()
  t.ok(oneOf(g.camera, { "pawn", "seatCamera", "cameraSlot" }), "camera")
  t.ok(type(g.cameraPitch) == "number", "cameraPitch")
  t.ok(oneOf(g.look, { "native", "event" }), "look")
  t.ok(type(g.hand.socket) == "string" and type(g.hand.cfg.FanAngleMultiplier) == "number", "hand")
  t.ok(oneOf(g.hand.fanAxis, { "Pitch", "Yaw", "Roll" }) and g.hand.maxSpread > 0, "fan")
  t.ok(type(g.hand.center) == "number" and type(g.hand.step) == "number", "fan center/step")
  t.ok(oneOf(g.hand.liftAxis, { "X", "Y", "Z" }) and type(g.hand.lift) == "number", "lift")
  t.ok(type(g.card.scale) == "number" and type(g.card.faceFix.Yaw) == "number", "card")
  t.ok(oneOf(g.input, { "hooks", "keys" }), "input")
  for _, k in ipairs({ "left", "right", "confirm", "look", "bater", "shift", "pause" }) do
    t.ok(type(g.keys[k]) == "string", "keys." .. k)
  end
  t.ok(oneOf(g.mouse, { "always", "whileAlt" }), "mouse")
  t.eq(g.keys.cursor, "LeftAlt"); t.eq(g.keyAliases.cursor, "RightAlt")
  t.ok(type(g.trucoContext.path) == "string" and type(g.trucoContext.remove) == "boolean", "trucoContext")
  t.ok(type(g.swallow) == "table" and #g.swallow > 0, "swallow")
  t.ok(oneOf(g.bubbles, { "none", "hideOnBeginPlay" }), "bubbles")
  t.ok(oneOf(g.hud.kind, { "capote", "truco", "own" }) and type(g.hud.fields) == "table", "hud")
  t.ok(type(g.pause.vm) == "string" and #g.pause.fields > 0, "pause")
  t.ok(oneOf(g.tv, { "native", "call" }), "tv")
  t.ok(oneOf(g.loading, { "fade", "loadingScreen" }), "loading")
  t.ok(oneOf(g.menuImage, { "import", "none" }), "menuImage")
  t.ok(oneOf(g.leave, { "loadmap", "watch" }), "leave")
  for _, k in ipairs({ "shuffle", "deal", "play" }) do t.ok(type(g.sounds[k]) == "string", "sounds." .. k) end
end)

t.test("online_refs_have_every_key_later_tasks_read", function()
  local g = require("cacheta.ue.gamerefs")
  for _, k in ipairs({ "carrierMode", "settings", "hiddenSettings", "playerChoices", "places", "picker", "roster", "start", "name" }) do
    t.ok(g.room[k] ~= nil, "room." .. k)
  end
  for _, k in ipairs({ "gameMode", "deck", "freeze", "hiddenFace", "timer" }) do t.ok(g.online[k] ~= nil, "online." .. k) end
  t.eq(g.room.playerChoices, { 2, 4 })
end)
