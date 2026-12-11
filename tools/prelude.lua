-- Prelúdio do console de dev (CachetaDev): usa o código do mod Cacheta direto da pasta
-- e recarrega os módulos cacheta.* a cada comando. Estado entre comandos: use a global G.
local ROOT = "E:/steam/steamapps/common/Capote/Capote/Binaries/Win64/ue4ss/Mods/Cacheta/Scripts/"
if not package.path:find(ROOT, 1, true) then package.path = ROOT .. "?.lua;" .. package.path end
if not KEEP_MODULES then
  for k in pairs(package.loaded) do
    if k:sub(1, 8) == "cacheta." then package.loaded[k] = nil end
  end
end
