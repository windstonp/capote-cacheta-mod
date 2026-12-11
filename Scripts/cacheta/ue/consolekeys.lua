--[[
  O ConsoleEnabler do UE4SS põe o F10 entre as teclas do console da Unreal, e o console come a
  tecla antes do PlayerController (e da TV do bar). Enquanto o mod está carregado, a Cacheta tira o
  F10 dessa lista (main.lua); o console continua abrindo pelas outras teclas.
]]
local keylist = require("cacheta.keylist")

local consolekeys = {}

local state = { released = {} }

local function settings()
  local s = StaticFindObject("/Script/Engine.Default__InputSettings")
  if s ~= nil and s:IsValid() then return s end
  return nil
end

local function read(arr)
  local names = {}
  for i = 1, #arr do names[#names + 1] = arr[i].KeyName:ToString() end
  return names
end

local function write(arr, names)
  arr:Empty()
  for i, n in ipairs(names) do arr[i] = { KeyName = FName(n) } end
end

-- Tira `name` das teclas do console (se estiver lá). Chamar da game thread.
function consolekeys.release(name)
  local s = settings()
  if not s then return false end
  local rest, removed = keylist.without(read(s.ConsoleKeys), name)
  if removed then
    write(s.ConsoleKeys, rest)
    state.released[name] = true
  end
  return removed
end

-- Devolve as teclas tiradas por release.
function consolekeys.restore()
  if next(state.released) == nil then return end
  local s = settings()
  if not s then return end
  local names = read(s.ConsoleKeys)
  for name in pairs(state.released) do names = keylist.with(names, name) end
  write(s.ConsoleKeys, names)
  state.released = {}
end

-- Para o console de dev.
function consolekeys.list()
  local s = settings()
  return s and read(s.ConsoleKeys) or {}
end

return consolekeys
