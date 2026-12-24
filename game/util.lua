local Util = {}

function Util.clamp(v, a, b)
  if v < a then return a end
  if v > b then return b end
  return v
end

function Util.lerp(a, b, t)
  return a + (b - a) * t
end

function Util.smooth(a, b, t)
  t = Util.clamp(t, 0, 1)
  return a + (b - a) * (t * t * (3 - 2 * t))
end

function Util.dist(x1, y1, x2, y2)
  local dx, dy = x2 - x1, y2 - y1
  return math.sqrt(dx * dx + dy * dy)
end

function Util.dist2(x1, y1, x2, y2)
  local dx, dy = x2 - x1, y2 - y1
  return dx * dx + dy * dy
end

function Util.len(x, y)
  return math.sqrt(x * x + y * y)
end

function Util.norm(x, y)
  local l = Util.len(x, y)
  if l < 1e-8 then return 0, 0, 0 end
  return x / l, y / l, l
end

function Util.sign(v)
  if v > 0 then return 1 end
  if v < 0 then return -1 end
  return 0
end

function Util.round(v)
  return math.floor(v + 0.5)
end

function Util.hash2(x, y, seed)
  seed = seed or 0
  local n = x * 374761393 + y * 668265263 + seed * 1274126177
  n = bit.bxor(n, bit.rshift(n, 13))
  n = n * 1274126177
  n = bit.bxor(n, bit.rshift(n, 16))
  return (n % 100000) / 100000
end

function Util.rng(seed)
  local s = math.floor(math.abs(seed or 1)) % 2147483647
  if s <= 0 then s = 1 end
  local r = {}
  function r:next()
    s = (s * 16807) % 2147483647
    return (s - 1) / 2147483646
  end
  function r:int(a, b)
    return a + math.floor(self:next() * (b - a + 1))
  end
  function r:pick(list)
    return list[self:int(1, #list)]
  end
  function r:chance(p)
    return self:next() < p
  end
  function r:range(a, b)
    return a + self:next() * (b - a)
  end
  function r:shuffle(list)
    for i = #list, 2, -1 do
      local j = self:int(1, i)
      list[i], list[j] = list[j], list[i]
    end
    return list
  end
  return r
end

function Util.deepcopy(t)
  if type(t) ~= "table" then return t end
  local n = {}
  for k, v in pairs(t) do
    n[k] = Util.deepcopy(v)
  end
  return n
end

function Util.formatTime(hour)
  local h = math.floor(hour)
  local m = math.floor((hour - h) * 60)
  return string.format("%02d:%02d", h, m)
end

function Util.money(n)
  local sign = n < 0 and "-" or ""
  n = math.abs(math.floor(n + 0.5))
  local s = tostring(n)
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
  return sign .. "$" .. out
end

function Util.approach(current, target, maxDelta)
  if current < target then
    return math.min(current + maxDelta, target)
  end
  return math.max(current - maxDelta, target)
end

function Util.pointInRect(px, py, x, y, w, h)
  return px >= x and py >= y and px <= x + w and py <= y + h
end

function Util.hsv(h, s, v)
  local i = math.floor(h * 6)
  local f = h * 6 - i
  local p = v * (1 - s)
  local q = v * (1 - f * s)
  local t = v * (1 - (1 - f) * s)
  i = i % 6
  if i == 0 then return v, t, p end
  if i == 1 then return q, v, p end
  if i == 2 then return p, v, t end
  if i == 3 then return p, q, v end
  if i == 4 then return t, p, v end
  return v, p, q
end

function Util.mix(c1, c2, t)
  return {
    Util.lerp(c1[1], c2[1], t),
    Util.lerp(c1[2], c2[2], t),
    Util.lerp(c1[3], c2[3], t),
    Util.lerp(c1[4] or 1, c2[4] or 1, t),
  }
end

function Util.withAlpha(c, a)
  return { c[1], c[2], c[3], a }
end

function Util.darken(c, t)
  return { c[1] * (1 - t), c[2] * (1 - t), c[3] * (1 - t), c[4] or 1 }
end

function Util.lighten(c, t)
  return {
    Util.lerp(c[1], 1, t),
    Util.lerp(c[2], 1, t),
    Util.lerp(c[3], 1, t),
    c[4] or 1,
  }
end

return Util
