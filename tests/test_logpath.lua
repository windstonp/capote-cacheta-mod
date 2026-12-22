local t = require("t"); local logpath = require("cacheta.logpath")

t.test("log_path_sits_in_the_ue4ss_folder", function()
  t.eq(logpath.fromSource("@E:\\g\\Win64\\ue4ss\\Mods\\Cacheta\\Scripts\\cacheta\\ue\\log.lua"), "E:/g/Win64/ue4ss/Cacheta.log")
  t.eq(logpath.fromSource("@D:/x/ue4ss/Mods/Cacheta/Scripts/cacheta/ue/log.lua"), "D:/x/ue4ss/Cacheta.log")
  -- como o UE4SS carrega: package.path com "/" e o require com "\" (f2_t8: package.path do jogo)
  t.eq(logpath.fromSource("@E:/s/Win64/ue4ss/Mods/Cacheta/Scripts/cacheta\\ue\\log.lua"), "E:/s/Win64/ue4ss/Cacheta.log")
end)

t.test("mod_dir_is_the_cacheta_folder", function()
  t.eq(logpath.modDir("@E:/s/Win64/ue4ss/Mods/Cacheta/Scripts/cacheta\\ue\\menu.lua"), "E:/s/Win64/ue4ss/Mods/Cacheta")
end)
