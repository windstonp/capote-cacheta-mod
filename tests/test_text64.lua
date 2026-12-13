local t = require("t"); local text64 = require("cacheta.net.text64")

t.test("known_vectors", function()
  t.eq(text64.encode(""), ""); t.eq(text64.encode("M"), "TQ=="); t.eq(text64.encode("Ma"), "TWE=")
  t.eq(text64.encode("Man"), "TWFu")
end)

t.test("every_byte_round_trips_as_plain_text", function()
  local b = {}; for i = 0, 255 do b[#b + 1] = string.char(i) end
  local s = table.concat(b)
  local text = text64.encode(s)
  t.ok(text:match("^[A-Za-z0-9+/=]+$") ~= nil, "só ASCII seguro")
  t.eq(text64.decode(text), s)
end)

t.test("bad_text_decodes_to_nil", function()
  t.eq(text64.decode("@@@@"), nil); t.eq(text64.decode("TWF"), nil); t.eq(text64.decode("T==u"), nil)
  t.eq(text64.decode(nil), nil)
end)
