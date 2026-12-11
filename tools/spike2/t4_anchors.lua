-- T4: posição e rotação das âncoras do deck do Truco no mundo, e a cabeça do assento 0.
local gm = FindFirstOf("CapoteTrucoGameMode"); local d = gm.TrucoDeck
local function f(v) return string.format("(%.1f, %.1f, %.1f)", v.X or v.Pitch, v.Y or v.Yaw, v.Z or v.Roll) end
for _, n in ipairs({ "TableCenter", "StackAnchor", "DiscardAnchor", "ViraAnchor" }) do
  local c = d[n]
  if c and c:IsValid() then
    local l, r, s = c:K2_GetComponentLocation(), c:K2_GetComponentRotation(), c:K2_GetComponentScale()
    p(n, "loc", f(l), "rot", string.format("(%.1f, %.1f, %.1f)", r.Pitch, r.Yaw, r.Roll), "scale", f(s))
  else p(n, "nil") end
end
local head = gm:GetControllerForSeat(0).Pawn.Mesh:GetSocketLocation(FName("head"))
p("head0", f(head))
