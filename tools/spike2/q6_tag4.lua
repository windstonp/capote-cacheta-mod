-- Q6: nome com vidas e vez na plaquinha 3D, procurando pelo nome atual.
local who, name, turn = WHO or "Bete", NAME or "Bete · 3 vidas", TURN
for _, w in ipairs(FindAllOf("CapoteRiveSeatTagWidget") or {}) do
  local s = w.Board and w.Board.RiveArtboard and w.Board.RiveArtboard.BoundViewModel
  if s and s:IsValid() then
    local o = {}; s:GetStringValue("Name", o)
    if o.OutString:ToString() == who then
      s:SetStringValue("Name", name); if turn ~= nil then s:SetBoolValue("Turn", turn) end
      p("ok", who, "->", name)
    end
  end
end
