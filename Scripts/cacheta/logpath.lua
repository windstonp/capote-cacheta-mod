-- Caminhos a partir do arquivo do próprio script (debug.getinfo(1, "S").source): o mod não sabe onde
-- o jogo está instalado. O UE4SS carrega pelo package.path, com "/" na pasta e "\" no require.
local logpath = {}

local function clean(source) return ((source or ""):gsub("^@", ""):gsub("\\", "/")) end

-- Cacheta.log na pasta ue4ss, acima de Mods.
function logpath.fromSource(source)
  local root = clean(source):match("^(.*)/[Mm]ods/")
  return root and (root .. "/Cacheta.log") or "Cacheta.log"
end

-- A pasta do mod (ue4ss/Mods/Cacheta).
function logpath.modDir(source)
  return clean(source):match("^(.*/[Mm]ods/[^/]+)/")
end

return logpath
