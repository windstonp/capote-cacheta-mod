-- Q6: VM (Input) das plaquinhas 3D acima das cabeças.
local OUT = "E:/steam/steamapps/common/Capote/Capote/Binaries/Win64/ue4ss/Mods/Cacheta/tools/spike2/out/"
local lines = {}
for i, w in ipairs(FindAllOf("CapoteRiveSeatTagWidget") or {}) do
  if w:IsValid() and w.Input and w.Input:IsValid() then
    local s = w.Input; local t = {}
    s.PropertyNameMap:ForEach(function(k) t[#t + 1] = k:get():ToString() end); table.sort(t)
    local vals = {}
    for _, f in ipairs(t) do
      local o, b, n = {}, {}, {}
      if pcall(function() s:GetStringValue(f, o) end) and o.OutString and o.OutString:ToString() ~= "" then vals[#vals + 1] = f .. "='" .. o.OutString:ToString() .. "'"
      elseif pcall(function() s:GetNumberValue(f, n) end) and n.OutNumber and n.OutNumber ~= 0 then vals[#vals + 1] = f .. "=" .. n.OutNumber
      elseif pcall(function() s:GetBoolValue(f, b) end) and b.OutValue then vals[#vals + 1] = f .. "=true" end
    end
    lines[#lines + 1] = i .. " " .. w:GetFullName():match("[^.]+$") .. "\n  " .. table.concat(t, " ") .. "\n  " .. table.concat(vals, " | ")
  end
end
local fh = io.open(OUT .. "seattags.txt", "w"); fh:write(table.concat(lines, "\n")); fh:close(); p("tags", #lines)
