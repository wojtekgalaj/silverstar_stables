local Util = require("game.util")
local Palette = require("game.palette")
local Render = require("game.render")
local Cast = require("game.cast")
local Audio = require("game.audio")
local Icons = require("game.icons")

local UI = {}

local function setc(c, a)
  love.graphics.setColor(c[1], c[2], c[3], a or c[4] or 1)
end

local function panel(x, y, w, h)
  setc(Palette.uiPanel)
  love.graphics.rectangle("fill", x, y, w, h, 8, 8)
  setc(Palette.uiLine)
  love.graphics.rectangle("line", x, y, w, h, 8, 8)
end

local function statBar(x, y, w, label, t, col)
  setc(Palette.uiDim)
  love.graphics.print(label, x, y)
  love.graphics.setColor(0.08, 0.07, 0.06, 0.9)
  love.graphics.rectangle("fill", x + 78, y + 3, w, 10, 3, 3)
  love.graphics.setColor(col)
  love.graphics.rectangle("fill", x + 78, y + 3, w * Util.clamp(t, 0, 1), 10, 3, 3)
end

function UI.button(x, y, w, h, label, hover)
  if hover then
    love.graphics.setColor(0.42, 0.32, 0.18, 0.95)
  else
    love.graphics.setColor(0.28, 0.22, 0.14, 0.95)
  end
  love.graphics.rectangle("fill", x, y, w, h, 5, 5)
  setc(Palette.uiLine)
  love.graphics.rectangle("line", x, y, w, h, 5, 5)
  setc(Palette.uiText)
  love.graphics.printf(label, x, y + h * 0.5 - 8, w, "center")
end

function UI.hit(mx, my, x, y, w, h)
  return Util.pointInRect(mx, my, x, y, w, h)
end

function UI.drawTitle(game)
  local sw, sh = love.graphics.getDimensions()
  love.graphics.setColor(0.06, 0.05, 0.04, 0.42)
  love.graphics.rectangle("fill", 0, 0, sw, sh)
  panel(sw * 0.5 - 280, sh * 0.18, 560, 150)
  setc(Palette.uiGold)
  love.graphics.printf("SILVERSTAR STABLES", 0, sh * 0.22, sw, "center")
  setc(Palette.uiText)
  love.graphics.printf("A riding school you can walk, tend, and teach", 0, sh * 0.22 + 28, sw, "center")

  local bx, by, bw, bh = sw * 0.5 - 120, sh * 0.48, 240, 40
  local mx, my = love.mouse.getPosition()
  UI.button(bx, by, bw, bh, "New School", UI.hit(mx, my, bx, by, bw, bh))
  UI.button(bx, by + 52, bw, bh, "Continue", UI.hit(mx, my, bx, by + 52, bw, bh))
  UI.button(bx, by + 104, bw, bh, "Quit", UI.hit(mx, my, bx, by + 104, bw, bh))

  setc(Palette.uiDim)
  love.graphics.printf("WASD walk   ·   E interact   ·   click to inspect   ·   scroll to zoom", 0, sh - 48, sw, "center")
end

function UI.titleClick(game, x, y)
  local sw, sh = love.graphics.getDimensions()
  local bx, by, bw, bh = sw * 0.5 - 120, sh * 0.48, 240, 40
  if UI.hit(x, y, bx, by, bw, bh) then return "new" end
  if UI.hit(x, y, bx, by + 52, bw, bh) then return "continue" end
  if UI.hit(x, y, bx, by + 104, bw, bh) then return "quit" end
  return nil
end

function UI.drawHud(game)
  local sw, sh = love.graphics.getDimensions()
  panel(12, 12, 420, 58)
  setc(Palette.uiGold)
  love.graphics.print("Silverstar Stables", 24, 20)
  setc(Palette.uiText)
  love.graphics.print(string.format("Day %d    %s", game.day, Util.formatTime(game.hour)), 24, 40)
  love.graphics.print(Util.money(game.money), 200, 40)
  love.graphics.print(string.format("Rep %d", math.floor(game.reputation)), 300, 40)

  -- waiting kids
  local waiting, ready = 0, 0
  for i = 1, #game.kids do
    local k = game.kids[i]
    if k.state == "waiting" or k.state == "walking_wait" or k.state == "arriving" then waiting = waiting + 1 end
    if k.state == "ready" then ready = ready + 1 end
  end
  panel(12, 78, 220, 52)
  setc(Palette.uiDim)
  love.graphics.print("Students", 24, 86)
  setc(Palette.uiText)
  love.graphics.print(string.format("%d waiting   %d at arena", waiting, ready), 24, 104)

  local busy = 0
  if game.helpers then
    for i = 1, #game.helpers do
      if game.helpers[i].task then busy = busy + 1 end
    end
    panel(12, 136, 220, 36)
    setc(Palette.uiDim)
    love.graphics.print("Helpers", 24, 144)
    setc(Palette.uiText)
    love.graphics.print(string.format("%d working", busy), 90, 144)
  end

  -- context
  local ctx = game.context
  if ctx then
    local label = "[E]  " .. (ctx.label or "Interact")
    local tw = love.graphics.getFont():getWidth(label) + 28
    panel(sw * 0.5 - tw * 0.5, sh - 118, tw, 32)
    setc(Palette.uiGold)
    love.graphics.printf(label, sw * 0.5 - tw * 0.5, sh - 110, tw, "center")
  end

  -- toast
  if game.toast and game.toastTime > 0 then
    local tw = love.graphics.getFont():getWidth(game.toast) + 32
    panel(sw * 0.5 - tw * 0.5, 80, tw, 32)
    setc(Palette.uiText)
    love.graphics.printf(game.toast, sw * 0.5 - tw * 0.5, 88, tw, "center")
  end

  Render.minimap(game.world, game, sw - 168, sh - 168, 152)

  panel(12, sh - 58, 400, 28)
  Icons.legend(20, sh - 54)

  -- help hint
  setc(Palette.uiDim)
  love.graphics.print("H help   Tab roster   Esc pause", 16, sh - 24)

  if game.showHelp then
    UI.drawHelp()
  end
  if game.roster then
    UI.drawRoster(game)
  end
  if game.selectedHorse then
    UI.drawHorsePanel(game, game.selectedHorse)
  elseif game.selectedKid then
    UI.drawKidPanel(game, game.selectedKid)
  end
  if game.menu then
    UI.drawActionMenu(game)
  end
  if game.paused then
    UI.drawPause(game)
  end
  if game.dayOver then
    UI.drawDayOver(game)
  end
end

function UI.drawHelp()
  local sw, sh = love.graphics.getDimensions()
  panel(sw * 0.5 - 260, sh * 0.5 - 200, 520, 400)
  setc(Palette.uiGold)
  love.graphics.printf("How the school runs", sw * 0.5 - 240, sh * 0.5 - 174, 480, "center")
  setc(Palette.uiText)
  local lines = {
    "You are the owner. Walk the grounds and look after horses and students.",
    "Each horse has Speed, Strength, and Character (calm to nervous).",
    "Care: groom, feed, pick hooves, fill troughs, and muck stalls.",
    "Icons over a horse show what it needs. Helpers wear a badge with the horse and job.",
    "Kids arrive in the morning. Match a calm horse to a nervous beginner.",
    "Lessons: walk, trot, gallop, and jumping — each is a short minigame.",
    "Happy students pay tuition and raise the school's reputation.",
    "",
    "WASD / arrows  walk          Shift  hurry",
    "E / Space      interact      Click  inspect horse or student",
    "Mouse wheel    zoom          H      this help",
    "Tab            roster        N      end the day after 17:00",
    "Esc            pause",
  }
  for i = 1, #lines do
    love.graphics.print(lines[i], sw * 0.5 - 230, sh * 0.5 - 140 + (i - 1) * 20)
  end
end

function UI.drawHorsePanel(game, h)
  local sw = love.graphics.getWidth()
  local x, y, w, ht = sw - 292, 12, 276, 312
  panel(x, y, w, ht)
  setc(Palette.uiGold)
  love.graphics.print(h.name, x + 14, y + 12)
  setc(Palette.uiDim)
  love.graphics.print(h.coatName .. "  ·  " .. h.temper.label, x + 14, y + 32)
  statBar(x + 14, y + 58, 160, "Speed", h.speed / 10, { 0.45, 0.7, 0.9 })
  statBar(x + 14, y + 80, 160, "Strength", h.strength / 10, { 0.85, 0.55, 0.3 })
  statBar(x + 14, y + 102, 160, "Calm", h.calm / 100, { 0.55, 0.8, 0.5 })
  statBar(x + 14, y + 130, 160, "Hunger", 1 - h.hunger, { 0.9, 0.7, 0.3 })
  statBar(x + 14, y + 152, 160, "Thirst", 1 - h.thirst, { 0.4, 0.65, 0.85 })
  statBar(x + 14, y + 174, 160, "Clean", h.clean, { 0.8, 0.8, 0.85 })
  statBar(x + 14, y + 196, 160, "Hooves", h.hooves or 1, { 0.62, 0.62, 0.68 })
  statBar(x + 14, y + 218, 160, "Energy", h.energy, { 0.7, 0.85, 0.4 })
  statBar(x + 14, y + 240, 160, "Happy", h.happiness, { 0.9, 0.55, 0.6 })
  setc(Palette.uiDim)
  love.graphics.print("Click actions with E when nearby", x + 14, y + 268)
  love.graphics.print("L lead    Esc close", x + 14, y + 284)
end

function UI.drawKidPanel(game, k)
  local sw = love.graphics.getWidth()
  local x, y, w, ht = sw - 292, 12, 276, 230
  panel(x, y, w, ht)
  setc(Palette.uiGold)
  love.graphics.print(k.name, x + 14, y + 12)
  setc(Palette.uiDim)
  love.graphics.print(string.format("Age %d   Skill %d", k.age, math.floor(k.skill)), x + 14, y + 32)
  setc(Palette.uiText)
  love.graphics.print("Lesson: " .. Cast.lessonLabel(k.lesson), x + 14, y + 58)
  love.graphics.print("Nerve: " .. (k.nerve > 60 and "Bold" or (k.nerve > 40 and "Steady" or "Timid")), x + 14, y + 78)
  love.graphics.print("Mood: " .. math.floor(k.mood * 100) .. "%", x + 14, y + 98)
  local horseName = "None"
  if k.assignedHorse then
    for i = 1, #game.horses do
      if game.horses[i].id == k.assignedHorse then horseName = game.horses[i].name end
    end
  end
  love.graphics.print("Horse: " .. horseName, x + 14, y + 118)
  setc(Palette.uiDim)
  love.graphics.print("State: " .. k.state, x + 14, y + 146)
  love.graphics.print("E nearby to assign / teach", x + 14, y + 176)
end

function UI.drawRoster(game)
  local sw, sh = love.graphics.getDimensions()
  panel(40, 80, sw - 80, sh - 140)
  setc(Palette.uiGold)
  love.graphics.print("Stable roster", 60, 96)
  setc(Palette.uiText)
  local y = 124
  for i = 1, #game.horses do
    local h = game.horses[i]
    local flag = ""
    if h.hunger > 0.7 then flag = flag .. " hungry" end
    if h.thirst > 0.7 then flag = flag .. " thirsty" end
    if h.clean < 0.35 then flag = flag .. " dirty" end
    if (h.hooves or 1) < 0.45 then flag = flag .. " hooves" end
    if h.claimedBy then flag = flag .. " helper" end
    love.graphics.print(string.format("%-12s  Spd %d  Str %d  Calm %d  %s%s",
      h.name, h.speed, h.strength, h.calm, h.temper.label, flag), 60, y)
    y = y + 20
  end
  y = y + 12
  setc(Palette.uiGold)
  love.graphics.print("Today's students", 60, y)
  y = y + 24
  setc(Palette.uiText)
  for i = 1, #game.kids do
    local k = game.kids[i]
    love.graphics.print(string.format("%-16s  %s  skill %d  %s", k.name, Cast.lessonLabel(k.lesson), math.floor(k.skill), k.state), 60, y)
    y = y + 20
  end
end

function UI.drawActionMenu(game)
  local menu = game.menu
  local sw, sh = love.graphics.getDimensions()
  local w, h = 260, 40 + #menu.items * 36
  local x, y = sw * 0.5 - w * 0.5, sh * 0.5 - h * 0.5
  panel(x, y, w, h)
  setc(Palette.uiGold)
  love.graphics.printf(menu.title, x, y + 10, w, "center")
  local mx, my = love.mouse.getPosition()
  menu.rects = {}
  for i = 1, #menu.items do
    local iy = y + 36 + (i - 1) * 36
    local hover = UI.hit(mx, my, x + 12, iy, w - 24, 30) or menu.index == i
    UI.button(x + 12, iy, w - 24, 30, menu.items[i].label, hover)
    menu.rects[i] = { x = x + 12, y = iy, w = w - 24, h = 30 }
  end
end

function UI.menuClick(game, x, y)
  local menu = game.menu
  if not menu or not menu.rects then return nil end
  for i = 1, #menu.rects do
    local r = menu.rects[i]
    if UI.hit(x, y, r.x, r.y, r.w, r.h) then
      return menu.items[i]
    end
  end
  return nil
end

function UI.drawPause(game)
  local sw, sh = love.graphics.getDimensions()
  love.graphics.setColor(0, 0, 0, 0.45)
  love.graphics.rectangle("fill", 0, 0, sw, sh)
  panel(sw * 0.5 - 140, sh * 0.5 - 90, 280, 180)
  setc(Palette.uiGold)
  love.graphics.printf("Paused", sw * 0.5 - 140, sh * 0.5 - 74, 280, "center")
  local mx, my = love.mouse.getPosition()
  UI.button(sw * 0.5 - 100, sh * 0.5 - 30, 200, 34, "Resume", UI.hit(mx, my, sw * 0.5 - 100, sh * 0.5 - 30, 200, 34))
  UI.button(sw * 0.5 - 100, sh * 0.5 + 16, 200, 34, "Save & Title", UI.hit(mx, my, sw * 0.5 - 100, sh * 0.5 + 16, 200, 34))
end

function UI.pauseClick(x, y)
  local sw, sh = love.graphics.getDimensions()
  if UI.hit(x, y, sw * 0.5 - 100, sh * 0.5 - 30, 200, 34) then return "resume" end
  if UI.hit(x, y, sw * 0.5 - 100, sh * 0.5 + 16, 200, 34) then return "title" end
  return nil
end

function UI.drawDayOver(game)
  local sw, sh = love.graphics.getDimensions()
  love.graphics.setColor(0, 0, 0, 0.5)
  love.graphics.rectangle("fill", 0, 0, sw, sh)
  panel(sw * 0.5 - 200, sh * 0.5 - 130, 400, 260)
  setc(Palette.uiGold)
  love.graphics.printf("Day " .. game.day .. " complete", sw * 0.5 - 180, sh * 0.5 - 110, 360, "center")
  setc(Palette.uiText)
  love.graphics.printf(string.format("Lessons taught: %d", game.dayStats.lessons), sw * 0.5 - 180, sh * 0.5 - 70, 360, "center")
  love.graphics.printf(string.format("Care tasks: %d", game.dayStats.care), sw * 0.5 - 180, sh * 0.5 - 46, 360, "center")
  love.graphics.printf("Earned " .. Util.money(game.dayStats.earned), sw * 0.5 - 180, sh * 0.5 - 22, 360, "center")
  love.graphics.printf("Reputation " .. math.floor(game.reputation), sw * 0.5 - 180, sh * 0.5 + 2, 360, "center")
  local mx, my = love.mouse.getPosition()
  UI.button(sw * 0.5 - 110, sh * 0.5 + 50, 220, 38, "Begin next day", UI.hit(mx, my, sw * 0.5 - 110, sh * 0.5 + 50, 220, 38))
end

function UI.dayOverClick(x, y)
  local sw, sh = love.graphics.getDimensions()
  if UI.hit(x, y, sw * 0.5 - 110, sh * 0.5 + 50, 220, 38) then return true end
  return false
end

return UI
