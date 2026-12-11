local OUT = "E:/steam/steamapps/common/Capote/Capote/Binaries/Win64/ue4ss/Mods/Cacheta/tools/spike2/out/"
local h = FindFirstOf("CapoteRiveTrucoHud"); local f = h.File
local function v(o) return o ~= nil and o:IsValid() end
local function enumNames(e)
  local t = {}
  if v(e) then for i = 0, 400 do local ok, n = pcall(function() return e:GetNameStringByIndex(i) end); if not ok or not n or n == "" then break end; t[#t + 1] = n end end
  return t
end
p("file", f:GetFullName())
local a, m = enumNames(f.ArtboardEnum), enumNames(f.ViewModelEnum)
local fh = io.open(OUT .. "capoteui_file.txt", "w"); fh:write("ARTBOARDS\n" .. table.concat(a, "\n") .. "\nVIEWMODELS\n" .. table.concat(m, "\n")); fh:close()
p("#artboards", #a, "#vms", #m)
local ab = h.Board.RiveArtboard; p("truco board artboard", ab:GetFullName())
