-- Q6: escreve na plaquinha 3D de um jogador (por nome): sem parceiro, vidas, status.
local who = WHO or "Bete"
for _, w in ipairs(FindAllOf("CapoteRiveSeatTagWidget") or {}) do
  local s = w.Board and w.Board.RiveArtboard and w.Board.RiveArtboard.BoundViewModel
  if s and s:IsValid() then
    local o = {}; s:GetStringValue("Name", o)
    if o.OutString:ToString() == who then
      s:SetBoolValue("partner", false); s:SetNumberValue("Lives", LIVES or 3)
      if STATUS then s:SetStringValue("Status", STATUS) end
      if TURN ~= nil then s:SetBoolValue("Turn", TURN) end
      if ELIM ~= nil then s:SetBoolValue("eliminated", ELIM) end
      p("ok", who)
    end
  end
end
