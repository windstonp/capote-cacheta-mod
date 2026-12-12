local t = require("t"); local wire = require("cacheta.net.wire"); local version = require("cacheta.version")

t.test("a_message_survives_the_round_trip", function()
  local m = { t = "v", m = "drew", a = table.pack(2, { id = 17, rank = 5, suit = "C" }, "monte", nil) }
  local back = wire.decode(wire.encode(m))
  t.eq(back, m); t.eq(back.a.n, 4)
end)

t.test("negative_and_zero_and_empty_tables", function()
  local m = { a = -7, b = 0, c = {}, d = { { { x = true, y = false } } } }
  t.eq(wire.decode(wire.encode(m)), m)
end)

t.test("another_protocol_version_is_refused", function()
  local b = wire.encode({ t = "hello" })
  local other = b:sub(1, 1) .. string.char(version.PROTO + 1) .. b:sub(3)
  local msg, err = wire.decode(other)
  t.eq(msg, nil); t.eq(err, "proto")
end)

t.test("truncated_or_garbage_bytes_are_bad", function()
  local b = wire.encode({ t = "hello", s = "abc" })
  t.eq(select(2, wire.decode(b:sub(1, -2))), "bad")
  t.eq(select(2, wire.decode(b .. "x")), "bad")
  t.eq(select(2, wire.decode("hello")), "bad")
  t.eq(select(2, wire.decode("")), "bad")
end)

t.test("floats_functions_and_huge_messages_do_not_encode", function()
  t.eq(pcall(wire.encode, { x = 1.5 }), false)
  t.eq(pcall(wire.encode, { f = print }), false)
  t.eq(pcall(wire.encode, { s = string.rep("x", 70000) }), false)
end)
