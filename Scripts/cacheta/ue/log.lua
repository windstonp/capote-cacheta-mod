-- Log do mod em ue4ss/Cacheta.log: require("cacheta.ue.log")("mensagem")
local PATH = require("cacheta.logpath").fromSource(debug.getinfo(1, "S").source)
return function(msg)
  local f = io.open(PATH, "a")
  if f then f:write(os.date("%H:%M:%S") .. " " .. tostring(msg) .. "\n"); f:close() end
end
