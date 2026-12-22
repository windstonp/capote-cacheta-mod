--[[
  Caminho de rotação de uma carta em voo, sem a Unreal (testável). O RLerp do jogo (slerp) gira em
  volta de um eixo qualquer e, do monte para a mão de um bot, a face passava de relance pela câmera
  (f3/flightrec: face 0,28 no meio do voo). Aqui o giro se separa em dois (swing-twist):
  o "twist" gira a carta no próprio plano (a normal fica parada) e o "swing" leva a normal da face
  pelo arco mais curto. Quem vê o verso no começo e no fim vê o verso o voo todo.
  Quatérnios { x, y, z, w } e rotators { Pitch, Yaw, Roll } nas convenções da Unreal
  (FRotator::Quaternion, FQuat::Rotator).
]]
local rotpath = {}

local RAD, DEG = math.pi / 180, 180 / math.pi

function rotpath.quat(r)
  local sp, cp = math.sin(r.Pitch * RAD / 2), math.cos(r.Pitch * RAD / 2)
  local sy, cy = math.sin(r.Yaw * RAD / 2), math.cos(r.Yaw * RAD / 2)
  local sr, cr = math.sin(r.Roll * RAD / 2), math.cos(r.Roll * RAD / 2)
  return {
    x = cr * sp * sy - sr * cp * cy,
    y = -cr * sp * cy - sr * cp * sy,
    z = cr * cp * sy - sr * sp * cy,
    w = cr * cp * cy + sr * sp * sy,
  }
end

local function normalizeAxis(a)
  a = a % 360
  if a > 180 then a = a - 360 end
  return a
end

function rotpath.rotator(q)
  local x, y, z, w = q.x, q.y, q.z, q.w
  local test = z * x - w * y
  local yaw = math.atan(2 * (w * z + x * y), 1 - 2 * (y * y + z * z)) * DEG
  if test < -0.4999995 then
    return { Pitch = -90, Yaw = yaw, Roll = normalizeAxis(-yaw - 2 * math.atan(x, w) * DEG) }
  elseif test > 0.4999995 then
    return { Pitch = 90, Yaw = yaw, Roll = normalizeAxis(yaw - 2 * math.atan(x, w) * DEG) }
  end
  return {
    Pitch = math.asin(2 * test) * DEG,
    Yaw = yaw,
    Roll = math.atan(-2 * (w * x + y * z), 1 - 2 * (x * x + y * y)) * DEG,
  }
end

-- a * b: primeiro b, depois a (como o FQuat).
function rotpath.mul(a, b)
  return {
    x = a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
    y = a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x,
    z = a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w,
    w = a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z,
  }
end

local function conj(q) return { x = -q.x, y = -q.y, z = -q.z, w = q.w } end
local function cross(a, b) return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] } end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end

local function rotate(q, v)
  local u = { q.x, q.y, q.z }
  local c = cross(u, v)
  local t = { 2 * c[1], 2 * c[2], 2 * c[3] }
  local c2 = cross(u, t)
  return { v[1] + q.w * t[1] + c2[1], v[2] + q.w * t[2] + c2[2], v[3] + q.w * t[3] + c2[3] }
end

-- Frente (X), direita (Y) e cima (Z, o lado da face) de um rotator, no mundo.
function rotpath.axes(r)
  local q = rotpath.quat(r)
  return rotate(q, { 1, 0, 0 }), rotate(q, { 0, 1, 0 }), rotate(q, { 0, 0, 1 })
end

local ID = { x = 0, y = 0, z = 0, w = 1 }

local function axisAngle(axis, angle)
  local s = math.sin(angle / 2)
  return { x = axis[1] * s, y = axis[2] * s, z = axis[3] * s, w = math.cos(angle / 2) }
end

-- A fração t do giro q, pelo lado mais curto.
local function part(q, t)
  if q.w < 0 then q = { x = -q.x, y = -q.y, z = -q.z, w = -q.w } end
  local s = math.sqrt(math.max(0, 1 - q.w * q.w))
  if s < 1e-9 then return ID end
  local angle = 2 * math.atan(s, q.w)
  return axisAngle({ q.x / s, q.y / s, q.z / s }, t * angle)
end

-- Uma função t (0..1) -> rotator, de from até to.
function rotpath.new(from, to)
  local q0, q1 = rotpath.quat(from), rotpath.quat(to)
  local n0, n1 = rotate(q0, { 0, 0, 1 }), rotate(q1, { 0, 0, 1 })
  local whole = rotpath.mul(q1, conj(q0))
  local c = cross(n0, n1)
  local len = math.sqrt(dot(c, c))
  local swing
  if len > 1e-6 then
    swing = axisAngle({ c[1] / len, c[2] / len, c[3] / len }, math.atan(len, dot(n0, n1)))
  elseif dot(n0, n1) > 0 then
    swing = ID
  else
    swing = whole -- normais opostas: o giro todo já é uma virada em volta de um eixo no plano da carta
  end
  local twist = rotpath.mul(conj(swing), whole)
  return function(t)
    if t <= 0 then return from end
    if t >= 1 then return to end
    return rotpath.rotator(rotpath.mul(rotpath.mul(part(swing, t), part(twist, t)), q0))
  end
end

return rotpath
