-- Listas de nomes de tecla (as teclas do console da Unreal, por exemplo).
local keylist = {}

-- Devolve a lista sem `name` e se havia alguma cópia dele.
function keylist.without(names, name)
  local rest, removed = {}, false
  for _, n in ipairs(names) do
    if n == name then removed = true else rest[#rest + 1] = n end
  end
  return rest, removed
end

-- Devolve a lista com `name` no fim, se ainda não estiver nela.
function keylist.with(names, name)
  local out = {}
  for _, n in ipairs(names) do
    if n == name then return names end
    out[#out + 1] = n
  end
  out[#out + 1] = name
  return out
end

return keylist
