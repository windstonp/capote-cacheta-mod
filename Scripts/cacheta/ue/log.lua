-- Log do mod em ue4ss/Cacheta.log: require("cacheta.ue.log")("mensagem")
local PATH = "E:/steam/steamapps/common/Capote/Capote/Binaries/Win64/ue4ss/Cacheta.log"
return function(msg)
  local f = io.open(PATH, "a")
  if f then f:write(os.date("%H:%M:%S") .. " " .. tostring(msg) .. "\n"); f:close() end
end
