--[[
  Bytes <-> texto ASCII (base64 padrão, com "="), para os bytes do wire passarem num FString do RPC da sala:
  um FString não leva bytes binários. decode() nunca lança erro: texto inválido devolve nil.
]]
local text64 = {}

local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE = {}
for i = 1, #ALPHA do VALUE[ALPHA:sub(i, i)] = i - 1 end

function text64.encode(bytes)
  local out = {}
  for i = 1, #bytes, 3 do
    local a, b, c = bytes:byte(i, i + 2)
    local n = (a << 16) | ((b or 0) << 8) | (c or 0)
    local q1, q2, q3, q4 = (n >> 18) & 63, (n >> 12) & 63, (n >> 6) & 63, n & 63
    out[#out + 1] = ALPHA:sub(q1 + 1, q1 + 1) .. ALPHA:sub(q2 + 1, q2 + 1)
      .. (b and ALPHA:sub(q3 + 1, q3 + 1) or "=") .. (c and ALPHA:sub(q4 + 1, q4 + 1) or "=")
  end
  return table.concat(out)
end

function text64.decode(text)
  if type(text) ~= "string" or #text % 4 ~= 0 then return nil end
  local out = {}
  for i = 1, #text, 4 do
    local c1, c2, c3, c4 = text:sub(i, i), text:sub(i + 1, i + 1), text:sub(i + 2, i + 2), text:sub(i + 3, i + 3)
    local last = i + 3 == #text
    local v1, v2 = VALUE[c1], VALUE[c2]
    if not (v1 and v2) then return nil end
    local v3, v4 = VALUE[c3], VALUE[c4]
    if c3 == "=" then
      if not (last and c4 == "=") then return nil end
    elseif not v3 or (c4 ~= "=" and not v4) or (c4 == "=" and not last) then
      return nil
    end
    local n = (v1 << 18) | (v2 << 12) | ((v3 or 0) << 6) | (v4 or 0)
    out[#out + 1] = string.char((n >> 16) & 255)
    if v3 then out[#out + 1] = string.char((n >> 8) & 255) end
    if v4 then out[#out + 1] = string.char(n & 255) end
  end
  return table.concat(out)
end

return text64
