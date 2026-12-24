local Util = require("game.util")
local Palette = require("game.palette")
local Render = require("game.render")
local Audio = require("game.audio")

local Mini = {}
local state = nil

local function W() return love.graphics.getWidth() end
local function H() return love.graphics.getHeight() end

local function panel(title, subtitle)
  local w, h = W(), H()
  love.graphics.setColor(0.08, 0.07, 0.06, 0.55)
  love.graphics.rectangle("fill", 0, 0, w, h)
  love.graphics.setColor(0.20, 0.16, 0.12, 0.96)
  love.graphics.rectangle("fill", 40, 36, w - 80, h - 72, 12, 12)
  love.graphics.setColor(0.72, 0.58, 0.36, 0.8)
  love.graphics.rectangle("line", 40, 36, w - 80, h - 72, 12, 12)
  love.graphics.setColor(Palette.uiGold)
  love.graphics.print(title, 64, 52)
  love.graphics.setColor(Palette.uiDim)
  love.graphics.print(subtitle or "", 64, 74)
end

local function horseStage(horse, x, y, scale, time)
  love.graphics.setColor(0.78, 0.70, 0.52, 0.18)
  love.graphics.ellipse("fill", x, y + 8, 70 * scale * 0.35, 22 * scale * 0.35)
  Render.horse(horse, time, { sx = x, sy = y, scale = scale, noPips = true })
end

local function bar(x, y, w, h, t, col)
  love.graphics.setColor(0.1, 0.09, 0.08, 0.9)
  love.graphics.rectangle("fill", x, y, w, h, 3, 3)
  love.graphics.setColor(col)
  love.graphics.rectangle("fill", x, y, w * Util.clamp(t, 0, 1), h, 3, 3)
end

local function finish(score, label)
  state.done = true
  state.score = Util.clamp(score, 0, 1)
  state.resultLabel = label
  if state.score >= 0.55 then
    Audio.play("ok", 0.7)
  else
    Audio.play("bad", 0.6)
  end
end

-- GROOM -----------------------------------------------------------------
local function startGroom(ctx)
  local spots = {}
  local n = 8 + math.floor((1 - (ctx.horse.clean or 0.5)) * 6)
  for i = 1, n do
    spots[i] = {
      x = 0.28 + love.math.random() * 0.42,
      y = 0.38 + love.math.random() * 0.28,
      r = 16 + love.math.random() * 14,
      dirt = 1,
    }
  end
  state = {
    kind = "groom",
    ctx = ctx,
    spots = spots,
    brush = 0,
    time = 28,
    calm = ctx.horse.calm / 100,
    spook = 0,
    lastx = 0, lasty = 0,
    done = false,
  }
end

local function updateGroom(dt)
  state.time = state.time - dt
  state.spook = math.max(0, state.spook - dt * 0.4)
  local left = 0
  for i = 1, #state.spots do
    left = left + state.spots[i].dirt
  end
  if left <= 0.15 then
    finish(0.55 + 0.45 * (state.time / 28) * (1 - state.spook * 0.3), "Coat shines")
  elseif state.time <= 0 then
    local total = #state.spots
    finish(1 - left / total, "Grooming finished")
  end
end

local function drawGroom()
  local horse = state.ctx.horse
  panel("Groom " .. horse.name, "Drag the brush over dirty patches. Gentle strokes keep a nervous horse calm.")
  local cx, cy = W() * 0.5, H() * 0.58
  horseStage(horse, cx, cy, 5.4, love.timer.getTime())
  for i = 1, #state.spots do
    local s = state.spots[i]
    if s.dirt > 0.02 then
      love.graphics.setColor(0.28, 0.20, 0.10, 0.25 + s.dirt * 0.5)
      love.graphics.circle("fill", 40 + s.x * (W() - 80), 36 + s.y * (H() - 72), s.r)
    end
  end
  local mx, my = love.mouse.getPosition()
  love.graphics.setColor(0.85, 0.75, 0.45)
  love.graphics.circle("line", mx, my, 16)
  love.graphics.circle("fill", mx, my, 3)
  bar(64, H() - 78, 220, 12, state.time / 28, Palette.uiWarn)
  love.graphics.setColor(Palette.uiText)
  love.graphics.print("Time", 64, H() - 96)
  bar(W() - 300, H() - 78, 220, 12, 1 - state.spook, Palette.uiGood)
  love.graphics.print("Calm", W() - 300, H() - 96)
end

local function mouseGroom(x, y, down)
  if not down or state.done then return end
  local dx, dy = x - state.lastx, y - state.lasty
  local speed = math.sqrt(dx * dx + dy * dy)
  state.lastx, state.lasty = x, y
  if speed > 28 and state.calm < 0.5 then
    state.spook = Util.clamp(state.spook + 0.04, 0, 1)
  end
  for i = 1, #state.spots do
    local s = state.spots[i]
    local sx = 40 + s.x * (W() - 80)
    local sy = 36 + s.y * (H() - 72)
    if Util.dist(x, y, sx, sy) < s.r + 10 then
      s.dirt = math.max(0, s.dirt - 0.045)
      if love.math.random() < 0.2 then Audio.play("brush", 0.25) end
    end
  end
end

-- FEED ------------------------------------------------------------------
local function startFeed(ctx)
  state = {
    kind = "feed",
    ctx = ctx,
    hay = 0,
    grain = 0,
    targetHay = 0.55 + ctx.horse.strength * 0.03,
    targetGrain = 0.25 + ctx.horse.speed * 0.02,
    holding = nil,
    done = false,
    time = 22,
  }
end

local function updateFeed(dt)
  state.time = state.time - dt
  if state.time <= 0 and not state.done then
    local herr = math.abs(state.hay - state.targetHay)
    local gerr = math.abs(state.grain - state.targetGrain)
    finish(1 - (herr + gerr), "Feeding done")
  end
end

local function drawFeed()
  local horse = state.ctx.horse
  panel("Feed " .. horse.name, "Fill hay and grain close to the marks. Stronger horses want more hay; faster horses a bit more grain.")
  local cx = W() * 0.5
  horseStage(horse, cx, H() * 0.42, 4.2, love.timer.getTime())

  love.graphics.setColor(0.78, 0.66, 0.30)
  love.graphics.ellipse("fill", 170, H() - 210, 54, 30)
  love.graphics.setColor(Palette.uiText)
  love.graphics.print("Hay  (click)", 136, H() - 258)

  love.graphics.setColor(0.55, 0.40, 0.22)
  love.graphics.ellipse("fill", W() - 170, H() - 210, 50, 28)
  love.graphics.setColor(Palette.uiText)
  love.graphics.print("Grain  (click)", W() - 220, H() - 258)

  love.graphics.setColor(0.42, 0.43, 0.46)
  love.graphics.rectangle("fill", cx - 170, H() - 230, 80, 70, 4, 4)
  love.graphics.rectangle("fill", cx + 90, H() - 230, 80, 70, 4, 4)
  bar(cx - 170, H() - 250, 80, 12, state.hay, { 0.78, 0.66, 0.30 })
  bar(cx + 90, H() - 250, 80, 12, state.grain, { 0.55, 0.40, 0.22 })
  love.graphics.setColor(Palette.uiGold)
  love.graphics.rectangle("fill", cx - 170 + 80 * state.targetHay - 2, H() - 254, 4, 20)
  love.graphics.rectangle("fill", cx + 90 + 80 * state.targetGrain - 2, H() - 254, 4, 20)

  love.graphics.setColor(Palette.uiText)
  love.graphics.print("Hay bucket", cx - 170, H() - 152)
  love.graphics.print("Grain bucket", cx + 90, H() - 152)
  love.graphics.print("Click a pile, then a bucket. Right-click a bucket to scoop some out. Enter to finish.", 64, H() - 96)

  if state.holding then
    local mx, my = love.mouse.getPosition()
    if state.holding == "hay" then
      love.graphics.setColor(0.78, 0.66, 0.30)
    else
      love.graphics.setColor(0.55, 0.40, 0.22)
    end
    love.graphics.circle("fill", mx, my, 10)
  end
  bar(64, H() - 70, 200, 10, state.time / 22, Palette.uiWarn)
end

local function mouseFeed(x, y, button)
  if state.done then return end
  local cx = W() * 0.5
  if button == 1 then
    if Util.dist(x, y, 170, H() - 210) < 54 then
      state.holding = "hay"
      Audio.play("click", 0.4)
    elseif Util.dist(x, y, W() - 170, H() - 210) < 50 then
      state.holding = "grain"
      Audio.play("click", 0.4)
    elseif Util.pointInRect(x, y, cx - 170, H() - 230, 80, 70) and state.holding == "hay" then
      state.hay = Util.clamp(state.hay + 0.12, 0, 1)
      state.holding = nil
      Audio.play("ok", 0.3)
    elseif Util.pointInRect(x, y, cx + 90, H() - 230, 80, 70) and state.holding == "grain" then
      state.grain = Util.clamp(state.grain + 0.12, 0, 1)
      state.holding = nil
      Audio.play("ok", 0.3)
    end
  elseif button == 2 then
    if Util.pointInRect(x, y, cx - 170, H() - 230, 80, 70) then
      state.hay = Util.clamp(state.hay - 0.1, 0, 1)
    elseif Util.pointInRect(x, y, cx + 90, H() - 230, 80, 70) then
      state.grain = Util.clamp(state.grain - 0.1, 0, 1)
    end
  end
end

local function keyFeed(key)
  if key == "return" or key == "space" then
    local herr = math.abs(state.hay - state.targetHay)
    local gerr = math.abs(state.grain - state.targetGrain)
    finish(Util.clamp(1 - (herr * 1.3 + gerr * 1.3), 0, 1), "Fed " .. state.ctx.horse.name)
  end
end

-- MUCK ------------------------------------------------------------------
local function startMuck(ctx)
  local piles = {}
  local n = 6 + math.floor((ctx.stall.dirty or 0.5) * 8)
  for i = 1, n do
    piles[i] = {
      x = 0.22 + love.math.random() * 0.5,
      y = 0.38 + love.math.random() * 0.4,
      taken = false,
    }
  end
  state = {
    kind = "muck",
    ctx = ctx,
    piles = piles,
    carrying = false,
    dumped = 0,
    done = false,
    time = 26,
  }
end

local function updateMuck(dt)
  state.time = state.time - dt
  local left = 0
  for i = 1, #state.piles do
    if not state.piles[i].taken then left = left + 1 end
  end
  if left == 0 and not state.carrying then
    finish(0.6 + 0.4 * (state.time / 26), "Stall cleaned")
  elseif state.time <= 0 then
    finish(1 - left / #state.piles, "Mucking done")
  end
end

local function drawMuck()
  panel("Muck out the stall", "Click a pile to lift it, then click the wheelbarrow. Keep the stall fresh for the horse.")
  -- stall floor
  love.graphics.setColor(0.62, 0.52, 0.30)
  love.graphics.rectangle("fill", 120, 130, W() - 280, H() - 260, 8, 8)
  love.graphics.setColor(0.50, 0.38, 0.22)
  love.graphics.rectangle("line", 120, 130, W() - 280, H() - 260, 8, 8)
  for i = 1, #state.piles do
    local p = state.piles[i]
    if not p.taken then
      local px = 120 + p.x * (W() - 280)
      local py = 130 + p.y * (H() - 260)
      love.graphics.setColor(0.32, 0.22, 0.12)
      love.graphics.ellipse("fill", px, py, 16, 10)
      love.graphics.setColor(0.40, 0.30, 0.16)
      love.graphics.ellipse("fill", px + 4, py - 3, 8, 5)
    end
  end
  -- barrow
  local bx, by = W() - 140, H() * 0.55
  love.graphics.setColor(0.45, 0.32, 0.18)
  love.graphics.polygon("fill", bx - 36, by - 20, bx + 30, by - 20, bx + 22, by + 16, bx - 28, by + 16)
  love.graphics.setColor(0.12, 0.12, 0.12)
  love.graphics.circle("fill", bx + 28, by + 18, 10)
  love.graphics.setColor(Palette.uiText)
  love.graphics.print("Wheelbarrow", bx - 40, by + 32)

  if state.carrying then
    local mx, my = love.mouse.getPosition()
    love.graphics.setColor(0.32, 0.22, 0.12)
    love.graphics.ellipse("fill", mx, my, 14, 9)
  end
  bar(64, H() - 70, 200, 10, state.time / 26, Palette.uiWarn)
end

local function mouseMuck(x, y)
  if state.done then return end
  local bx, by = W() - 140, H() * 0.55
  if state.carrying then
    if Util.dist(x, y, bx, by) < 50 then
      state.carrying = false
      state.dumped = state.dumped + 1
      Audio.play("ok", 0.35)
    end
    return
  end
  for i = 1, #state.piles do
    local p = state.piles[i]
    if not p.taken then
      local px = 120 + p.x * (W() - 280)
      local py = 130 + p.y * (H() - 260)
      if Util.dist(x, y, px, py) < 20 then
        p.taken = true
        state.carrying = true
        Audio.play("click", 0.4)
        return
      end
    end
  end
end

-- WATER -----------------------------------------------------------------
local function startWater(ctx)
  state = {
    kind = "water",
    ctx = ctx,
    fill = ctx.trough and (ctx.trough.water or 0) or 0,
    pump = 0,
    done = false,
    time = 16,
  }
end

local function updateWater(dt)
  state.time = state.time - dt
  state.pump = math.max(0, state.pump - dt * 0.8)
  if state.fill >= 0.98 then
    finish(0.7 + 0.3 * (state.time / 16), "Trough filled")
  elseif state.time <= 0 then
    finish(state.fill, "Watering done")
  end
end

local function drawWater()
  panel("Fill the water trough", "Press Space or click the pump handle in rhythm. Horses drink better from a full trough.")
  local cx, cy = W() * 0.5, H() * 0.55
  love.graphics.setColor(0.38, 0.40, 0.42)
  love.graphics.rectangle("fill", cx - 180, cy - 80, 36, 140)
  local handleY = cy - 70 + state.pump * 40
  love.graphics.setColor(0.55, 0.42, 0.28)
  love.graphics.rectangle("fill", cx - 190, handleY, 70, 12, 3, 3)
  love.graphics.setColor(0.40, 0.38, 0.36)
  love.graphics.polygon("fill", cx - 40, cy + 10, cx + 160, cy + 10, cx + 140, cy + 50, cx - 20, cy + 50)
  local waterH = 28 * state.fill
  love.graphics.setColor(Palette.water)
  love.graphics.rectangle("fill", cx - 28, cy + 42 - waterH, 176, waterH)
  bar(cx - 40, cy + 70, 200, 12, state.fill, Palette.water)
  love.graphics.setColor(Palette.uiText)
  love.graphics.print("Space / click pump", cx - 180, cy + 80)
  bar(64, H() - 70, 200, 10, state.time / 16, Palette.uiWarn)
end

local function pumpStroke()
  if state.done then return end
  state.pump = 1
  state.fill = Util.clamp(state.fill + 0.08, 0, 1)
  Audio.play("click", 0.45, 0.8)
end

-- HOOVES ----------------------------------------------------------------
local function startHooves(ctx)
  local debris = {}
  for i = 1, 7 do
    debris[i] = {
      a = (i / 7) * math.pi * 2 + love.math.random() * 0.4,
      r = 34 + love.math.random() * 22,
      gone = false,
    }
  end
  state = {
    kind = "hooves",
    ctx = ctx,
    debris = debris,
    flinch = 0,
    done = false,
    time = 20,
    hits = 0,
  }
end

local function updateHooves(dt)
  state.time = state.time - dt
  state.flinch = math.max(0, state.flinch - dt)
  local left = 0
  for i = 1, #state.debris do
    if not state.debris[i].gone then left = left + 1 end
  end
  if left == 0 then
    finish(Util.clamp(0.9 - state.hits * 0.08, 0.2, 1), "Hooves picked clean")
  elseif state.time <= 0 then
    finish(1 - left / #state.debris, "Hoof care done")
  end
end

local function drawHooves()
  panel("Pick " .. state.ctx.horse.name .. "'s hooves", "Click the stones and packed dirt. Avoid the sensitive frog in the center.")
  local cx, cy = W() * 0.52, H() * 0.55
  local shake = state.flinch > 0 and (love.math.random() - 0.5) * 8 or 0
  cx = cx + shake
  love.graphics.setColor(0.22, 0.18, 0.14)
  love.graphics.ellipse("fill", cx, cy, 120, 145)
  love.graphics.setColor(0.50, 0.42, 0.32)
  love.graphics.ellipse("fill", cx, cy, 96, 118)
  love.graphics.setColor(0.55, 0.32, 0.30)
  love.graphics.polygon("fill", cx, cy - 20, cx + 18, cy + 30, cx - 18, cy + 30)
  love.graphics.setColor(Palette.uiDim)
  love.graphics.print("frog", cx - 12, cy + 4)
  for i = 1, #state.debris do
    local d = state.debris[i]
    if not d.gone then
      local x = cx + math.cos(d.a) * d.r
      local y = cy + math.sin(d.a) * d.r * 1.15
      love.graphics.setColor(0.30, 0.24, 0.18)
      love.graphics.circle("fill", x, y, 7)
    end
  end
  bar(64, H() - 70, 200, 10, state.time / 20, Palette.uiWarn)
end

local function mouseHooves(x, y)
  if state.done then return end
  local cx, cy = W() * 0.52, H() * 0.55
  if Util.dist(x, y, cx, cy + 8) < 22 then
    state.flinch = 0.35
    state.hits = state.hits + 1
    Audio.play("whinny", 0.45)
    return
  end
  for i = 1, #state.debris do
    local d = state.debris[i]
    if not d.gone then
      local dx = cx + math.cos(d.a) * d.r
      local dy = cy + math.sin(d.a) * d.r * 1.15
      if Util.dist(x, y, dx, dy) < 12 then
        d.gone = true
        Audio.play("click", 0.4)
        return
      end
    end
  end
end

-- LESSON RHYTHM (walk / trot) -------------------------------------------
local function startRhythm(ctx, gait)
  local bpm = gait == "walk" and 70 or (gait == "trot" and 108 or 96)
  if ctx.horse.temper.id == "spirited" then bpm = bpm + 8 end
  if ctx.horse.temper.id == "nervous" then bpm = bpm + love.math.random(-6, 10) end
  local beats = gait == "walk" and 12 or 16
  local window = 0.18 + ctx.kid.skill / 400 + ctx.horse.calm / 800
  state = {
    kind = "rhythm",
    gait = gait,
    ctx = ctx,
    bpm = bpm,
    beats = beats,
    window = window,
    t = 0,
    nextBeat = 1.2,
    beatIndex = 0,
    hits = 0,
    misses = 0,
    flash = 0,
    judged = {},
    done = false,
    scroll = {},
  }
  for i = 1, beats do
    state.scroll[i] = { t = 1.2 + (i - 1) * (60 / bpm), hit = false, miss = false }
  end
end

local function updateRhythm(dt)
  state.t = state.t + dt
  state.flash = math.max(0, state.flash - dt * 4)
  local interval = 60 / state.bpm
  while state.beatIndex < state.beats and state.t >= state.scroll[state.beatIndex + 1].t + state.window do
    local b = state.scroll[state.beatIndex + 1]
    if not b.hit then
      b.miss = true
      state.misses = state.misses + 1
    end
    state.beatIndex = state.beatIndex + 1
  end
  if state.beatIndex >= state.beats and state.t > state.scroll[state.beats].t + 0.6 then
    local acc = state.hits / state.beats
    finish(acc, acc > 0.8 and "Beautiful rhythm" or "Lesson complete")
  end
  -- metronome click
  for i = 1, #state.scroll do
    local b = state.scroll[i]
    if not b.clicked and state.t >= b.t then
      b.clicked = true
      Audio.play("beat", 0.35, state.gait == "trot" and 1.1 or 0.9)
    end
  end
end

local function drawRhythm()
  local kid, horse = state.ctx.kid, state.ctx.horse
  local title = (state.gait == "walk" and "Walking lesson" or "Trot lesson") .. "  ·  " .. kid.name
  panel(title, "Press Space on the beat. " .. horse.name .. " is " .. horse.temper.label:lower() .. ", which changes the feel of the gait.")
  local ground = H() * 0.62
  love.graphics.setColor(0.70, 0.60, 0.40)
  love.graphics.rectangle("fill", 80, ground, W() - 160, 40)
  horse.saddled = true
  horse.rider = kid
  horse.moving = true
  horse.gait = state.gait == "walk" and 6 or 10
  horseStage(horse, W() * 0.45, ground + 10, 4.4, state.t)
  horse.rider = nil
  horse.moving = false

  -- beat lane
  local laneY = H() - 150
  love.graphics.setColor(0.12, 0.10, 0.08)
  love.graphics.rectangle("fill", 80, laneY, W() - 160, 36, 6, 6)
  local hitX = 180
  love.graphics.setColor(Palette.uiGold)
  love.graphics.rectangle("fill", hitX - 3, laneY - 6, 6, 48)
  local speed = 180
  for i = 1, #state.scroll do
    local b = state.scroll[i]
    local x = hitX + (b.t - state.t) * speed
    if x > 70 and x < W() - 80 then
      if b.hit then
        love.graphics.setColor(Palette.uiGood)
      elseif b.miss then
        love.graphics.setColor(Palette.uiBad)
      else
        love.graphics.setColor(0.9, 0.85, 0.7)
      end
      love.graphics.circle("fill", x, laneY + 18, 10)
    end
  end
  love.graphics.setColor(Palette.uiText)
  love.graphics.print(string.format("Hits %d / %d", state.hits, state.beats), 80, laneY - 36)
  if state.flash > 0 then
    love.graphics.setColor(1, 1, 1, state.flash)
    love.graphics.print("Good", hitX + 16, laneY - 36)
  end
end

local function keyRhythm(key)
  if key ~= "space" and key ~= "return" then return end
  if state.done then return end
  local best, bestD = nil, 999
  for i = 1, #state.scroll do
    local b = state.scroll[i]
    if not b.hit and not b.miss then
      local d = math.abs(b.t - state.t)
      if d < bestD then best, bestD = b, d end
    end
  end
  if best and bestD <= state.window then
    best.hit = true
    state.hits = state.hits + 1
    state.flash = 1
    Audio.play("hoof", 0.5)
  else
    state.misses = state.misses + 1
    Audio.play("bad", 0.25)
  end
end

-- GALLOP / JUMP ---------------------------------------------------------
local function startRide(ctx, mode)
  local obstacles = {}
  local n = mode == "jump" and 8 or 6
  for i = 1, n do
    obstacles[i] = {
      x = 1.2 + i * 0.85,
      kind = (mode == "jump" or i % 3 == 0) and "jump" or "pole",
      done = false,
      hit = false,
    }
  end
  state = {
    kind = "ride",
    mode = mode,
    ctx = ctx,
    balance = 0,
    speed = 0.35 + ctx.horse.speed * 0.03,
    dist = 0,
    obstacles = obstacles,
    prompt = nil,
    spook = 0,
    done = false,
    time = 0,
    scoreBits = 0,
    maxBits = n,
    falls = 0,
  }
end

local function updateRide(dt)
  local horse = state.ctx.horse
  state.time = state.time + dt
  state.dist = state.dist + state.speed * dt
  local drift = (0.55 - horse.calm / 200) * dt
  state.balance = state.balance + (love.math.random() - 0.5) * drift * 8
  if horse.temper.id == "nervous" and love.math.random() < dt * 0.25 then
    state.spook = 0.8
    state.balance = state.balance + (love.math.random() - 0.5) * 0.6
  end
  state.spook = math.max(0, state.spook - dt)
  -- auto recenter a little with skill
  state.balance = state.balance * (1 - dt * (0.15 + state.ctx.kid.skill / 200))

  if love.keyboard.isDown("a", "left") then state.balance = state.balance - dt * 1.4 end
  if love.keyboard.isDown("d", "right") then state.balance = state.balance + dt * 1.4 end

  if math.abs(state.balance) > 1 then
    state.falls = state.falls + 1
    state.balance = 0
    Audio.play("bad", 0.5)
    if state.falls >= 3 then
      finish(0.2, "Tumbled off")
      return
    end
  end

  state.prompt = nil
  for i = 1, #state.obstacles do
    local o = state.obstacles[i]
    local dx = o.x - state.dist
    if not o.done and dx < 0.18 and dx > -0.05 then
      state.prompt = o
    end
    if not o.done and dx < -0.12 then
      o.done = true
      o.hit = true
      Audio.play("bad", 0.4)
    end
  end

  local last = state.obstacles[#state.obstacles]
  if state.dist > last.x + 0.6 then
    local cleared = 0
    for i = 1, #state.obstacles do
      if state.obstacles[i].done and not state.obstacles[i].hit then
        cleared = cleared + 1
      end
    end
    local bal = 1 - math.min(1, math.abs(state.balance))
    finish((cleared / #state.obstacles) * 0.75 + bal * 0.25 - state.falls * 0.1, "Ride complete")
  end
end

local function drawRide()
  local kid, horse = state.ctx.kid, state.ctx.horse
  local title = (state.mode == "jump" and "Jumping lesson" or "Gallop lesson") .. "  ·  " .. kid.name
  panel(title, "A/D or arrows to keep balance. Space to clear poles and jumps when the prompt flashes.")
  local ground = H() * 0.64
  love.graphics.setColor(0.70, 0.60, 0.40)
  love.graphics.rectangle("fill", 70, ground, W() - 140, 50)

  -- scrolling obstacles
  for i = 1, #state.obstacles do
    local o = state.obstacles[i]
    local x = W() * 0.42 + (o.x - state.dist) * 280
    if x > 60 and x < W() - 60 then
      if o.kind == "jump" then
        love.graphics.setColor(0.85, 0.85, 0.82)
        love.graphics.rectangle("fill", x - 16, ground - 36, 6, 36)
        love.graphics.rectangle("fill", x + 12, ground - 36, 6, 36)
        love.graphics.setColor(0.78, 0.22, 0.20)
        love.graphics.rectangle("fill", x - 16, ground - 30, 34, 6)
      else
        love.graphics.setColor(0.9, 0.9, 0.88)
        love.graphics.rectangle("fill", x - 18, ground - 10, 36, 5)
      end
    end
  end

  horse.saddled = true
  horse.rider = kid
  horse.moving = true
  horse.gait = 12
  local bob = math.sin(state.time * 10) * 4
  horseStage(horse, W() * 0.40, ground + 8 + bob, 4.3, state.time)
  horse.rider = nil
  horse.moving = false

  -- balance meter
  local mx, my, mw = W() * 0.5 - 140, 110, 280
  love.graphics.setColor(0.1, 0.09, 0.08)
  love.graphics.rectangle("fill", mx, my, mw, 16, 4, 4)
  love.graphics.setColor(Palette.uiGood)
  love.graphics.rectangle("fill", mx + mw * 0.35, my, mw * 0.3, 16)
  local nx = mx + mw * 0.5 + state.balance * mw * 0.45
  love.graphics.setColor(Palette.uiGold)
  love.graphics.polygon("fill", nx, my - 6, nx + 7, my + 20, nx - 7, my + 20)

  if state.prompt then
    love.graphics.setColor(Palette.uiGold)
    love.graphics.print("SPACE!", W() * 0.5 - 24, ground - 80)
  end
  if state.spook > 0 then
    love.graphics.setColor(Palette.uiBad)
    love.graphics.print(horse.name .. " spooked!", W() * 0.5 - 50, 140)
  end
  love.graphics.setColor(Palette.uiText)
  love.graphics.print("Falls: " .. state.falls, 80, H() - 90)
end

local function keyRide(key)
  if key ~= "space" then return end
  local o = state.prompt
  if o and not o.done then
    o.done = true
    o.hit = false
    Audio.play("hoof", 0.55, 1.2)
    state.scoreBits = state.scoreBits + 1
  end
end

-- Public API ------------------------------------------------------------
function Mini.start(kind, ctx)
  if kind == "groom" then startGroom(ctx)
  elseif kind == "feed" then startFeed(ctx)
  elseif kind == "muck" then startMuck(ctx)
  elseif kind == "water" or kind == "pump" then startWater(ctx)
  elseif kind == "hooves" then startHooves(ctx)
  elseif kind == "walk" then startRhythm(ctx, "walk")
  elseif kind == "trot" then startRhythm(ctx, "trot")
  elseif kind == "gallop" then startRide(ctx, "gallop")
  elseif kind == "jump" then startRide(ctx, "jump")
  else
    startGroom(ctx)
  end
  Audio.play("click", 0.5)
end

function Mini.active()
  return state ~= nil
end

function Mini.done()
  return state and state.done
end

function Mini.result()
  if not state then return nil end
  return {
    kind = state.kind,
    gait = state.gait,
    mode = state.mode,
    score = state.score or 0,
    label = state.resultLabel or "",
    ctx = state.ctx,
  }
end

function Mini.close()
  state = nil
end

function Mini.update(dt)
  if not state or state.done then return end
  if state.kind == "groom" then updateGroom(dt)
  elseif state.kind == "feed" then updateFeed(dt)
  elseif state.kind == "muck" then updateMuck(dt)
  elseif state.kind == "water" then updateWater(dt)
  elseif state.kind == "hooves" then updateHooves(dt)
  elseif state.kind == "rhythm" then updateRhythm(dt)
  elseif state.kind == "ride" then updateRide(dt)
  end
end

function Mini.draw()
  if not state then return end
  if state.kind == "groom" then drawGroom()
  elseif state.kind == "feed" then drawFeed()
  elseif state.kind == "muck" then drawMuck()
  elseif state.kind == "water" then drawWater()
  elseif state.kind == "hooves" then drawHooves()
  elseif state.kind == "rhythm" then drawRhythm()
  elseif state.kind == "ride" then drawRide()
  end

  if state.done then
    local w, h = W(), H()
    love.graphics.setColor(0, 0, 0, 0.45)
    love.graphics.rectangle("fill", 0, 0, w, h)
    love.graphics.setColor(0.16, 0.13, 0.10, 0.96)
    love.graphics.rectangle("fill", w * 0.5 - 180, h * 0.5 - 80, 360, 160, 10, 10)
    love.graphics.setColor(Palette.uiGold)
    love.graphics.printf(state.resultLabel or "Done", w * 0.5 - 160, h * 0.5 - 56, 320, "center")
    love.graphics.setColor(Palette.uiText)
    love.graphics.printf(string.format("Score  %d%%", math.floor((state.score or 0) * 100)), w * 0.5 - 160, h * 0.5 - 20, 320, "center")
    love.graphics.setColor(Palette.uiDim)
    love.graphics.printf("Press Enter or click to continue", w * 0.5 - 160, h * 0.5 + 24, 320, "center")
  end
end

function Mini.mousepressed(x, y, button)
  if not state then return end
  if state.done then return "close" end
  if state.kind == "groom" then mouseGroom(x, y, true)
  elseif state.kind == "feed" then mouseFeed(x, y, button)
  elseif state.kind == "muck" then mouseMuck(x, y)
  elseif state.kind == "water" then pumpStroke()
  elseif state.kind == "hooves" then mouseHooves(x, y)
  end
end

function Mini.mousemoved(x, y)
  if not state or state.done then return end
  if state.kind == "groom" and love.mouse.isDown(1) then
    mouseGroom(x, y, true)
  end
end

function Mini.keypressed(key)
  if not state then return end
  if state.done and (key == "return" or key == "space" or key == "escape") then
    return "close"
  end
  if key == "escape" then
    finish(0.25, "Stopped early")
    return
  end
  if state.kind == "feed" then keyFeed(key)
  elseif state.kind == "water" and key == "space" then pumpStroke()
  elseif state.kind == "rhythm" then keyRhythm(key)
  elseif state.kind == "ride" then keyRide(key)
  end
end

return Mini
