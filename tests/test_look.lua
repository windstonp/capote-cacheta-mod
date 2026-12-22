local t = require("t"); local fakeue = require("fakeue")

-- O Espaço: quem escuta (o convidado online, que avisa o anfitrião) fica sabendo antes de a mão mexer.
local function world()
  fakeue.new()
  local order = {}
  local pawn = fakeue.obj({ BP_OnTrucoLookingAtHandChanged = function(_, on) order[#order + 1] = { "evento", on } end })
  local pc = fakeue.obj({ Pawn = pawn })
  package.loaded["cacheta.ue.localpc"] = { get = function() return pc end }
  return require("cacheta.ue.look"), order
end

t.test("space_tells_its_listener_before_the_hand_moves", function()
  local look, order = world()
  look.onChange(function(on) order[#order + 1] = { "aviso", on } end)
  look.set(true); look.set(true); look.set(false)
  t.eq(order, { { "aviso", true }, { "evento", true }, { "aviso", false }, { "evento", false } })
  look.onChange(nil); look.set(true)
  t.eq(order[#order], { "evento", true })
end)
