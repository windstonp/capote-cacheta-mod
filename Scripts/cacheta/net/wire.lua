--[[
  Mensagens entre mods <-> bytes. Formato: 0xCA, a versão do protocolo e um valor.
  Valores: falso, verdadeiro, inteiro de 32 bits, string (até 65535 bytes) e tabela (chaves string ou
  inteiro). Recusa número com fração, função, profundidade acima de 8 e mensagem acima de 64 KiB.
  decode() nunca lança erro: devolve nil, "proto" (outra versão) ou nil, "bad".
]]
local version = require("cacheta.version")

local wire = {}

local MAGIC = 0xCA
local MAX_BYTES = 65536
local MAX_DEPTH = 8

local function put(out, v, depth)
  local ty = type(v)
  if ty == "boolean" then
    out[#out + 1] = v and "T" or "F"
  elseif ty == "number" then
    if math.type(v) ~= "integer" or v < -2147483648 or v > 2147483647 then error("wire: número não inteiro ou grande") end
    out[#out + 1] = "I" .. string.pack(">i4", v)
  elseif ty == "string" then
    if #v > 65535 then error("wire: string grande demais") end
    out[#out + 1] = "S" .. string.pack(">s2", v)
  elseif ty == "table" then
    if depth >= MAX_DEPTH then error("wire: profundidade demais") end
    local keys = {}
    for k in pairs(v) do
      if type(k) ~= "string" and math.type(k) ~= "integer" then error("wire: chave inválida") end
      keys[#keys + 1] = k
    end
    if #keys > 65535 then error("wire: tabela grande demais") end
    out[#out + 1] = "B" .. string.pack(">I2", #keys)
    for _, k in ipairs(keys) do
      put(out, k, depth + 1)
      put(out, v[k], depth + 1)
    end
  else
    error("wire: tipo não suportado: " .. ty)
  end
end

function wire.encode(msg)
  local out = { string.char(MAGIC, version.PROTO) }
  put(out, msg, 0)
  local bytes = table.concat(out)
  if #bytes > MAX_BYTES then error("wire: mensagem grande demais") end
  return bytes
end

local function get(b, pos, depth)
  local tag = b:sub(pos, pos)
  if tag == "T" then return true, pos + 1 end
  if tag == "F" then return false, pos + 1 end
  if tag == "I" then return string.unpack(">i4", b, pos + 1) end
  if tag == "S" then return string.unpack(">s2", b, pos + 1) end
  if tag == "B" then
    if depth >= MAX_DEPTH then error("profundidade") end
    local n, p = string.unpack(">I2", b, pos + 1)
    local t = {}
    for _ = 1, n do
      local k, v
      k, p = get(b, p, depth + 1)
      if type(k) ~= "string" and math.type(k) ~= "integer" then error("chave") end
      v, p = get(b, p, depth + 1)
      t[k] = v
    end
    return t, p
  end
  error("tipo")
end

function wire.decode(bytes)
  if type(bytes) ~= "string" or #bytes < 3 or bytes:byte(1) ~= MAGIC then return nil, "bad" end
  if bytes:byte(2) ~= version.PROTO then return nil, "proto" end
  local ok, v, pos = pcall(get, bytes, 3, 0)
  if not ok or pos ~= #bytes + 1 then return nil, "bad" end
  return v
end

return wire
