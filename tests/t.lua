-- Mini biblioteca de testes (roda no lupa, fora do jogo).
local t = { _tests = {} }

local function ser(v, depth)
  depth = depth or 0
  if type(v) == "string" then return string.format("%q", v) end
  if type(v) ~= "table" then return tostring(v) end
  if depth > 3 then return "{…}" end
  if v.rank and v.suit then return tostring(v.rank) .. v.suit .. (v.id and ("#" .. v.id) or "") end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, k in ipairs(keys) do
    local key = (type(k) == "number" and k == math.floor(k)) and "" or (tostring(k) .. "=")
    parts[#parts + 1] = key .. ser(v[k], depth + 1)
  end
  return "{" .. table.concat(parts, ", ") .. "}"
end
t.ser = ser

local function deq(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  for k, v in pairs(a) do if not deq(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

function t.test(name, fn) t._tests[#t._tests + 1] = { name = name, fn = fn } end

function t.eq(actual, expected, msg)
  if not deq(actual, expected) then
    error((msg and (msg .. ": ") or "") .. "esperado " .. ser(expected) .. ", veio " .. ser(actual), 2)
  end
end

function t.ok(v, msg)
  if not v then error(msg or ("esperado verdadeiro, veio " .. ser(v)), 2) end
end

return t
