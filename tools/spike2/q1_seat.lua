-- Q1: câmera do assento pela função do jogo.
local gm = FindFirstOf("CapoteTrucoGameMode"); local pc = gm:GetControllerForSeat(0)
local before = pc:GetViewTarget(); p("antes", before:GetFullName())
pc:ClientSetViewTargetToSeatCamera(0)
G.q1 = { pc = pc }
p("depois(imediato)", pc:GetViewTarget():GetFullName())
