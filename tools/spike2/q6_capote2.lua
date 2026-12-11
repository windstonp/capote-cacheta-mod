-- Q6: o HUD do Capote tem File/Board/Artboard? Qual VM está ligado ao artboard?
local h = G.q6cap
local function v(o) return o ~= nil and o:IsValid() end
p("File", v(h.File) and h.File:GetFullName() or "nil")
p("Board", v(h.Board) and h.Board:GetFullName() or "nil")
if v(h.Board) then
  local ab = h.Board.RiveArtboard; p("Artboard", v(ab) and ab:GetFullName() or "nil")
  if v(ab) then local vm = ab.BoundViewModel; p("BoundVM", v(vm) and vm:GetFullName() or "nil") end
end
if v(h.File) then
  local f = h.File
  local function enumNames(e) local t = {}; if v(e) then for i = 0, 200 do local ok, n = pcall(function() return e:GetNameStringByIndex(i) end); if not ok or not n or n == "" then break end; t[#t + 1] = n end end; return table.concat(t, ",") end
  p("artboards", enumNames(f.ArtboardEnum)); p("viewmodels", enumNames(f.ViewModelEnum))
end
