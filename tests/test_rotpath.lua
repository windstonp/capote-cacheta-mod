local t = require("t"); local rotpath = require("cacheta.rotpath")

local function near(a, b, tol, what)
  for _, k in ipairs({ 1, 2, 3 }) do
    if math.abs(a[k] - b[k]) > (tol or 1e-3) then
      error((what or "vetor") .. string.format(": esperado {%.4f, %.4f, %.4f}, veio {%.4f, %.4f, %.4f}",
        b[1], b[2], b[3], a[1], a[2], a[3]), 2)
    end
  end
end
local function R(p, y, r) return { Pitch = p, Yaw = y, Roll = r } end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end

-- Valores lidos da Unreal no jogo (GetForward/Right/UpVector, ComposeRotators; f3/ueref.lua).
t.test("axes_match_the_engine", function()
  local cases = {
    { R(0, 180, 179), { -1, 0, 0 }, { 0, 0.9998, -0.0175 }, { 0, -0.0175, -0.9998 } },
    { R(-36, 134, 48), { -0.5620, 0.5820, -0.5878 }, { -0.1779, -0.7790, -0.6012 }, { -0.8078, -0.2333, 0.5413 } },
    { R(10, 20, 30), { 0.9254, 0.3368, 0.1736 }, { -0.2146, 0.8435, -0.4924 }, { -0.3123, 0.4184, 0.8529 } },
  }
  for _, c in ipairs(cases) do
    local fwd, right, up = rotpath.axes(c[1])
    near(fwd, c[2], 1e-3, "frente"); near(right, c[3], 1e-3, "direita"); near(up, c[4], 1e-3, "cima")
  end
end)

t.test("composing_matches_the_engine", function()
  -- ComposeRotators(A, B): primeiro A, depois B
  local c = rotpath.rotator(rotpath.mul(rotpath.quat(R(-36, 134, 48)), rotpath.quat(R(10, 20, 30))))
  near({ c.Pitch, c.Yaw, c.Roll }, { -40.7264, 161.8839, 58.6996 }, 1e-2, "rotator")
end)

local PAIRS = {
  -- do monte (face para baixo) à mão de um bot: o caso medido que mostrava a face (f3/flightrec)
  { R(0, 180, 179), R(-36, 134, 48) },
  { R(0, 180, 179), R(-39, 58, 48) },
  { R(-1, -179, -179), R(-32, -46, 50) },
  -- da mão para o lixo, e a virada do lixo para o monte (normais opostas)
  { R(-36, 134, 48), R(0, -30, 0) },
  { R(0, -30, 0), R(0, 150, 180) },
}

t.test("path_starts_and_ends_at_the_given_rotations", function()
  for _, pr in ipairs(PAIRS) do
    local at = rotpath.new(pr[1], pr[2])
    for _, ends in ipairs({ { 1e-6, pr[1] }, { 1 - 1e-6, pr[2] } }) do
      local f1, _, u1 = rotpath.axes(at(ends[1]))
      local f2, _, u2 = rotpath.axes(ends[2])
      near(f1, f2, 1e-3, "frente"); near(u1, u2, 1e-3, "cima")
    end
  end
end)

-- Quem vê o verso da carta no começo e no fim do voo não vê a face no meio (a face é o +Z da carta).
t.test("face_never_turns_to_whoever_sees_the_back_at_both_ends", function()
  local views = {}
  for i = 0, 11 do
    for j = -5, 5 do
      local a, b = i * math.pi / 6, j * math.pi / 12
      views[#views + 1] = { math.cos(b) * math.cos(a), math.cos(b) * math.sin(a), math.sin(b) }
    end
  end
  for _, pr in ipairs(PAIRS) do
    local at = rotpath.new(pr[1], pr[2])
    local _, _, n0 = rotpath.axes(pr[1])
    local _, _, n1 = rotpath.axes(pr[2])
    for _, v in ipairs(views) do
      local worst = math.max(dot(n0, v), dot(n1, v))
      if worst < 0 then
        for k = 1, 49 do
          local _, _, n = rotpath.axes(at(k / 50))
          if dot(n, v) > worst + 1e-6 then
            error(string.format("face virou para a vista {%.2f, %.2f, %.2f} em t=%.2f: %.3f > %.3f",
              v[1], v[2], v[3], k / 50, dot(n, v), worst))
          end
        end
      end
    end
  end
end)

-- A virada no lugar (FLIP = Yaw 180 + Roll 180, lixo de volta ao monte) é um giro só, em volta da
-- largura da carta: sem rodopiar no plano.
t.test("flip_in_place_is_one_turn_about_the_card_width", function()
  local at = rotpath.new(R(0, -30, 0), R(0, 150, 180))
  local _, r0 = rotpath.axes(R(0, -30, 0))
  for k = 1, 9 do
    local _, r = rotpath.axes(at(k / 10))
    near(r, r0, 1e-3, "direita")
  end
end)
