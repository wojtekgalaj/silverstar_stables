local Util = require("game.util")
local Path = require("game.path")
local Icons = require("game.icons")
local Sim = require("game.sim")
local Palette = require("game.palette")
local Audio = require("game.audio")

local Helpers = {}

local NAMES = { "Mara", "Jules", "Ben", "Priya", "Owen" }
local SHIRTS = {
  { 0.28, 0.48, 0.40 },
  { 0.32, 0.40, 0.58 },
  { 0.50, 0.36, 0.28 },
}

local TASK_LABEL = {
  feed = "Feed",
  water = "Water",
  groom = "Groom",
  hooves = "Hooves",
  muck = "Muck",
}

function Helpers.label(task)
  return TASK_LABEL[task] or task
end

local function findHorse(game, id)
  for i = 1, #game.horses do
    if game.horses[i].id == id then return game.horses[i] end
  end
end

local function stallOf(world, horse)
  if not horse.stallId then return nil end
  return world.stalls[horse.stallId]
end

local function horseBusy(game, horse)
  if horse.hidden or horse.led or horse.rider then return true end
  if game.ledHorse == horse then return true end
  if game.selectedHorse == horse and game.menu then return true end
  return false
end

local function taskStillNeeded(game, horse, task)
  if task == "feed" then return horse.hunger > 0.42 end
  if task == "water" then return horse.thirst > 0.42 end
  if task == "groom" then return horse.clean < 0.7 end
  if task == "hooves" then return (horse.hooves or 1) < 0.66 end
  if task == "muck" then
    local stall = stallOf(game.world, horse)
    return stall and stall.dirty > 0.28
  end
  return false
end

local function bestJob(game, helper)
  local best, bestScore = nil, 0
  for i = 1, #game.horses do
    local horse = game.horses[i]
    if not horseBusy(game, horse) and (not horse.claimedBy or horse.claimedBy == helper.id) then
      local needs = Icons.horseNeeds(horse, game.world)
      for n = 1, #needs do
        local need = needs[n]
        -- helpers act once a need is clear, not only at the icon threshold
        local urgent = need.urgency
        if need.kind == "feed" and horse.hunger < 0.55 then urgent = 0 end
        if need.kind == "water" and horse.thirst < 0.55 then urgent = 0 end
        if need.kind == "groom" and horse.clean > 0.5 then urgent = 0 end
        if need.kind == "hooves" and (horse.hooves or 1) > 0.48 then urgent = 0 end
        if need.kind == "muck" then
          local stall = stallOf(game.world, horse)
          if not stall or stall.dirty < 0.45 then urgent = 0 end
        end
        if urgent > bestScore then
          bestScore = urgent
          best = { horse = horse, task = need.kind, score = urgent }
        end
      end
    end
  end
  return best
end

local function release(helper, horse)
  if horse and horse.claimedBy == helper.id then
    horse.claimedBy = nil
  end
  helper.task = nil
  helper.horseId = nil
  helper.state = "idle"
  helper.work = 0
  helper.path = nil
  helper.moving = false
end

local function assign(game, helper, job)
  local horse = job.horse
  horse.claimedBy = helper.id
  horse.path = nil
  horse.moving = false
  helper.horseId = horse.id
  helper.task = job.task
  helper.state = "going"
  helper.work = 0
  helper.repath = 0
  Sim.setPath(game.world, helper, horse.x, horse.y, { gates = true })
end

local function applyTask(game, helper, horse)
  local task = helper.task
  if task == "feed" then
    horse.hunger = Util.clamp(horse.hunger - 0.55, 0, 1)
    horse.happiness = Util.clamp(horse.happiness + 0.06, 0, 1)
    game.money = game.money - 3
  elseif task == "water" then
    horse.thirst = Util.clamp(horse.thirst - 0.6, 0, 1)
    horse.happiness = Util.clamp(horse.happiness + 0.04, 0, 1)
  elseif task == "groom" then
    horse.clean = Util.clamp(horse.clean + 0.48, 0, 1)
    horse.happiness = Util.clamp(horse.happiness + 0.05, 0, 1)
  elseif task == "hooves" then
    horse.hooves = Util.clamp((horse.hooves or 0.5) + 0.5, 0, 1)
    horse.happiness = Util.clamp(horse.happiness + 0.04, 0, 1)
  elseif task == "muck" then
    local stall = stallOf(game.world, horse)
    if stall then stall.dirty = Util.clamp(stall.dirty - 0.7, 0, 1) end
  end
  game.dayStats.care = (game.dayStats.care or 0) + 1
  Sim.spawnParticles(game, horse.x, horse.y, 8, { 0.92, 0.84, 0.55 })
  Audio.play("ok", 0.28)
end

function Helpers.spawn(game)
  local world = game.world
  local helpers = {}
  local yard = world.spawn.player
  for i = 1, 2 do
    local x = yard.x + (i - 2) * 1.6
    local y = yard.y + 2.2
    helpers[i] = {
      id = i,
      name = NAMES[i],
      x = x, y = y,
      facing = 1,
      moving = false,
      shirt = SHIRTS[i],
      skin = Palette.skin[(i % #Palette.skin) + 1],
      pants = { 0.22, 0.24, 0.28 },
      hair = { 0.18, 0.12, 0.08 },
      state = "idle",
      task = nil,
      horseId = nil,
      work = 0,
      idleTimer = 0.4 * i,
      repath = 0,
      path = nil,
      pathIndex = 1,
    }
  end
  game.helpers = helpers
  return helpers
end

function Helpers.update(game, dt)
  if not game.helpers then return end
  local hour = game.hour or 12
  local dayOver = hour >= 17.6

  for i = 1, #game.helpers do
    local helper = game.helpers[i]
    local horse = helper.horseId and findHorse(game, helper.horseId) or nil

    if dayOver then
      if helper.state ~= "idle" then release(helper, horse) end
    elseif helper.state == "idle" then
      helper.moving = false
      helper.idleTimer = helper.idleTimer - dt
      if helper.idleTimer <= 0 then
        local job = bestJob(game, helper)
        if job then
          assign(game, helper, job)
        else
          helper.idleTimer = 1.2 + love.math.random()
        end
      end
    elseif not horse or horseBusy(game, horse) or not taskStillNeeded(game, horse, helper.task) then
      release(helper, horse)
      helper.idleTimer = 0.4
    elseif helper.state == "going" then
      helper.repath = helper.repath - dt
      local dist = Util.dist(helper.x, helper.y, horse.x, horse.y)
      if dist < 1.35 then
        helper.state = "working"
        helper.work = 0
        helper.path = nil
        helper.moving = false
        horse.path = nil
        horse.moving = false
      else
        if helper.repath <= 0 or not helper.path then
          Sim.setPath(game.world, helper, horse.x, horse.y, { gates = true })
          helper.repath = 0.8
        end
        if helper.path then
          Path.follow(helper, dt, 3.1)
        else
          helper.moving = false
        end
      end
    elseif helper.state == "working" then
      helper.moving = false
      helper.facing = horse.x >= helper.x and 1 or -1
      helper.work = helper.work + dt
      horse.moving = false
      if helper.work >= 3.0 then
        applyTask(game, helper, horse)
        release(helper, horse)
        helper.idleTimer = 0.5
      end
    end
  end
end

function Helpers.find(game, x, y, maxDist)
  maxDist = maxDist or 1.5
  if not game.helpers then return nil end
  local best, bestD = nil, maxDist
  for i = 1, #game.helpers do
    local h = game.helpers[i]
    local d = Util.dist(x, y, h.x, h.y)
    if d < bestD then best, bestD = h, d end
  end
  return best
end

return Helpers
