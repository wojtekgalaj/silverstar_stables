local Audio = {}

local sources = {}
local enabled = true

local function makeSound(duration, fn)
  local rate = 22050
  local samples = math.max(1, math.floor(rate * duration))
  local data = love.sound.newSoundData(samples, rate, 16, 1)
  for i = 0, samples - 1 do
    local t = i / rate
    local s = fn(t, duration)
    if s > 1 then s = 1 elseif s < -1 then s = -1 end
    data:setSample(i, s)
  end
  return love.audio.newSource(data, "static")
end

local function env(t, dur, attack, release)
  attack = attack or 0.01
  release = release or 0.08
  local a = math.min(1, t / attack)
  local r = math.min(1, (dur - t) / release)
  return math.max(0, math.min(a, r))
end

function Audio.load()
  sources.click = makeSound(0.06, function(t, d)
    return math.sin(2 * math.pi * 740 * t) * 0.18 * env(t, d, 0.002, 0.04)
  end)

  sources.ok = makeSound(0.18, function(t, d)
    local f = 520 + t * 280
    return math.sin(2 * math.pi * f * t) * 0.2 * env(t, d, 0.01, 0.08)
  end)

  sources.bad = makeSound(0.22, function(t, d)
    return math.sin(2 * math.pi * (220 - t * 80) * t) * 0.22 * env(t, d, 0.01, 0.1)
  end)

  sources.step = makeSound(0.07, function(t, d)
    local n = (love.math.noise(t * 40, 1.7) - 0.5) * 2
    return n * 0.12 * env(t, d, 0.002, 0.05)
  end)

  sources.hoof = makeSound(0.09, function(t, d)
    local n = math.sin(2 * math.pi * 90 * t) * 0.2 + (love.math.noise(t * 55, 3.1) - 0.5) * 0.3
    return n * env(t, d, 0.002, 0.06)
  end)

  sources.whinny = makeSound(0.55, function(t, d)
    local f = 420 + math.sin(t * 18) * 80 + t * 160
    local s = math.sin(2 * math.pi * f * t) * 0.16
    s = s + math.sin(2 * math.pi * f * 2.01 * t) * 0.05
    return s * env(t, d, 0.04, 0.18)
  end)

  sources.brush = makeSound(0.08, function(t, d)
    local n = (love.math.noise(t * 90, 8.2) - 0.5) * 2
    return n * 0.08 * env(t, d, 0.004, 0.05)
  end)

  sources.coin = makeSound(0.16, function(t, d)
    local s = math.sin(2 * math.pi * 880 * t) * 0.12 + math.sin(2 * math.pi * 1320 * t) * 0.08
    return s * env(t, d, 0.005, 0.1)
  end)

  sources.beat = makeSound(0.05, function(t, d)
    return math.sin(2 * math.pi * 640 * t) * 0.12 * env(t, d, 0.002, 0.03)
  end)

  sources.bird = makeSound(0.14, function(t, d)
    local f = 1400 + math.sin(t * 40) * 300
    return math.sin(2 * math.pi * f * t) * 0.05 * env(t, d, 0.01, 0.06)
  end)
end

function Audio.play(name, vol, pitch)
  if not enabled then return end
  local src = sources[name]
  if not src then return end
  local inst = src:clone()
  inst:setVolume(vol or 0.7)
  if pitch then inst:setPitch(pitch) end
  inst:play()
end

function Audio.toggle()
  enabled = not enabled
  return enabled
end

function Audio.isEnabled()
  return enabled
end

return Audio
