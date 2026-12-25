local Util = require("game.util")
local Path = require("game.path")
local Audio = require("game.audio")

local Sim = {}

local function tileOf(e)
  return math.floor(e.x), math.floor(e.y)
end

function Sim.setPath(world, entity, tx, ty, opts)
  local sx, sy = tileOf(entity)
  local path = Path.find(world, sx, sy, math.floor(tx), math.floor(ty), opts)
  entity.path = path
  entity.pathIndex = 1
  entity.moving = path ~= nil
  return path ~= nil
end

function Sim.tryMove(world, entity, dx, dy, radius)
  radius = radius or 0.28
  local nx, ny = entity.x + dx, entity.y + dy
  local function blocked(x, y)
    local samples = {
      { x, y },
      { x + radius, y }, { x - radius, y },
      { x, y + radius }, { x, y - radius },
    }
    for i = 1, #samples do
      local tx, ty = math.floor(samples[i][1]), math.floor(samples[i][2])
      if not world:walkable(tx, ty, { gates = true }) then
        return true
      end
    end
    return false
  end
  if not blocked(nx, entity.y) then entity.x = nx end
  if not blocked(entity.x, ny) then entity.y = ny end
  entity.x = Util.clamp(entity.x, 1.2, world.w - 1.2)
  entity.y = Util.clamp(entity.y, 1.2, world.h - 1.2)
end

function Sim.updatePlayer(game, dt)
  local p = game.player
  local mx, my = 0, 0
  if love.keyboard.isDown("w", "up") then my = my - 1 end
  if love.keyboard.isDown("s", "down") then my = my + 1 end
  if love.keyboard.isDown("a", "left") then mx = mx - 1 end
  if love.keyboard.isDown("d", "right") then mx = mx + 1 end

  p.moving = false
  if mx ~= 0 or my ~= 0 then
    -- screen-relative to world: up on screen is (-1,-1) in iso world? 
    -- W should walk "up" the screen.
    -- screen: sx=(x-y), sy=(x+y)
    -- screen dir (mx, my) with my negative = up
    -- We want dsx = mx, dsy = my
    -- dsx = dx - dy, dsy = dx + dy  (ignoring tile scale ratio roughly)
    -- dx = (dsx + dsy)/2, dy = (dsy - dsx)/2
    local dx = (mx + my) * 0.5
    local dy = (my - mx) * 0.5
    local ndx, ndy = Util.norm(dx, dy)
    local speed = (love.keyboard.isDown("lshift", "rshift") and 6.2 or 3.8)
    Sim.tryMove(game.world, p, ndx * speed * dt, ndy * speed * dt, 0.26)
    p.facing = mx ~= 0 and (mx > 0 and 1 or -1) or p.facing
    p.dirx, p.diry = ndx, ndy
    p.moving = true
    p.stepTimer = (p.stepTimer or 0) + dt
    if p.stepTimer > 0.32 then
      p.stepTimer = 0
      Audio.play("step", 0.25, 0.9 + love.math.random() * 0.2)
    end
  end

  if game.ledHorse then
    local h = game.ledHorse
    local tx = p.x - (p.dirx or 0) * 1.1
    local ty = p.y - (p.diry or 0) * 1.1
    local d = Util.dist(h.x, h.y, p.x, p.y)
    if d > 1.15 then
      local nx, ny = Util.norm(p.x - h.x, p.y - h.y)
      local spd = 3.4 + h.speed * 0.08
      h.x = h.x + nx * spd * dt
      h.y = h.y + ny * spd * dt
      h.facing = nx >= 0 and 1 or -1
      h.moving = true
      h.gait = 7
    else
      h.moving = false
      h.gait = 2
    end
    h.x = Util.clamp(h.x, 1.2, game.world.w - 1.2)
    h.y = Util.clamp(h.y, 1.2, game.world.h - 1.2)
  end
end

local function wanderTarget(world, horse)
  if horse.home == "stable" and horse.stallId then
    local stall = world.stalls[horse.stallId]
    if stall then
      local cx, cy = world:stallCenter(stall)
      return cx + world.rng:range(-0.4, 0.4), cy + world.rng:range(-0.4, 0.4)
    end
  end
  return world:randomInZone(horse.home or "yard")
end

function Sim.updateHorses(game, dt)
  local world = game.world
  for i = 1, #game.horses do
    local h = game.horses[i]
    if h.hidden or h.led or h.rider then
      -- controlled elsewhere
    else
      h.hunger = Util.clamp(h.hunger + dt * 0.0045, 0, 1)
      h.thirst = Util.clamp(h.thirst + dt * 0.005, 0, 1)
      h.clean = Util.clamp(h.clean - dt * 0.0022, 0, 1)
      h.hooves = Util.clamp((h.hooves or 0.8) - dt * 0.0018, 0, 1)
      h.energy = Util.clamp(h.energy + dt * 0.0015, 0, 1)
      local unhappy = 0
      if h.hunger > 0.75 then unhappy = unhappy + 0.01 end
      if h.thirst > 0.75 then unhappy = unhappy + 0.01 end
      if h.clean < 0.3 then unhappy = unhappy + 0.008 end
      h.happiness = Util.clamp(h.happiness - unhappy * dt + dt * 0.002, 0, 1)

      if h.claimedBy then
        -- stand while a helper is coming or working
        if not h.path then
          h.moving = false
          h.gait = 2
        else
          Path.follow(h, dt, 1.1)
        end
      elseif h.path then
        local done = Path.follow(h, dt, 1.3 + h.speed * 0.05)
        h.gait = 6
        if done then
          h.wanderTimer = 1.5 + love.math.random() * 3
        end
      else
        h.moving = false
        h.gait = 2
        h.wanderTimer = h.wanderTimer - dt
        if h.wanderTimer <= 0 then
          -- seek water if thirsty
          if h.thirst > 0.55 then
            local trough = world:nearestObject(h.x, h.y, "trough", 40)
            if trough then
              Sim.setPath(world, h, trough.x, trough.y, { gates = true })
              h.state = "drink"
            end
          else
            local tx, ty = wanderTarget(world, h)
            Sim.setPath(world, h, tx, ty, { gates = true })
            h.state = "wander"
          end
          h.wanderTimer = 3 + love.math.random() * 4
        end
      end

      if h.state == "drink" and not h.claimedBy then
        local trough = world:nearestObject(h.x, h.y, "trough", 1.3)
        if trough and (trough.water or 0) > 0.05 then
          h.thirst = Util.clamp(h.thirst - dt * 0.25, 0, 1)
          trough.water = Util.clamp(trough.water - dt * 0.04, 0, 1)
          h.moving = false
          if h.thirst < 0.2 then h.state = "idle" end
        end
      end
    end
  end

  -- stalls get dirtier if occupied
  for i = 1, #world.stalls do
    local s = world.stalls[i]
    if s.horseId then
      s.dirty = Util.clamp(s.dirty + dt * 0.003, 0, 1)
    end
  end
end

function Sim.updateKids(game, dt)
  local world = game.world
  local hour = game.hour

  for i = 1, #game.kids do
    local k = game.kids[i]
    if k.state == "gone" then
      -- skip
    elseif k.mounted then
      -- follows horse rider
    else
      if k.path then
        Path.follow(k, dt, 2.4)
      else
        k.moving = false
      end

      if k.state == "arriving" and not k.path then
        local desk = world.spawn.register
        if Sim.setPath(world, k, desk.x + (i % 3) * 0.7 - 0.7, desk.y + math.floor((i - 1) / 3) * 0.6, { gates = true }) then
          k.state = "to_register"
        end
      elseif k.state == "to_register" and not k.path then
        k.state = "registering"
      elseif k.state == "registering" then
        k.patience = k.patience - dt * 0.003
        if k.patience < 0.25 then k.mood = math.max(0.2, k.mood - dt * 0.015) end
        if hour >= 17.2 then
          k.state = "leaving"
          Sim.setPath(world, k, world.spawn.kids.x, world.spawn.kids.y, { gates = true })
        end
      elseif k.state == "to_class" and not k.path then
        local wait = world.spawn.classWait
        if Util.dist(k.x, k.y, wait.x, wait.y) < 3.2 then
          k.state = "in_class"
        else
          Sim.setPath(world, k, wait.x, wait.y, { gates = true })
        end
      elseif k.state == "in_class" then
        if hour >= 17.2 then
          k.state = "leaving"
          Sim.setPath(world, k, world.spawn.kids.x, world.spawn.kids.y, { gates = true })
        end
      elseif k.state == "to_arena" and not k.path then
        local arena = world.spawn.arena
        if Util.dist(k.x, k.y, arena.x, arena.y) < 6 then
          k.state = "ready"
        else
          Sim.setPath(world, k, arena.x, arena.y + 3, { gates = true })
        end
      elseif k.state == "waiting" then
        if hour >= 17.2 then
          k.state = "leaving"
          Sim.setPath(world, k, world.spawn.kids.x, world.spawn.kids.y, { gates = true })
        end
      elseif k.state == "leaving" and not k.path then
        k.state = "gone"
      end
    end
  end
end

function Sim.nearestHorse(game, x, y, maxDist)
  maxDist = maxDist or 1.8
  local best, bestD = nil, maxDist
  for i = 1, #game.horses do
    local h = game.horses[i]
    if not h.hidden then
      local d = Util.dist(x, y, h.x, h.y)
      if d < bestD then best, bestD = h, d end
    end
  end
  return best, bestD
end

function Sim.nearestKid(game, x, y, maxDist)
  maxDist = maxDist or 1.7
  local best, bestD = nil, maxDist
  for i = 1, #game.kids do
    local k = game.kids[i]
    if k.state ~= "gone" and not k.mounted then
      local d = Util.dist(x, y, k.x, k.y)
      if d < bestD then best, bestD = k, d end
    end
  end
  return best, bestD
end

function Sim.hover(game, mx, my)
  local wx, wy = game.camera:screenToWorld(mx, my)
  game.hoverTile = { x = math.floor(wx), y = math.floor(wy) }
  local horse = Sim.nearestHorse(game, wx, wy, 1.1)
  if horse then
    game.hover = { kind = "horse", id = horse.id, ref = horse }
    return
  end
  local kid = Sim.nearestKid(game, wx, wy, 1.0)
  if kid then
    game.hover = { kind = "kid", id = kid.id, ref = kid }
    return
  end
  local Helpers = require("game.helpers")
  local helper = Helpers.find(game, wx, wy, 1.0)
  if helper then
    game.hover = { kind = "helper", id = helper.id, ref = helper }
    return
  end
  game.hover = nil
end

function Sim.context(game)
  local p = game.player
  local world = game.world
  if game.ledHorse then
    return { action = "release", label = "Release " .. game.ledHorse.name, horse = game.ledHorse }
  end
  local horse = Sim.nearestHorse(game, p.x, p.y, 1.8)
  if horse then
    return { action = "horse", label = horse.name, horse = horse }
  end
  local kid = Sim.nearestKid(game, p.x, p.y, 1.7)
  if kid then
    return { action = "kid", label = kid.name, kid = kid }
  end
  local stall = world:nearestStall(p.x, p.y, 2.0)
  if stall and stall.dirty > 0.2 then
    return { action = "muck", label = "Muck stall", stall = stall }
  end
  local trough = world:nearestObject(p.x, p.y, "trough", 1.6)
  if trough then
    return { action = "water", label = "Fill trough", trough = trough }
  end
  local pump = world:nearestObject(p.x, p.y, "pump", 1.6)
  if pump then
    return { action = "pump", label = "Work the pump", pump = pump }
  end
  local hay = world:nearestObject(p.x, p.y, "haystack", 1.7)
  if hay then
    return { action = "hay", label = "Take hay", hay = hay }
  end
  local building = world:inBuilding(p.x, p.y)
  if building and building.kind == "office" then
    return { action = "office", label = "Register students / class board" }
  end
  local desk = world.spawn.register
  if desk and Util.dist(p.x, p.y, desk.x, desk.y) < 2.2 then
    return { action = "office", label = "Registration desk" }
  end
  return nil
end

function Sim.spawnParticles(game, x, y, n, color)
  for i = 1, n do
    game.particles[#game.particles + 1] = {
      x = x + (love.math.random() - 0.5) * 0.4,
      y = y + (love.math.random() - 0.5) * 0.4,
      z = 8 + love.math.random() * 10,
      vx = (love.math.random() - 0.5) * 0.6,
      vy = (love.math.random() - 0.5) * 0.6,
      vz = 8 + love.math.random() * 10,
      life = 0.5 + love.math.random() * 0.4,
      r = color[1], g = color[2], b = color[3],
      a = 0.9, s = 2 + love.math.random() * 2,
    }
  end
end

function Sim.updateParticles(game, dt)
  local i = 1
  while i <= #game.particles do
    local p = game.particles[i]
    p.life = p.life - dt
    p.x = p.x + p.vx * dt
    p.y = p.y + p.vy * dt
    p.z = p.z + p.vz * dt
    p.vz = p.vz - 28 * dt
    p.a = Util.clamp(p.life * 1.6, 0, 1)
    if p.life <= 0 then
      table.remove(game.particles, i)
    else
      i = i + 1
    end
  end
end

function Sim.endDayCare(game)
  for i = 1, #game.horses do
    local h = game.horses[i]
    h.energy = Util.clamp(h.energy + 0.45, 0, 1)
    if h.hunger < 0.4 and h.thirst < 0.4 then
      h.happiness = Util.clamp(h.happiness + 0.08, 0, 1)
    else
      h.happiness = Util.clamp(h.happiness - 0.12, 0, 1)
    end
    -- overnight they get a bit dirty and hungry
    h.hunger = Util.clamp(h.hunger + 0.35, 0, 1)
    h.thirst = Util.clamp(h.thirst + 0.3, 0, 1)
    h.clean = Util.clamp(h.clean - 0.12, 0, 1)
    h.hooves = Util.clamp((h.hooves or 0.8) - 0.1, 0, 1)
    h.claimedBy = nil
    h.led = false
    h.rider = nil
    h.saddled = false
    h.hidden = false
  end
  for i = 1, #game.world.stalls do
    local s = game.world.stalls[i]
    s.dirty = Util.clamp(s.dirty + 0.15, 0, 1)
  end
end

return Sim
