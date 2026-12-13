-- Leitura e escrita em view models do Rive por caminho ("r5.sel.Value"). Cada chamada vai em pcall:
-- campo que não existe lê nil e não escreve.
local rive = {}

local function valid(o) return o ~= nil and o:IsValid() end

function rive.child(vm, path)
  local v = vm
  for part in path:gmatch("[^%.]+") do
    if not valid(v) then return nil end
    local o = {}
    local ok = pcall(function() v:GetViewModelValue(part, o) end)
    v = ok and o.OutViewModel or nil
  end
  return valid(v) and v or nil
end

local function at(vm, path)
  local base, name = path:match("^(.*)%.([^%.]+)$")
  if base then return rive.child(vm, base), name end
  return valid(vm) and vm or nil, path
end

local READ = {
  str = function(v, n) local o = {}; v:GetStringValue(n, o); return o.OutString and o.OutString:ToString() end,
  num = function(v, n) local o = {}; v:GetNumberValue(n, o); return o.OutNumber end,
  bool = function(v, n) local o = {}; v:GetBoolValue(n, o); return o.OutValue end,
  enum = function(v, n) local o = {}; v:GetEnumValue(n, o); return o.EnumValue and o.EnumValue:ToString() end,
}
local WRITE = {
  str = function(v, n, x) v:SetStringValue(n, x) end,
  num = function(v, n, x) v:SetNumberValue(n, x) end,
  bool = function(v, n, x) v:SetBoolValue(n, x) end,
  enum = function(v, n, x) v:SetEnumValue(n, x) end,
  image = function(v, n, x) v:SetImageValue(n, x) end,
}

function rive.get(vm, path, kind)
  local v, n = at(vm, path)
  if not v then return nil end
  local ok, x = pcall(READ[kind], v, n)
  if ok then return x end
  return nil
end

function rive.set(vm, path, kind, value)
  local v, n = at(vm, path)
  if not v then return false end
  return (pcall(WRITE[kind], v, n, value))
end

return rive
