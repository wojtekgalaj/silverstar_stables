local Util = require("game.util")
local Palette = require("game.palette")

local Cast = {}

local HORSE_A = { "Silver", "Maple", "Copper", "Willow", "Storm", "Honey", "Pepper", "Clover", "Dusty", "Luna", "Rusty", "Misty", "Shadow", "Butter", "Hazel", "Aspen", "Cedar", "Juniper", "Sunny", "Pebble" }
local HORSE_B = { "star", "belle", "wind", "song", "heart", "fox", "light", "berry", "dance", "cloud", "fire", "sky", "leaf", "brook", "moon" }
local KID_FIRST = { "Ava", "Leo", "Mia", "Noah", "Zoe", "Eli", "Ruby", "Sam", "Ivy", "Owen", "Nina", "Theo", "Lila", "Max", "June", "Kai", "Ella", "Finn", "Ada", "Hugo" }
local KID_LAST = { "Reed", "Brooks", "Hale", "Quinn", "Peters", "Walsh", "Grant", "Shaw", "Blair", "Nash" }

local TEMPERS = {
  { id = "calm", label = "Calm", calmMin = 75 },
  { id = "steady", label = "Steady", calmMin = 55 },
  { id = "spirited", label = "Spirited", calmMin = 35 },
  { id = "nervous", label = "Nervous", calmMin = 0 },
}

function Cast.temper(calm)
  if calm >= 75 then return TEMPERS[1] end
  if calm >= 55 then return TEMPERS[2] end
  if calm >= 35 then return TEMPERS[3] end
  return TEMPERS[4]
end

function Cast.horseName(rng, used)
  for _ = 1, 40 do
    local name
    if rng:chance(0.55) then
      name = rng:pick(HORSE_A)
    else
      name = rng:pick(HORSE_A) .. rng:pick(HORSE_B)
    end
    if not used[name] then
      used[name] = true
      return name
    end
  end
  local name = "Horse" .. rng:int(10, 99)
  used[name] = true
  return name
end

function Cast.makeHorses(world, count)
  local rng = world.rng
  local used = {}
  local horses = {}
  count = count or 3
  local homes = { "stable", "paddock", "yard" }

  for i = 1, count do
    local coat = rng:pick(Palette.coats)
    local calm = rng:int(18, 96)
    local speed = rng:int(3, 10)
    local strength = rng:int(3, 10)
    local home = homes[(i - 1) % #homes + 1]
    local x, y
    local stall = nil
    if home == "stable" and world.stalls[i] then
      stall = world.stalls[((i - 1) % #world.stalls) + 1]
      x, y = world:stallCenter(stall)
      stall.horseId = i
    else
      x, y = world:randomInZone(home)
    end
    local horse = {
      id = i,
      name = Cast.horseName(rng, used),
      coat = coat,
      coatName = coat.name,
      speed = speed,
      strength = strength,
      calm = calm,
      temper = Cast.temper(calm),
      hunger = rng:range(0.25, 0.7),
      thirst = rng:range(0.2, 0.65),
      clean = rng:range(0.35, 0.9),
      hooves = rng:range(0.35, 0.9),
      energy = rng:range(0.55, 1),
      happiness = rng:range(0.5, 0.9),
      x = x, y = y,
      home = home,
      stallId = stall and stall.id or nil,
      facing = rng:chance(0.5) and 1 or -1,
      moving = false,
      phase = rng:range(0, 6),
      star = rng:chance(0.35),
      state = "idle",
      wanderTimer = rng:range(1, 4),
      path = nil,
      pathIndex = 1,
      led = false,
      saddled = false,
      rider = nil,
      hidden = false,
      gait = 2,
    }
    horses[i] = horse
  end
  return horses
end

Cast.CLASSES = {
  { id = "beginner", label = "Beginners", lesson = "walk", minSkill = 0 },
  { id = "intermediate", label = "Intermediate", lesson = "trot", minSkill = 20 },
  { id = "advanced", label = "Advanced", lesson = "gallop", minSkill = 40 },
  { id = "jumping", label = "Jumping", lesson = "jump", minSkill = 58 },
}

function Cast.classForSkill(skill)
  if skill >= 58 then return Cast.CLASSES[4] end
  if skill >= 40 then return Cast.CLASSES[3] end
  if skill >= 20 then return Cast.CLASSES[2] end
  return Cast.CLASSES[1]
end

function Cast.classById(id)
  for i = 1, #Cast.CLASSES do
    if Cast.CLASSES[i].id == id then return Cast.CLASSES[i] end
  end
  return Cast.CLASSES[1]
end

function Cast.makeKid(rng, id, day)
  local skill = Util.clamp(rng:int(4, 28) + day * 2 + rng:int(-4, 8), 1, 70)
  local suggested = Cast.classForSkill(skill)
  return {
    id = id,
    name = rng:pick(KID_FIRST) .. " " .. rng:pick(KID_LAST),
    age = rng:int(7, 14),
    skill = skill,
    nerve = rng:int(20, 90),
    lesson = suggested.lesson,
    suggestedClass = suggested.id,
    classId = nil,
    registered = false,
    shirt = rng:pick(Palette.shirts),
    skin = rng:pick(Palette.skin),
    hair = rng:pick({ { 0.12, 0.08, 0.06 }, { 0.35, 0.22, 0.10 }, { 0.55, 0.38, 0.18 }, { 0.08, 0.08, 0.08 }, { 0.72, 0.55, 0.28 } }),
    pants = { 0.20, 0.22, 0.32 },
    helmet = false,
    x = 0, y = 0,
    facing = 1,
    moving = false,
    state = "arriving",
    assignedHorse = nil,
    patience = rng:range(0.7, 1),
    mood = 0.8,
    path = nil,
    pathIndex = 1,
    mounted = false,
    lessonDone = false,
    paid = false,
  }
end

function Cast.makeKids(world, day, reputation)
  local rng = Util.rng(world.seed + day * 9176)
  local n = Util.clamp(3 + math.floor(reputation / 30) + rng:int(0, 1), 3, 5)
  local kids = {}
  local spawn = world.spawn.kids
  for i = 1, n do
    local kid = Cast.makeKid(rng, i, day)
    kid.x = spawn.x + rng:range(-0.8, 0.8)
    kid.y = math.min(world.h - 2.2, spawn.y + rng:range(-0.4, 0.4))
    kids[i] = kid
  end
  return kids
end

function Cast.lessonLabel(lesson)
  if lesson == "walk" then return "Walking" end
  if lesson == "trot" then return "Trot" end
  if lesson == "gallop" then return "Gallop" end
  if lesson == "jump" then return "Jumping" end
  return lesson
end

function Cast.suitability(horse, kid)
  local score = 50
  if kid.lesson == "walk" or kid.skill < 25 then
    score = score + (horse.calm - 50) * 0.6
  end
  if kid.lesson == "gallop" or kid.lesson == "jump" then
    score = score + (horse.speed - 5) * 4
    score = score + (horse.calm - 40) * 0.2
  end
  if kid.nerve < 40 then
    score = score + (horse.calm - 50) * 0.5
  end
  if horse.energy < 0.25 then score = score - 25 end
  if horse.hunger > 0.8 then score = score - 15 end
  if horse.happiness < 0.35 then score = score - 10 end
  return Util.clamp(score, 0, 100)
end

return Cast
