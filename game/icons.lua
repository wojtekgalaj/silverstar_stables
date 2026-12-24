local Iso = require("game.iso")

local Icons = {}

Icons.NEED = {
  feed = { label = "Feed", ring = { 0.86, 0.62, 0.22 } },
  water = { label = "Water", ring = { 0.32, 0.62, 0.86 } },
  groom = { label = "Groom", ring = { 0.72, 0.52, 0.32 } },
  hooves = { label = "Hooves", ring = { 0.62, 0.62, 0.66 } },
  muck = { label = "Muck", ring = { 0.48, 0.36, 0.22 } },
}

function Icons.horseNeeds(horse, world)
  local needs = {}
  if (horse.hunger or 0) > 0.48 then
    needs[#needs + 1] = { kind = "feed", urgency = horse.hunger }
  end
  if (horse.thirst or 0) > 0.48 then
    needs[#needs + 1] = { kind = "water", urgency = horse.thirst }
  end
  if (horse.clean or 1) < 0.62 then
    needs[#needs + 1] = { kind = "groom", urgency = 1 - horse.clean }
  end
  if (horse.hooves or 1) < 0.58 then
    needs[#needs + 1] = { kind = "hooves", urgency = 1 - (horse.hooves or 1) }
  end
  if world and horse.stallId then
    local stall = world.stalls[horse.stallId]
    if stall and (stall.dirty or 0) > 0.42 then
      needs[#needs + 1] = { kind = "muck", urgency = stall.dirty }
    end
  end
  table.sort(needs, function(a, b) return a.urgency > b.urgency end)
  return needs
end

local function bubble(x, y, r, ring)
  love.graphics.setColor(0.08, 0.07, 0.06, 0.82)
  love.graphics.circle("fill", x, y, r + 2)
  love.graphics.setColor(0.96, 0.93, 0.86, 0.96)
  love.graphics.circle("fill", x, y, r)
  love.graphics.setColor(ring[1], ring[2], ring[3], 1)
  love.graphics.setLineWidth(2)
  love.graphics.circle("line", x, y, r)
  love.graphics.setLineWidth(1)
end

function Icons.draw(kind, x, y, size)
  size = size or 18
  local info = Icons.NEED[kind] or Icons.NEED.feed
  local r = size * 0.62
  bubble(x, y, r, info.ring)

  if kind == "feed" then
    love.graphics.setColor(0.78, 0.62, 0.22)
    love.graphics.ellipse("fill", x, y + 1, size * 0.32, size * 0.22)
    love.graphics.setColor(0.90, 0.76, 0.32)
    love.graphics.ellipse("fill", x - 1, y - 2, size * 0.26, size * 0.16)
    love.graphics.setColor(0.55, 0.40, 0.14)
    love.graphics.line(x - 4, y + 2, x + 5, y - 1)
  elseif kind == "water" then
    love.graphics.setColor(0.28, 0.58, 0.86)
    love.graphics.polygon("fill", x, y - size * 0.32, x + size * 0.22, y + size * 0.08, x, y + size * 0.30, x - size * 0.22, y + size * 0.08)
    love.graphics.setColor(0.70, 0.86, 0.98, 0.9)
    love.graphics.circle("fill", x - 2, y + 1, 2)
  elseif kind == "groom" then
    love.graphics.setColor(0.55, 0.36, 0.20)
    love.graphics.rectangle("fill", x - 3, y - size * 0.28, 6, size * 0.28, 1, 1)
    love.graphics.setColor(0.78, 0.62, 0.38)
    love.graphics.rectangle("fill", x - size * 0.28, y - 1, size * 0.56, size * 0.28, 2, 2)
    love.graphics.setColor(0.42, 0.28, 0.16)
    for i = -2, 2 do
      love.graphics.line(x + i * 3, y + 2, x + i * 3, y + size * 0.28)
    end
  elseif kind == "hooves" then
    love.graphics.setColor(0.45, 0.46, 0.50)
    love.graphics.setLineWidth(3)
    love.graphics.arc("line", "open", x, y + 1, size * 0.28, math.pi * 0.15, math.pi * 0.85)
    love.graphics.arc("line", "open", x, y + 1, size * 0.28, math.pi * 1.15, math.pi * 1.85)
    love.graphics.setLineWidth(1)
    love.graphics.circle("fill", x - size * 0.22, y + size * 0.16, 2)
    love.graphics.circle("fill", x + size * 0.22, y + size * 0.16, 2)
  elseif kind == "muck" then
    love.graphics.setColor(0.42, 0.30, 0.18)
    love.graphics.setLineWidth(2)
    love.graphics.line(x - 2, y + size * 0.28, x + 3, y - size * 0.28)
    love.graphics.setLineWidth(1)
    love.graphics.setColor(0.55, 0.55, 0.52)
    love.graphics.polygon("fill", x - 6, y - size * 0.18, x + 7, y - size * 0.28, x + 5, y - size * 0.08, x - 7, y + 1)
  end
end

function Icons.drawHorseNeeds(camera, horse, world, time)
  local needs = Icons.horseNeeds(horse, world)
  if #needs == 0 then return end
  local sx, sy = camera:worldToScreen(horse.x, horse.y)
  local n = math.min(3, #needs)
  local spacing = 28
  local total = (n - 1) * spacing
  local bob = math.sin((time or 0) * 3 + (horse.id or 1)) * 1.5
  local baseY = sy - 70 + bob
  for i = 1, n do
    local ix = sx - total * 0.5 + (i - 1) * spacing
    Icons.draw(needs[i].kind, ix, baseY, 22)
  end
end

local function shortName(name)
  if not name then return "?" end
  if #name <= 9 then return name end
  return name:sub(1, 8) .. "."
end

function Icons.drawHelperBadge(camera, helper, horse, time)
  if not helper.task or not horse then return end
  local sx, sy = camera:worldToScreen(helper.x, helper.y)
  local name = shortName(horse.name)
  local font = love.graphics.getFont()
  local tw = font:getWidth(name)
  local w = 34 + tw + 16
  local h = 28
  local bob = math.sin((time or 0) * 4 + helper.id) * 1.2
  local x = sx + 10
  local y = sy - 78 + bob

  love.graphics.setColor(0.08, 0.07, 0.06, 0.88)
  love.graphics.rectangle("fill", x, y, w, h, 6, 6)
  local ring = (Icons.NEED[helper.task] or Icons.NEED.feed).ring
  love.graphics.setColor(ring[1], ring[2], ring[3], 0.95)
  love.graphics.rectangle("line", x, y, w, h, 6, 6)

  Icons.draw(helper.task, x + 15, y + 14, 16)

  -- tiny horse marker in the horse's coat color
  local coat = horse.coat and horse.coat.body or { 0.5, 0.35, 0.2 }
  love.graphics.setColor(coat[1], coat[2], coat[3], 1)
  love.graphics.ellipse("fill", x + 30, y + 16, 6, 4)
  love.graphics.circle("fill", x + 35, y + 13, 2.4)

  love.graphics.setColor(0.96, 0.93, 0.86)
  love.graphics.print(name, x + 42, y + 7)

  -- pointer
  love.graphics.setColor(0.08, 0.07, 0.06, 0.88)
  love.graphics.polygon("fill", sx + 16, y + h - 1, sx + 26, y + h - 1, sx + 8, y + h + 7)
end

function Icons.legend(x, y)
  local kinds = { "feed", "water", "groom", "hooves", "muck" }
  for i = 1, #kinds do
    local kind = kinds[i]
    local ix = x + (i - 1) * 78
    Icons.draw(kind, ix + 10, y + 10, 16)
    love.graphics.setColor(0.90, 0.86, 0.78)
    love.graphics.print(Icons.NEED[kind].label, ix + 24, y + 3)
  end
end

return Icons
