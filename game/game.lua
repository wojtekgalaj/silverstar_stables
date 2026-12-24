local Util = require("game.util")
local Camera = require("game.camera")
local World = require("game.world")
local Cast = require("game.cast")
local Sim = require("game.sim")
local Render = require("game.render")
local Mini = require("game.minigames")
local UI = require("game.ui")
local Audio = require("game.audio")
local Palette = require("game.palette")
local Helpers = require("game.helpers")
local Icons = require("game.icons")

local Game = {}

local function toast(msg, t)
  Game.toast = msg
  Game.toastTime = t or 2.4
end

local function saveGame()
  if Game.mode ~= "play" then return end
  local horses = {}
  for i = 1, #Game.horses do
    local h = Game.horses[i]
    horses[i] = {
      id = h.id, name = h.name, coatName = h.coatName,
      speed = h.speed, strength = h.strength, calm = h.calm,
      hunger = h.hunger, thirst = h.thirst, clean = h.clean, hooves = h.hooves,
      energy = h.energy, happiness = h.happiness,
      x = h.x, y = h.y, home = h.home, stallId = h.stallId,
      star = h.star, facing = h.facing,
    }
  end
  local data = {
    seed = Game.world.seed,
    day = Game.day,
    hour = Game.hour,
    money = Game.money,
    reputation = Game.reputation,
    world = Game.world:serialize(),
    horses = horses,
    player = { x = Game.player.x, y = Game.player.y },
  }
  local serialized = "return " .. serialize(data)
  love.filesystem.write("save.lua", serialized)
end

-- tiny serializer for our save tables
function serialize(v)
  local t = type(v)
  if t == "number" then return tostring(v) end
  if t == "boolean" then return v and "true" or "false" end
  if t == "string" then return string.format("%q", v) end
  if t ~= "table" then return "nil" end
  local parts = { "{" }
  local n = #v
  for i = 1, n do
    parts[#parts + 1] = serialize(v[i]) .. ","
  end
  for k, val in pairs(v) do
    if not (type(k) == "number" and k >= 1 and k <= n and math.floor(k) == k) then
      local key
      if type(k) == "string" and k:match("^[%a_][%w_]*$") then
        key = k
      else
        key = "[" .. serialize(k) .. "]"
      end
      parts[#parts + 1] = key .. "=" .. serialize(val) .. ","
    end
  end
  parts[#parts + 1] = "}"
  return table.concat(parts)
end

local function loadSave()
  if not love.filesystem.getInfo("save.lua") then return nil end
  local chunk = love.filesystem.load("save.lua")
  if not chunk then return nil end
  local ok, data = pcall(chunk)
  if ok then return data end
  return nil
end

local function applyHorseSave(horses, saved)
  if not saved then return end
  for i = 1, #saved do
    local s = saved[i]
    local h = horses[i]
    if h and s then
      for k, v in pairs(s) do
        if k ~= "coatName" then h[k] = v end
      end
      h.temper = Cast.temper(h.calm)
    end
  end
end

function Game.startWorld(seed, saved)
  Game.world = World.new(seed)
  if saved and saved.world then Game.world:applySave(saved.world) end
  Game.horses = Cast.makeHorses(Game.world, 12)
  if saved then applyHorseSave(Game.horses, saved.horses) end
  Game.day = saved and saved.day or 1
  Game.hour = saved and saved.hour or 8
  Game.money = saved and saved.money or 240
  Game.reputation = saved and saved.reputation or 12
  Game.kids = Cast.makeKids(Game.world, Game.day, Game.reputation)
  local spawn = Game.world.spawn.player
  Game.player = {
    x = saved and saved.player and saved.player.x or spawn.x,
    y = saved and saved.player and saved.player.y or spawn.y,
    facing = 1,
    moving = false,
    shirt = { 0.78, 0.70, 0.52 },
    skin = Palette.skin[2],
    pants = { 0.25, 0.22, 0.20 },
    name = "Owner",
  }
  Game.camera = Game.camera or Camera.new()
  Game.camera.follow = true
  Game.camera.zoom = 0.74
  Game.camera.targetZoom = 0.74
  Game.camera:lookAtWorld(Game.player.x, Game.player.y)
  Game.particles = {}
  Game.ledHorse = nil
  Game.selectedHorse = nil
  Game.selectedKid = nil
  Game.menu = nil
  Game.paused = false
  Game.dayOver = false
  Game.showHelp = false
  Game.roster = false
  Game.dayStats = { lessons = 0, care = 0, earned = 0 }
  Game.mode = "play"
  Game.time = 0
  Helpers.spawn(Game)
  toast("Welcome to day " .. Game.day .. ". Helpers are on the yard.", 3)
end

function Game.load()
  Audio.load()
  Game.mode = "title"
  Game.camera = Camera.new()
  Game.camera.follow = false
  Game.time = 0
  Game.titleWorld = World.new(4242)
  Game.titleHorses = Cast.makeHorses(Game.titleWorld, 6)
  Game.titleKids = {}
  Game.player = { x = 40, y = 40, facing = 1 }
  Game.horses = Game.titleHorses
  Game.kids = Game.titleKids
  Game.helpers = nil
  Game.world = Game.titleWorld
  Game.particles = {}
  Game.hover = nil
  local ix, iy = require("game.iso").toScreen(40, 42)
  Game.camera:setIso(ix, iy)
  Game.camera.zoom = 0.7
  Game.camera.targetZoom = 0.7
  if os.getenv("SILVERSTAR_SMOKE") then
    Game.startWorld(12345)
    Game.smoke = 0
  elseif os.getenv("SILVERSTAR_VERIFY") then
    Game.startWorld(12345)
    Game.verify = { t = 0, step = 1, shots = 0 }
  elseif os.getenv("SILVERSTAR_TITLE") then
    Game.titleShot = 0
  elseif os.getenv("SILVERSTAR_ICONS") then
    Game.startWorld(12345)
    Game.iconShot = 0
  end
end

function Game.resize()
end

function Game.quit()
  if Game.mode == "play" then saveGame() end
end

local function findHorse(id)
  for i = 1, #Game.horses do
    if Game.horses[i].id == id then return Game.horses[i] end
  end
end

local function openHorseMenu(horse)
  Game.selectedHorse = horse
  Game.selectedKid = nil
  Game.menu = {
    title = horse.name,
    index = 1,
    items = {
      { id = "groom", label = "Groom" },
      { id = "feed", label = "Feed" },
      { id = "hooves", label = "Pick hooves" },
      { id = "lead", label = horse.led and "Stop leading" or "Lead" },
      { id = "close", label = "Close" },
    },
  }
end

local function openKidMenu(kid)
  Game.selectedKid = kid
  Game.selectedHorse = nil
  local items = {}
  if not kid.assignedHorse then
    -- list nearby / all horses
    for i = 1, #Game.horses do
      local h = Game.horses[i]
      local fit = math.floor(Cast.suitability(h, kid))
      items[#items + 1] = { id = "assign", horseId = h.id, label = string.format("%s  (%d%% fit)", h.name, fit) }
    end
  else
    items[#items + 1] = { id = "lesson", label = "Start " .. Cast.lessonLabel(kid.lesson) .. " lesson" }
    items[#items + 1] = { id = "unassign", label = "Unassign horse" }
  end
  items[#items + 1] = { id = "close", label = "Close" }
  Game.menu = { title = kid.name, index = 1, items = items, kid = kid }
end

local function applyCare(result)
  local ctx = result.ctx
  local score = result.score
  Game.dayStats.care = Game.dayStats.care + 1
  if result.kind == "groom" and ctx.horse then
    ctx.horse.clean = Util.clamp(ctx.horse.clean + 0.35 + score * 0.5, 0, 1)
    ctx.horse.happiness = Util.clamp(ctx.horse.happiness + 0.08 * score, 0, 1)
    toast(ctx.horse.name .. " is cleaner.")
    Sim.spawnParticles(Game, ctx.horse.x, ctx.horse.y, 10, { 0.9, 0.85, 0.6 })
  elseif result.kind == "feed" and ctx.horse then
    ctx.horse.hunger = Util.clamp(ctx.horse.hunger - (0.35 + score * 0.55), 0, 1)
    ctx.horse.happiness = Util.clamp(ctx.horse.happiness + 0.1 * score, 0, 1)
    Game.money = Game.money - 4
    toast("Fed " .. ctx.horse.name .. ".")
  elseif result.kind == "muck" and ctx.stall then
    ctx.stall.dirty = Util.clamp(ctx.stall.dirty - (0.4 + score * 0.6), 0, 1)
    toast("Stall cleaned.")
  elseif result.kind == "water" then
    if ctx.trough then
      ctx.trough.water = Util.clamp((ctx.trough.water or 0) + 0.4 + score * 0.6, 0, 1)
    else
      -- pump fills nearest troughs a bit
      for i = 1, #Game.world.objects do
        local o = Game.world.objects[i]
        if o.kind == "trough" then
          o.water = Util.clamp((o.water or 0) + 0.15 * score, 0, 1)
        end
      end
    end
    toast("Water topped up.")
  elseif result.kind == "hooves" and ctx.horse then
    ctx.horse.happiness = Util.clamp(ctx.horse.happiness + 0.06 * score, 0, 1)
    ctx.horse.clean = Util.clamp(ctx.horse.clean + 0.08, 0, 1)
    ctx.horse.hooves = Util.clamp((ctx.horse.hooves or 0.4) + 0.4 + score * 0.5, 0, 1)
    toast(ctx.horse.name .. "'s hooves are picked.")
  end
  Audio.play("ok", 0.5)
end

local function applyLesson(result)
  local kid = result.ctx.kid
  local horse = result.ctx.horse
  local score = result.score
  if not kid or not horse then return end
  kid.lessonDone = true
  kid.skill = Util.clamp(kid.skill + 2 + score * 6, 0, 100)
  kid.mood = Util.clamp(kid.mood + (score - 0.4) * 0.4, 0, 1)
  horse.energy = Util.clamp(horse.energy - 0.18, 0, 1)
  horse.hunger = Util.clamp(horse.hunger + 0.08, 0, 1)
  horse.clean = Util.clamp(horse.clean - 0.06, 0, 1)
  local pay = math.floor(18 + score * 22 + Game.reputation * 0.15)
  if kid.mood > 0.6 then pay = pay + 6 end
  Game.money = Game.money + pay
  Game.dayStats.earned = Game.dayStats.earned + pay
  Game.dayStats.lessons = Game.dayStats.lessons + 1
  Game.reputation = Util.clamp(Game.reputation + (score - 0.45) * 6, 0, 100)
  horse.rider = nil
  horse.saddled = false
  kid.mounted = false
  kid.helmet = false
  kid.state = "waiting"
  local wait = Game.world.spawn.wait
  kid.x, kid.y = wait.x, wait.y
  toast(string.format("%s finished with %d%%  ·  %s", kid.name, math.floor(score * 100), Util.money(pay)))
  Audio.play("coin", 0.6)
  Sim.spawnParticles(Game, horse.x, horse.y, 12, { 0.95, 0.82, 0.35 })
end

local function closeMini()
  local result = Mini.result()
  Mini.close()
  if not result then return end
  if result.kind == "rhythm" or result.kind == "ride" then
    applyLesson(result)
  else
    applyCare(result)
  end
end

local function startLesson(kid)
  local horse = findHorse(kid.assignedHorse)
  if not horse then
    toast("Assign a horse first.")
    return
  end
  if horse.energy < 0.18 then
    toast(horse.name .. " is too tired.")
    return
  end
  local fit = Cast.suitability(horse, kid)
  if fit < 28 then
    toast(horse.name .. " is a poor match for " .. kid.name .. ".")
  end
  horse.saddled = true
  horse.rider = kid
  kid.mounted = true
  kid.helmet = true
  kid.state = "lesson"
  local arena = Game.world.spawn.arena
  horse.x, horse.y = arena.x, arena.y
  Mini.start(kid.lesson, { kid = kid, horse = horse })
end

local function handleMenuItem(item)
  if not item then return end
  local menu = Game.menu
  Game.menu = nil
  if item.id == "close" then return end
  if item.id == "groom" then Mini.start("groom", { horse = Game.selectedHorse }) end
  if item.id == "feed" then Mini.start("feed", { horse = Game.selectedHorse }) end
  if item.id == "hooves" then Mini.start("hooves", { horse = Game.selectedHorse }) end
  if item.id == "lead" and Game.selectedHorse then
    local h = Game.selectedHorse
    if Game.ledHorse == h then
      h.led = false
      Game.ledHorse = nil
      toast(h.name .. " released.")
    else
      if Game.ledHorse then Game.ledHorse.led = false end
      Game.ledHorse = h
      h.led = true
      h.path = nil
      toast("Leading " .. h.name .. ".")
    end
  end
  if item.id == "assign" and menu.kid then
    menu.kid.assignedHorse = item.horseId
    local h = findHorse(item.horseId)
    toast(menu.kid.name .. " will ride " .. (h and h.name or "a horse") .. ".")
    -- send kid toward arena
    menu.kid.state = "to_arena"
    Sim.setPath(Game.world, menu.kid, Game.world.spawn.arena.x, Game.world.spawn.arena.y + 4, { gates = true })
  end
  if item.id == "unassign" and menu.kid then
    menu.kid.assignedHorse = nil
    menu.kid.state = "waiting"
    toast("Horse unassigned.")
  end
  if item.id == "lesson" and menu.kid then
    startLesson(menu.kid)
  end
end

function Game.interact()
  if Mini.active() or Game.paused or Game.dayOver then return end
  local ctx = Sim.context(Game)
  if not ctx then
    toast("Nothing nearby.")
    return
  end
  if ctx.action == "release" then
    ctx.horse.led = false
    Game.ledHorse = nil
    toast(ctx.horse.name .. " released.")
  elseif ctx.action == "horse" then
    openHorseMenu(ctx.horse)
  elseif ctx.action == "kid" then
    openKidMenu(ctx.kid)
  elseif ctx.action == "muck" then
    Mini.start("muck", { stall = ctx.stall })
  elseif ctx.action == "water" then
    Mini.start("water", { trough = ctx.trough })
  elseif ctx.action == "pump" then
    Mini.start("pump", { pump = ctx.pump })
  elseif ctx.action == "hay" then
    -- shortcut: feed nearest horse or just pick hay
    local horse = Sim.nearestHorse(Game, Game.player.x, Game.player.y, 3.5)
    if horse then
      Mini.start("feed", { horse = horse })
    else
      toast("You gather a flake of hay.")
    end
  elseif ctx.action == "office" then
    if Game.hour >= 17 then
      Game.dayOver = true
    else
      toast("Office ledger: " .. Util.money(Game.money) .. "  ·  reputation " .. math.floor(Game.reputation))
    end
  end
end

local function runVerify(dt)
  if not Game.verify then return end
  Game.verify.t = Game.verify.t + dt
  if Game.verify.t <= 0.4 then return end
  Game.verify.t = 0
  local kinds = { "groom", "feed", "muck", "water", "hooves", "walk", "trot", "gallop", "jump" }
  local step = Game.verify.step
  if step == 1 then
    Game.verify.shot = "verify_world.png"
  elseif step >= 2 and step <= 10 then
    if Mini.active() then Mini.close() end
    local kind = kinds[step - 1]
    local horse = Game.horses[1]
    local kid = Game.kids[1]
    if kind == "muck" then
      Mini.start("muck", { stall = Game.world.stalls[1] })
    elseif kind == "water" then
      local trough = Game.world:nearestObject(Game.player.x, Game.player.y, "trough", 80)
      Mini.start("water", { trough = trough })
    elseif kind == "walk" or kind == "trot" or kind == "gallop" or kind == "jump" then
      Mini.start(kind, { horse = horse, kid = kid })
    else
      Mini.start(kind, { horse = horse })
    end
    Game.verify.shot = "verify_" .. kind .. ".png"
  else
    if Mini.active() then Mini.close() end
    local Path = require("game.path")
    local spawn = Game.world.spawn
    local checks = {
      { "stable", Game.world.layout.stable.x + 12, Game.world.layout.stable.y + 12 },
      { "arena", spawn.arena.x, spawn.arena.y },
      { "paddockA", Game.world.layout.paddockA.x + 8, Game.world.layout.paddockA.y + 8 },
      { "office", Game.world.layout.office.x + 4, Game.world.layout.office.y + 5 },
      { "entrance", spawn.kids.x, spawn.kids.y },
    }
    local report = {}
    for i = 1, #checks do
      local c = checks[i]
      local path = Path.find(Game.world, spawn.player.x, spawn.player.y, c[2], c[3], { gates = true })
      report[#report + 1] = c[1] .. "=" .. (path and ("ok:" .. #path) or "FAIL")
    end
    for i = 1, #Game.world.buildings do
      for j = i + 1, #Game.world.buildings do
        local a, b = Game.world.buildings[i], Game.world.buildings[j]
        local overlap = not (a.x1 < b.x or b.x1 < a.x or a.y1 < b.y or b.y1 < a.y)
        if overlap then
          report[#report + 1] = "overlap=" .. a.kind .. "/" .. b.kind
        end
      end
    end
    love.filesystem.write("verify_report.txt", table.concat(report, "\n"))
    love.event.quit(0)
  end
  Game.verify.step = step + 1
end

function Game.update(dt)
  dt = math.min(dt, 0.05)
  Game.time = Game.time + dt
  runVerify(dt)

  if Game.mode == "title" then
    Game.timeCam = (Game.timeCam or 0) + dt * 0.08
    local wx = 38 + math.sin(Game.timeCam) * 8
    local wy = 40 + math.cos(Game.timeCam * 0.8) * 6
    local ix, iy = require("game.iso").toScreen(wx, wy)
    Game.camera.x = Util.lerp(Game.camera.x, ix, 1 - math.exp(-1.5 * dt))
    Game.camera.y = Util.lerp(Game.camera.y, iy, 1 - math.exp(-1.5 * dt))
    -- idle title horses
    Game.world = Game.titleWorld
    Game.horses = Game.titleHorses
    Game.kids = Game.titleKids
    Game.player.x, Game.player.y = 200, 200 -- hide off? keep dummy
    for i = 1, #Game.horses do
      Game.horses[i].phase = (Game.horses[i].phase or 0) + dt
    end
    if Game.titleShot then
      Game.titleShot = Game.titleShot + dt
      if Game.titleShot > 0.8 then
        Game.titleShot = nil
        love.graphics.captureScreenshot("verify_title.png")
        love.event.quit(0)
      end
    end
    return
  end

  if Mini.active() then
    Mini.update(dt)
    return
  end

  if Game.toastTime and Game.toastTime > 0 then
    Game.toastTime = Game.toastTime - dt
  end

  if Game.paused or Game.dayOver or Game.menu or Game.showHelp or Game.roster then
    local ix, iy = require("game.iso").toScreen(Game.player.x, Game.player.y)
    Game.camera:update(dt, ix, iy)
    return
  end

  -- day clock: 8:00 to 18:00 over ~6 minutes
  Game.hour = Game.hour + dt * (10 / 360)
  if Game.hour >= 18 then
    Game.hour = 18
    Game.dayOver = true
  end

  Sim.updatePlayer(Game, dt)
  Sim.updateHorses(Game, dt)
  Sim.updateKids(Game, dt)
  Helpers.update(Game, dt)
  Sim.updateParticles(Game, dt)
  Game.context = Sim.context(Game)

  local mx, my = love.mouse.getPosition()
  Sim.hover(Game, mx, my)

  local ix, iy = require("game.iso").toScreen(Game.player.x, Game.player.y)
  Game.camera:update(dt, ix, iy)

  if love.math.random() < dt * 0.15 then
    Audio.play("bird", 0.2, 0.9 + love.math.random() * 0.3)
  end

  if Game.iconShot then
    Game.iconShot = Game.iconShot + dt
    if Game.iconShot > 5 then
      Game.iconShot = nil
      love.graphics.captureScreenshot("verify_icons.png")
      love.event.quit(0)
    end
  end

  if Game.smoke then
    Game.smoke = Game.smoke + dt
    if Game.smoke > 1.5 then
      Mini.start("groom", { horse = Game.horses[1] })
      Mini.close()
      love.event.quit(0)
    end
  end
end

function Game.draw()
  local hour = Game.mode == "title" and 11 or (Game.hour or 11)
  Render.sky(hour)

  if Game.mode == "title" then
    Game.world = Game.titleWorld
    Game.horses = Game.titleHorses
    Game.kids = {}
    Game.player = { x = -10, y = -10, facing = 1 }
    Game.helpers = nil
    Game.selectedHorse = nil
    Game.hover = nil
  end

  Game.camera:apply()
  Render.ground(Game.world, Game.camera, Game.time)
  Render.hoverTile(Game)
  Render.solids(Game.world, Game, Game.time)
  Render.roofs(Game.world, Game)
  Render.particles(Game)
  Game.camera:clear()

  if Game.mode == "play" and not Mini.active() then
    Render.overlays(Game)
  end

  Render.dayTint(hour)

  if Game.mode == "title" then
    UI.drawTitle(Game)
  else
    UI.drawHud(Game)
  end

  if Mini.active() then
    Mini.draw()
  end

  if Game.verify and Game.verify.shot then
    love.graphics.captureScreenshot(Game.verify.shot)
    Game.verify.shot = nil
  end
end

function Game.keypressed(key, isrepeat)
  if Game.mode == "title" then
    if key == "return" or key == "space" then
      Game.startWorld(os.time())
    elseif key == "escape" then
      love.event.quit()
    end
    return
  end

  if Mini.active() then
    local r = Mini.keypressed(key)
    if r == "close" then closeMini() end
    return
  end

  if Game.dayOver then
    if key == "return" or key == "space" then
      Game.nextDay()
    end
    return
  end

  if Game.menu then
    if key == "escape" then Game.menu = nil return end
    if key == "up" then Game.menu.index = math.max(1, Game.menu.index - 1) end
    if key == "down" then Game.menu.index = math.min(#Game.menu.items, Game.menu.index + 1) end
    if key == "return" or key == "e" or key == "space" then
      handleMenuItem(Game.menu.items[Game.menu.index])
    end
    return
  end

  if key == "escape" then
    if Game.showHelp then Game.showHelp = false return end
    if Game.roster then Game.roster = false return end
    if Game.selectedHorse or Game.selectedKid then
      Game.selectedHorse, Game.selectedKid = nil, nil
      return
    end
    Game.paused = not Game.paused
    return
  end

  if Game.paused then
    if key == "return" then Game.paused = false end
    return
  end

  if key == "h" or key == "f1" then Game.showHelp = not Game.showHelp end
  if key == "tab" then Game.roster = not Game.roster end
  if key == "e" or key == "space" then Game.interact() end
  if key == "l" and Game.selectedHorse then
    handleMenuItem({ id = "lead" })
    -- handleMenuItem clears menu; reopen selection
  end
  if key == "n" and Game.hour >= 17 then
    Game.dayOver = true
  end
  if key == "m" then
    Audio.toggle()
  end
end

function Game.keyreleased(key)
end

function Game.nextDay()
  Sim.endDayCare(Game)
  -- wages
  Game.money = Game.money - 20
  Game.day = Game.day + 1
  Game.hour = 8
  Game.dayOver = false
  Game.kids = Cast.makeKids(Game.world, Game.day, Game.reputation)
  Game.dayStats = { lessons = 0, care = 0, earned = 0 }
  Game.ledHorse = nil
  Helpers.spawn(Game)
  -- horses go home
  for i = 1, #Game.horses do
    local h = Game.horses[i]
    h.led = false
    h.rider = nil
    local x, y = Game.world:randomInZone(h.home or "pasture")
    h.x, h.y = x, y
  end
  saveGame()
  toast("A new morning at Silverstar Stables.", 3)
  if Game.money < 0 then
    toast("The school is in debt. Keep teaching!", 3)
  end
end

function Game.mousepressed(x, y, button)
  if Game.mode == "title" then
    local act = UI.titleClick(Game, x, y)
    if act == "new" then
      Game.startWorld(os.time())
    elseif act == "continue" then
      local saved = loadSave()
      if saved then
        Game.startWorld(saved.seed, saved)
      else
        -- no save: start new
        Game.startWorld(os.time())
      end
    elseif act == "quit" then
      love.event.quit()
    end
    return
  end

  if Mini.active() then
    local r = Mini.mousepressed(x, y, button)
    if r == "close" then closeMini() end
    return
  end

  if Game.dayOver then
    if UI.dayOverClick(x, y) then Game.nextDay() end
    return
  end

  if Game.paused then
    local act = UI.pauseClick(x, y)
    if act == "resume" then Game.paused = false end
    if act == "title" then
      saveGame()
      Game.load()
    end
    return
  end

  if Game.menu then
    local item = UI.menuClick(Game, x, y)
    if item then
      handleMenuItem(item)
    else
      Game.menu = nil
    end
    return
  end

  if button == 1 then
    Sim.hover(Game, x, y)
    if Game.hover and Game.hover.kind == "horse" then
      Game.selectedHorse = Game.hover.ref
      Game.selectedKid = nil
    elseif Game.hover and Game.hover.kind == "kid" then
      Game.selectedKid = Game.hover.ref
      Game.selectedHorse = nil
    elseif Game.hover and Game.hover.kind == "helper" then
      local helper = Game.hover.ref
      if helper.task and helper.horseId then
        local horse
        for i = 1, #Game.horses do
          if Game.horses[i].id == helper.horseId then horse = Game.horses[i] end
        end
        toast(helper.name .. " is going to " .. Helpers.label(helper.task):lower() .. " " .. (horse and horse.name or "a horse") .. ".")
      else
        toast(helper.name .. " is waiting for the next job.")
      end
    else
      Game.selectedHorse, Game.selectedKid = nil, nil
    end
  elseif button == 2 then
    -- right click walk? skip, WASD is primary
  end
end

function Game.mousereleased(x, y, button)
end

function Game.mousemoved(x, y, dx, dy)
  if Mini.active() then
    Mini.mousemoved(x, y)
  end
end

function Game.wheelmoved(x, y)
  if Game.camera then
    Game.camera:zoomBy(y * 0.08)
  end
end

return Game
