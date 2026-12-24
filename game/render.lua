local Util = require("game.util")
local Iso = require("game.iso")
local Palette = require("game.palette")
local World = require("game.world")
local Icons = require("game.icons")

local Render = {}
local T = World.TILE

local function setc(c, a)
  love.graphics.setColor(c[1], c[2], c[3], a or c[4] or 1)
end

local function tileColors(tile, x, y, seed)
  local n = Util.hash2(x, y, seed)
  if tile == T.GRASS then
    local g = Palette.grass[1 + math.floor(n * #Palette.grass)]
    return g
  elseif tile == T.FLOWER then
    return Palette.grass[2]
  elseif tile == T.DIRT then
    return Util.mix(Palette.dirt, Palette.dirtDark, n * 0.5)
  elseif tile == T.PATH then
    return Util.mix(Palette.path, Palette.pathEdge, n * 0.4)
  elseif tile == T.SAND then
    return Util.mix(Palette.sand, Palette.sandDark, n * 0.45)
  elseif tile == T.WOOD then
    return Util.mix(Palette.wood, Palette.woodLight, n * 0.35)
  elseif tile == T.STRAW then
    return Util.mix(Palette.straw, Palette.woodLight, n * 0.25)
  elseif tile == T.WATER then
    return Util.mix(Palette.water, Palette.waterDeep, n)
  elseif tile == T.STONE then
    return Palette.stone
  end
  return Palette.grass[1]
end

function Render.ground(world, camera, time)
  local minx, miny, maxx, maxy = camera:visibleBounds(6)
  local x0 = math.max(0, math.floor(minx))
  local y0 = math.max(0, math.floor(miny))
  local x1 = math.min(world.w - 1, math.ceil(maxx))
  local y1 = math.min(world.h - 1, math.ceil(maxy))

  local hw, hh = Iso.TW * 0.5, Iso.TH * 0.5

  for y = y0, y1 do
    for x = x0, x1 do
      local tile = world:get(x, y)
      local sx, sy = Iso.toScreen(x + 0.5, y + 0.5)
      local col = tileColors(tile, x, y, world.seed)
      if tile == T.WATER then
        local wave = 0.04 * math.sin(time * 2 + x * 0.4 + y * 0.3)
        col = { col[1] + wave, col[2] + wave, col[3] + wave * 0.5 }
      end
      setc(col)
      Iso.diamond(sx, sy, hw, hh)

      -- subtle edge
      love.graphics.setColor(0, 0, 0, 0.05)
      Iso.diamondLine(sx, sy, hw, hh)

      if tile == T.GRASS or tile == T.FLOWER then
        local n = Util.hash2(x, y, world.seed + 3)
        if n > 0.4 then
          love.graphics.setColor(0.28, 0.48, 0.20, 0.55)
          local ox = (n - 0.5) * 18
          love.graphics.line(sx + ox, sy + 2, sx + ox + 1, sy - 4)
          love.graphics.line(sx + ox + 4, sy + 1, sx + ox + 3, sy - 3)
        end
      elseif tile == T.STRAW then
        local n = Util.hash2(x, y, world.seed + 7)
        love.graphics.setColor(0.62, 0.52, 0.28, 0.45)
        love.graphics.line(sx - 8, sy, sx + 6, sy - 2)
        if n > 0.5 then
          love.graphics.line(sx - 4, sy + 3, sx + 8, sy + 1)
        end
      elseif tile == T.WOOD then
        love.graphics.setColor(0.35, 0.24, 0.14, 0.25)
        love.graphics.line(sx - hw + 6, sy, sx + hw - 6, sy)
      elseif tile == T.SAND then
        local n = Util.hash2(x, y, world.seed + 11)
        if n > 0.7 then
          love.graphics.setColor(0.62, 0.52, 0.32, 0.35)
          love.graphics.circle("fill", sx + (n - 0.5) * 10, sy, 1.2)
        end
      end

      if tile == T.FLOWER then
        local n = Util.hash2(x, y, world.seed + 21)
        local fc = n < 0.33 and Palette.flowerA or (n < 0.66 and Palette.flowerB or Palette.flowerC)
        setc(fc)
        love.graphics.circle("fill", sx - 4, sy - 1, 1.6)
        love.graphics.circle("fill", sx + 3, sy + 2, 1.4)
        love.graphics.circle("fill", sx + 1, sy - 3, 1.3)
      end
    end
  end

  -- stall partitions
  for i = 1, #world.stalls do
    local s = world.stalls[i]
    love.graphics.setColor(0.38, 0.26, 0.14, 0.55)
    local x0, y0 = Iso.toScreen(s.x, s.y)
    local x1, y1 = Iso.toScreen(s.x + s.w, s.y)
    local x2, y2 = Iso.toScreen(s.x + s.w, s.y + s.h)
    local x3, y3 = Iso.toScreen(s.x, s.y + s.h)
    love.graphics.polygon("line", x0, y0, x1, y1, x2, y2, x3, y3)
  end

  -- stall dirt overlay
  for i = 1, #world.stalls do
    local s = world.stalls[i]
    if s.dirty > 0.08 then
      local cx, cy = world:stallCenter(s)
      local sx, sy = Iso.toScreen(cx, cy)
      love.graphics.setColor(0.28, 0.20, 0.10, 0.18 + s.dirty * 0.35)
      love.graphics.ellipse("fill", sx, sy, 18, 10)
    end
  end
end

local function drawWallBlock(sx, sy, hw, hh, height, wall, dark)
  local top = sy - height
  -- left face
  setc(dark or Util.darken(wall, 0.22))
  love.graphics.polygon("fill",
    sx - hw, sy,
    sx, sy + hh,
    sx, top + hh,
    sx - hw, top)
  -- right face
  setc(wall)
  love.graphics.polygon("fill",
    sx + hw, sy,
    sx, sy + hh,
    sx, top + hh,
    sx + hw, top)
  -- foundation
  setc(Util.darken(wall, 0.35))
  love.graphics.polygon("fill",
    sx - hw, sy - 3,
    sx, sy + hh - 3,
    sx, sy + hh,
    sx - hw, sy)
  love.graphics.polygon("fill",
    sx + hw, sy - 3,
    sx, sy + hh - 3,
    sx, sy + hh,
    sx + hw, sy)
  -- top
  setc(Util.lighten(wall, 0.1))
  Iso.diamond(sx, top, hw, hh)
  love.graphics.setColor(0, 0, 0, 0.18)
  Iso.diamondLine(sx, top, hw, hh)
end

function Render.collectSolids(world, game)
  local list = {}

  -- building wall tiles
  for bi = 1, #world.buildings do
    local b = world.buildings[bi]
    for y = b.y, b.y1 do
      for x = b.x, b.x1 do
        local edge = x == b.x or y == b.y or x == b.x1 or y == b.y1
        if edge and world:isBlocked(x, y) then
          list[#list + 1] = {
            kind = "wall",
            x = x + 0.5, y = y + 0.5,
            depth = x + y + 0.1,
            building = b,
            tx = x, ty = y,
          }
        elseif edge and world.gates[x + y * world.w] then
          list[#list + 1] = {
            kind = "door",
            x = x + 0.5, y = y + 0.5,
            depth = x + y + 0.05,
            building = b,
          }
        end
      end
    end
  end

  -- fences
  for y = 0, world.h - 1 do
    for x = 0, world.w - 1 do
      local i = x + y * world.w
      if world.fence[i] then
        list[#list + 1] = {
          kind = world.gates[i] and "gate" or "fence",
          x = x + 0.5, y = y + 0.5,
          depth = x + y,
          tx = x, ty = y,
        }
      end
    end
  end

  for i = 1, #world.objects do
    local o = world.objects[i]
    list[#list + 1] = {
      kind = "object",
      obj = o,
      x = o.x, y = o.y,
      depth = o.x + o.y,
    }
  end

  for i = 1, #game.horses do
    local h = game.horses[i]
    if not h.hidden then
      list[#list + 1] = { kind = "horse", horse = h, x = h.x, y = h.y, depth = h.x + h.y + 0.2 }
    end
  end

  for i = 1, #game.kids do
    local k = game.kids[i]
    if k.state ~= "gone" and not k.mounted then
      list[#list + 1] = { kind = "kid", kid = k, x = k.x, y = k.y, depth = k.x + k.y + 0.25 }
    end
  end

  if game.helpers then
    for i = 1, #game.helpers do
      local h = game.helpers[i]
      list[#list + 1] = { kind = "helper", helper = h, x = h.x, y = h.y, depth = h.x + h.y + 0.28 }
    end
  end

  list[#list + 1] = {
    kind = "player",
    x = game.player.x, y = game.player.y,
    depth = game.player.x + game.player.y + 0.3,
  }

  table.sort(list, function(a, b)
    if a.depth == b.depth then return a.x < b.x end
    return a.depth < b.depth
  end)
  return list
end

local function drawFence(world, item, time)
  local sx, sy = Iso.toScreen(item.x, item.y)
  local x, y = item.tx, item.ty
  local function has(nx, ny)
    if not world:inBounds(nx, ny) then return false end
    return world.fence[nx + ny * world.w]
  end
  setc(Palette.fence)
  love.graphics.setLineWidth(2)
  -- posts
  love.graphics.rectangle("fill", sx - 2, sy - 16, 4, 16)
  setc(Palette.fenceLight)
  love.graphics.rectangle("fill", sx - 2, sy - 16, 2, 16)

  local function rail(nx, ny)
    local ox, oy = Iso.toScreen(nx + 0.5, ny + 0.5)
    setc(Palette.fence)
    love.graphics.line(sx, sy - 12, ox, oy - 12)
    love.graphics.line(sx, sy - 7, ox, oy - 7)
  end
  if has(x + 1, y) then rail(x + 1, y) end
  if has(x, y + 1) then rail(x, y + 1) end

  if item.kind == "gate" then
    setc(Palette.uiGold)
    love.graphics.rectangle("fill", sx - 6, sy - 14, 12, 3)
  end
  love.graphics.setLineWidth(1)
end

local function drawTree(obj, time)
  local sx, sy = Iso.toScreen(obj.x, obj.y)
  local sway = math.sin(time * 1.3 + obj.sway) * 2 * obj.scale
  local sc = obj.scale
  love.graphics.setColor(0, 0, 0, 0.2)
  love.graphics.ellipse("fill", sx, sy + 2, 12 * sc, 5 * sc)
  setc(Palette.trunk)
  love.graphics.rectangle("fill", sx - 3 * sc, sy - 18 * sc, 6 * sc, 18 * sc)
  local leaf = Palette.leaf[obj.variant]
  setc(Util.darken(leaf, 0.15))
  love.graphics.ellipse("fill", sx + sway * 0.3, sy - 26 * sc, 16 * sc, 12 * sc)
  setc(leaf)
  love.graphics.ellipse("fill", sx + sway, sy - 32 * sc, 14 * sc, 12 * sc)
  setc(Util.lighten(leaf, 0.12))
  love.graphics.ellipse("fill", sx + sway - 3, sy - 36 * sc, 8 * sc, 6 * sc)
end

local function drawObject(obj, time)
  local sx, sy = Iso.toScreen(obj.x, obj.y)
  if obj.kind == "tree" then
    drawTree(obj, time)
  elseif obj.kind == "trough" then
    love.graphics.setColor(0, 0, 0, 0.2)
    love.graphics.ellipse("fill", sx, sy + 2, 14, 6)
    setc({ 0.40, 0.38, 0.36 })
    love.graphics.polygon("fill", sx - 14, sy - 4, sx + 14, sy - 4, sx + 12, sy + 4, sx - 12, sy + 4)
    local w = obj.water or 0
    setc(Util.mix(Palette.waterDeep, Palette.water, w))
    love.graphics.polygon("fill", sx - 11, sy - 3, sx + 11, sy - 3, sx + 10, sy + 2, sx - 10, sy + 2)
  elseif obj.kind == "haystack" then
    setc({ 0.78, 0.66, 0.30 })
    love.graphics.ellipse("fill", sx, sy - 6, 12, 8)
    setc({ 0.70, 0.58, 0.24 })
    love.graphics.ellipse("fill", sx, sy - 2, 14, 7)
    love.graphics.setColor(0.62, 0.50, 0.20, 0.7)
    love.graphics.line(sx - 8, sy - 6, sx + 6, sy - 8)
  elseif obj.kind == "bench" then
    setc(Palette.wood)
    love.graphics.polygon("fill", sx - 12, sy - 6, sx + 12, sy - 6, sx + 10, sy - 2, sx - 10, sy - 2)
    love.graphics.rectangle("fill", sx - 10, sy - 2, 3, 6)
    love.graphics.rectangle("fill", sx + 7, sy - 2, 3, 6)
  elseif obj.kind == "sign" then
    setc(Palette.trunk)
    love.graphics.rectangle("fill", sx - 2, sy - 22, 4, 22)
    setc({ 0.55, 0.38, 0.22 })
    love.graphics.rectangle("fill", sx - 16, sy - 28, 32, 12, 2, 2)
    love.graphics.setColor(0.95, 0.90, 0.78)
    love.graphics.print("STAR", sx - 14, sy - 27)
  elseif obj.kind == "pump" then
    setc({ 0.35, 0.38, 0.40 })
    love.graphics.rectangle("fill", sx - 4, sy - 16, 8, 16)
    love.graphics.rectangle("fill", sx - 2, sy - 20, 10, 4)
    setc(Palette.water)
    love.graphics.circle("fill", sx + 8, sy - 10, 2)
  elseif obj.kind == "wheelbarrow" then
    setc({ 0.45, 0.32, 0.18 })
    love.graphics.polygon("fill", sx - 10, sy - 6, sx + 8, sy - 6, sx + 6, sy + 2, sx - 8, sy + 2)
    love.graphics.setColor(0.15, 0.15, 0.15)
    love.graphics.circle("fill", sx + 8, sy + 2, 3)
  elseif obj.kind == "jumps" then
    setc({ 0.85, 0.85, 0.82 })
    love.graphics.rectangle("fill", sx - 12, sy - 14, 3, 14)
    love.graphics.rectangle("fill", sx + 9, sy - 14, 3, 14)
    setc({ 0.78, 0.22, 0.20 })
    love.graphics.rectangle("fill", sx - 12, sy - 12, 24, 3)
    setc({ 0.90, 0.90, 0.88 })
    love.graphics.rectangle("fill", sx - 12, sy - 8, 24, 3)
  elseif obj.kind == "cones" then
    setc({ 0.90, 0.45, 0.15 })
    love.graphics.polygon("fill", sx, sy - 10, sx + 4, sy, sx - 4, sy)
    love.graphics.polygon("fill", sx + 10, sy - 8, sx + 13, sy + 1, sx + 7, sy + 1)
  elseif obj.kind == "mounting" then
    setc(Palette.woodLight)
    love.graphics.rectangle("fill", sx - 8, sy - 10, 16, 4)
    love.graphics.rectangle("fill", sx - 7, sy - 6, 3, 8)
    love.graphics.rectangle("fill", sx + 4, sy - 6, 3, 8)
  elseif obj.kind == "hitch" then
    setc(Palette.fence)
    love.graphics.rectangle("fill", sx - 1, sy - 10, 3, 10)
  end
end

local function drawWall(item)
  local b = item.building
  local sx, sy = Iso.toScreen(item.x, item.y)
  local wall = b.wall or Palette.wall
  local h = b.height or 24
  drawWallBlock(sx, sy, Iso.TW * 0.5, Iso.TH * 0.5, h, wall, Util.darken(wall, 0.22))
  -- window on some outer walls
  local n = Util.hash2(item.tx, item.ty, 4)
  if n > 0.55 and item.ty ~= b.y1 then
    love.graphics.setColor(0.55, 0.72, 0.82, 0.9)
    love.graphics.rectangle("fill", sx - 5, sy - h + 8, 8, 8)
  end
end

local function drawDoor(item)
  local b = item.building
  local sx, sy = Iso.toScreen(item.x, item.y)
  local h = (b.height or 24) - 4
  setc(Util.darken(Palette.wood, 0.05))
  love.graphics.polygon("fill",
    sx - 10, sy - 2,
    sx + 10, sy - 2,
    sx + 10, sy - h,
    sx - 10, sy - h)
  setc(Palette.uiGold)
  love.graphics.circle("fill", sx + 6, sy - h * 0.45, 1.5)
end

function Render.horse(h, time, opts)
  opts = opts or {}
  local sx, sy
  if opts.sx then
    sx, sy = opts.sx, opts.sy
  else
    sx, sy = Iso.toScreen(h.x, h.y)
  end
  local scale = (opts.scale or 1) * (h.foal and 0.75 or 1)
  local facing = h.facing or 1
  local moving = h.moving
  local gait = h.gait or (moving and 8 or 2)
  local phase = (h.phase or 0) + time * gait
  local bob = moving and math.sin(phase) * 1.6 or math.sin(time * 1.5 + (h.id or 1)) * 0.4
  local coat = h.coat

  love.graphics.push()
  love.graphics.translate(sx, sy)
  love.graphics.scale(facing * scale, scale)

  love.graphics.setColor(0, 0, 0, 0.22)
  love.graphics.ellipse("fill", 0, 3, 22, 7)

  local body = coat.body
  local mane = coat.mane
  local points = coat.points or mane
  local dirty = 1 - (h.clean or 1)

  local function leg(lx, swing, back)
    local lift = moving and math.max(0, math.sin(phase + swing)) * 4 or 0
    setc(points)
    love.graphics.setLineWidth(3)
    love.graphics.line(lx, -10 + bob, lx + (moving and math.sin(phase + swing) * 3 or 0), -lift)
    love.graphics.setLineWidth(1)
    love.graphics.circle("fill", lx + (moving and math.sin(phase + swing) * 3 or 0), -lift, 1.6)
  end

  -- tail
  setc(mane)
  local tailWag = math.sin(time * 3 + (h.id or 0)) * 3
  love.graphics.polygon("fill", -16, -16 + bob, -24, -8 + tailWag, -20, -4 + tailWag, -14, -14 + bob)

  leg(-10, 0.0, true)
  leg(-4, 3.1, true)

  -- body
  setc(body)
  love.graphics.ellipse("fill", 0, -16 + bob, 18, 10)
  if coat.pinto then
    love.graphics.setColor(0.28, 0.18, 0.12, 0.9)
    love.graphics.ellipse("fill", -4, -17 + bob, 7, 5)
    love.graphics.ellipse("fill", 8, -14 + bob, 5, 4)
  end
  if dirty > 0.15 then
    love.graphics.setColor(0.30, 0.22, 0.12, dirty * 0.45)
    love.graphics.ellipse("fill", 2, -14 + bob, 10, 6)
  end

  -- neck + head
  setc(body)
  love.graphics.polygon("fill", 10, -20 + bob, 18, -30 + bob, 22, -28 + bob, 14, -16 + bob)
  love.graphics.ellipse("fill", 22, -30 + bob, 7, 5)
  -- ear
  love.graphics.polygon("fill", 20, -34 + bob, 22, -40 + bob, 24, -33 + bob)
  -- muzzle
  setc(Util.darken(body, 0.12))
  love.graphics.ellipse("fill", 27, -28 + bob, 3.5, 2.4)
  -- eye
  love.graphics.setColor(0.08, 0.07, 0.06)
  love.graphics.circle("fill", 23, -31 + bob, 1.2)
  -- star marking
  if h.star then
    love.graphics.setColor(0.95, 0.93, 0.88, 0.9)
    love.graphics.circle("fill", 21, -33 + bob, 1.4)
  end

  -- mane
  setc(mane)
  love.graphics.polygon("fill", 10, -22 + bob, 16, -32 + bob, 14, -30 + bob, 8, -18 + bob)
  love.graphics.ellipse("fill", 12, -24 + bob, 3, 6)

  leg(6, 1.6, false)
  leg(12, 4.7, false)

  -- saddle / rider
  if h.saddled or h.rider then
    setc({ 0.28, 0.18, 0.12 })
    love.graphics.ellipse("fill", 0, -24 + bob, 8, 3.5)
    setc({ 0.55, 0.18, 0.16 })
    love.graphics.rectangle("fill", -5, -26 + bob, 10, 3)
  end

  if h.rider then
    local kid = h.rider
    local skin = kid.skin
    setc(kid.shirt)
    love.graphics.rectangle("fill", -4, -38 + bob, 8, 10, 2, 2)
    setc(skin)
    love.graphics.circle("fill", 0, -42 + bob, 4)
    setc({ 0.15, 0.15, 0.18 })
    love.graphics.arc("fill", 0, -43 + bob, 4.4, math.pi, 0)
    -- helmet stripe
    setc(kid.shirt)
    love.graphics.rectangle("fill", -3, -45 + bob, 6, 1.5)
  end

  if h.led then
    love.graphics.setColor(0.85, 0.75, 0.45, 0.9)
    love.graphics.setLineWidth(1.5)
    love.graphics.line(26, -28 + bob, 40, -18)
    love.graphics.setLineWidth(1)
  end

  love.graphics.pop()

  if opts.nametag then
    love.graphics.setColor(0, 0, 0, 0.45)
    local tw = love.graphics.getFont():getWidth(h.name)
    love.graphics.rectangle("fill", sx - tw * 0.5 - 4, sy - 58 * scale, tw + 8, 14, 3, 3)
    love.graphics.setColor(1, 1, 1, 0.95)
    love.graphics.print(h.name, sx - tw * 0.5, sy - 57 * scale)
  end

end

function Render.person(p, time, kind)
  local sx, sy = Iso.toScreen(p.x, p.y)
  local facing = p.facing or 1
  local moving = p.moving
  local bob = moving and math.abs(math.sin(time * 10)) * 1.5 or 0
  local scale = kind == "kid" and 1.05 or (kind == "helper" and 1.28 or 1.35)
  local shirt = p.shirt or { 0.45, 0.32, 0.22 }
  local skin = p.skin or Palette.skin[1]
  local pants = p.pants or { 0.22, 0.24, 0.30 }

  love.graphics.push()
  love.graphics.translate(sx, sy)
  love.graphics.scale(facing * scale, scale)

  love.graphics.setColor(0, 0, 0, 0.2)
  love.graphics.ellipse("fill", 0, 2, 8, 3.5)

  local stride = moving and math.sin(time * 10) * 3 or 0
  setc(pants)
  love.graphics.setLineWidth(2.5)
  love.graphics.line(-2, -8, -2 - stride, 0)
  love.graphics.line(2, -8, 2 + stride, 0)
  love.graphics.setLineWidth(1)

  setc(shirt)
  love.graphics.rectangle("fill", -5, -20 - bob, 10, 12, 2, 2)
  -- arms
  love.graphics.setLineWidth(2)
  setc(shirt)
  love.graphics.line(-5, -18 - bob, -8, -12 - bob + stride * 0.3)
  love.graphics.line(5, -18 - bob, 8, -12 - bob - stride * 0.3)
  love.graphics.setLineWidth(1)

  setc(skin)
  love.graphics.circle("fill", 0, -24 - bob, 4.2)

  if kind == "owner" then
    -- hat
    setc({ 0.28, 0.20, 0.12 })
    love.graphics.ellipse("fill", 0, -27 - bob, 7, 2.2)
    love.graphics.rectangle("fill", -4, -32 - bob, 8, 5, 1, 1)
    -- vest
    setc({ 0.42, 0.26, 0.16 })
    love.graphics.rectangle("fill", -5, -20 - bob, 10, 8)
    setc(shirt)
    love.graphics.rectangle("fill", -1.5, -20 - bob, 3, 8)
  elseif kind == "helper" then
    setc({ 0.22, 0.34, 0.28 })
    love.graphics.rectangle("fill", -4.5, -31 - bob, 9, 4, 1, 1)
    love.graphics.rectangle("fill", -6, -28 - bob, 12, 2)
    setc(p.hair or { 0.18, 0.12, 0.08 })
    love.graphics.arc("fill", 0, -24 - bob, 3.6, math.pi, math.pi * 1.7)
  else
    -- hair
    setc(p.hair or { 0.2, 0.12, 0.08 })
    love.graphics.arc("fill", 0, -25 - bob, 4.4, math.pi, 0)
    if p.helmet then
      setc({ 0.18, 0.18, 0.22 })
      love.graphics.arc("fill", 0, -25 - bob, 4.8, math.pi, 0)
    end
  end

  love.graphics.pop()

  if p.nametag then
    love.graphics.setColor(0, 0, 0, 0.4)
    local tw = love.graphics.getFont():getWidth(p.name)
    love.graphics.rectangle("fill", sx - tw * 0.5 - 3, sy - 42 * scale, tw + 6, 13, 3, 3)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print(p.name, sx - tw * 0.5, sy - 41 * scale)
  end
end

function Render.solids(world, game, time)
  local list = Render.collectSolids(world, game)
  local hover = game.hover
  for i = 1, #list do
    local item = list[i]
    if item.kind == "wall" then
      drawWall(item)
    elseif item.kind == "door" then
      drawDoor(item)
    elseif item.kind == "fence" or item.kind == "gate" then
      drawFence(world, item, time)
    elseif item.kind == "object" then
      drawObject(item.obj, time)
    elseif item.kind == "horse" then
      local h = item.horse
      local tag = hover and hover.kind == "horse" and hover.id == h.id
      Render.horse(h, time, { nametag = tag or (game.selectedHorse == h), scale = 1.35 })
      if game.selectedHorse == h then
        local sx, sy = Iso.toScreen(h.x, h.y)
        love.graphics.setColor(0.95, 0.82, 0.35, 0.8)
        love.graphics.ellipse("line", sx, sy + 2, 20, 8)
      end
    elseif item.kind == "kid" then
      local k = item.kid
      k.nametag = hover and hover.kind == "kid" and hover.id == k.id
      Render.person(k, time, "kid")
      k.nametag = false
    elseif item.kind == "helper" then
      local h = item.helper
      h.nametag = hover and hover.kind == "helper" and hover.id == h.id
      Render.person(h, time, "helper")
      h.nametag = false
    elseif item.kind == "player" then
      Render.person(game.player, time, "owner")
    end
  end
end

function Render.roofs(world, game)
  local inside = world:inBuilding(game.player.x, game.player.y)
  for i = 1, #world.roofs do
    local r = world.roofs[i]
    local b
    for j = 1, #world.buildings do
      if world.buildings[j].x == r.x and world.buildings[j].y == r.y then
        b = world.buildings[j]
        break
      end
    end
    local alpha = 0.94
    if inside and b and inside == b then
      alpha = 0.18
    end
    local h = (b and b.height or 32) + 4
    local x0, y0 = r.x - 0.2, r.y - 0.2
    local x1, y1 = r.x + r.w + 0.2, r.y + r.h + 0.2
    local p1x, p1y = Iso.toScreen(x0, y0, h)
    local p2x, p2y = Iso.toScreen(x1, y0, h)
    local p3x, p3y = Iso.toScreen(x1, y1, h)
    local p4x, p4y = Iso.toScreen(x0, y1, h)
    local mx0, my0 = Iso.toScreen((x0 + x1) * 0.5, y0, h + 14)
    local mx1, my1 = Iso.toScreen((x0 + x1) * 0.5, y1, h + 14)

    love.graphics.setColor(0, 0, 0, 0.2 * alpha)
    love.graphics.polygon("fill", p4x, p4y + 7, p3x, p3y + 7, p3x, p3y, p4x, p4y)

    setc(r.color, alpha)
    love.graphics.polygon("fill", p1x, p1y, mx0, my0, mx1, my1, p4x, p4y)
    setc(Util.darken(r.color, 0.18), alpha)
    love.graphics.polygon("fill", p2x, p2y, mx0, my0, mx1, my1, p3x, p3y)
    setc(Util.lighten(r.color, 0.14), alpha)
    love.graphics.setLineWidth(2)
    love.graphics.line(mx0, my0, mx1, my1)
    love.graphics.setLineWidth(1)
    love.graphics.setColor(0, 0, 0, 0.28 * alpha)
    love.graphics.polygon("line", p1x, p1y, p2x, p2y, p3x, p3y, p4x, p4y)
    -- shingle courses
    love.graphics.setColor(0, 0, 0, 0.12 * alpha)
    for s = 1, 4 do
      local t = s / 5
      local ax = Util.lerp(p4x, mx1, t)
      local ay = Util.lerp(p4y, my1, t)
      local bx = Util.lerp(p3x, mx1, t)
      local by = Util.lerp(p3y, my1, t)
      love.graphics.line(ax, ay, bx, by)
    end
  end
end

function Render.overlays(game)
  if not game.camera or not game.horses then return end
  for i = 1, #game.horses do
    local h = game.horses[i]
    if not h.hidden then
      Icons.drawHorseNeeds(game.camera, h, game.world, game.time)
    end
  end
  if game.helpers then
    for i = 1, #game.helpers do
      local helper = game.helpers[i]
      if helper.task and helper.horseId then
        local horse
        for j = 1, #game.horses do
          if game.horses[j].id == helper.horseId then horse = game.horses[j] break end
        end
        Icons.drawHelperBadge(game.camera, helper, horse, game.time)
      end
    end
  end
end

function Render.particles(game)
  for i = 1, #game.particles do
    local p = game.particles[i]
    local sx, sy = Iso.toScreen(p.x, p.y, p.z or 0)
    love.graphics.setColor(p.r, p.g, p.b, p.a)
    love.graphics.circle("fill", sx, sy, p.s)
  end
end

function Render.hoverTile(game)
  if not game.hoverTile then return end
  local tx, ty = game.hoverTile.x, game.hoverTile.y
  local sx, sy = Iso.toScreen(tx + 0.5, ty + 0.5)
  love.graphics.setColor(1, 1, 1, 0.18)
  Iso.diamond(sx, sy, Iso.TW * 0.5, Iso.TH * 0.5)
end

function Render.minimap(world, game, x, y, size)
  local mw, mh = size, size
  love.graphics.setColor(0.08, 0.07, 0.06, 0.75)
  love.graphics.rectangle("fill", x, y, mw, mh, 6, 6)
  love.graphics.setColor(0.72, 0.58, 0.36, 0.6)
  love.graphics.rectangle("line", x, y, mw, mh, 6, 6)

  local sx = (mw - 8) / world.w
  local sy = (mh - 8) / world.h
  for ty = 0, world.h - 1, 2 do
    for tx = 0, world.w - 1, 2 do
      local tile = world:get(tx, ty)
      local col = tileColors(tile, tx, ty, world.seed)
      if world.fence[tx + ty * world.w] then
        col = Palette.fence
      end
      love.graphics.setColor(col[1], col[2], col[3], 0.9)
      love.graphics.rectangle("fill", x + 4 + tx * sx, y + 4 + ty * sy, sx * 2, sy * 2)
    end
  end
  for i = 1, #game.horses do
    local h = game.horses[i]
    love.graphics.setColor(0.85, 0.55, 0.25)
    love.graphics.circle("fill", x + 4 + h.x * sx, y + 4 + h.y * sy, 2)
  end
  for i = 1, #game.kids do
    local k = game.kids[i]
    if k.state ~= "gone" then
      love.graphics.setColor(0.4, 0.7, 0.95)
      love.graphics.circle("fill", x + 4 + k.x * sx, y + 4 + k.y * sy, 1.6)
    end
  end
  love.graphics.setColor(1, 1, 1)
  love.graphics.circle("fill", x + 4 + game.player.x * sx, y + 4 + game.player.y * sy, 2.4)
end

function Render.sky(hour)
  local t
  local c
  if hour < 9 then
    t = (hour - 7) / 2
    c = Util.mix(Palette.skyDawn, Palette.skyDay, Util.clamp(t, 0, 1))
  elseif hour > 17 then
    t = (hour - 17) / 2
    c = Util.mix(Palette.skyDay, Palette.skyDusk, Util.clamp(t, 0, 1))
  else
    c = Palette.skyDay
  end
  love.graphics.clear(c[1] * 0.45, c[2] * 0.5, c[3] * 0.42)
end

function Render.dayTint(hour)
  local sw, sh = love.graphics.getDimensions()
  if hour < 8.5 then
    local a = (8.5 - hour) * 0.12
    love.graphics.setColor(0.95, 0.55, 0.30, a)
    love.graphics.rectangle("fill", 0, 0, sw, sh)
  elseif hour > 17.2 then
    local a = (hour - 17.2) * 0.16
    love.graphics.setColor(0.35, 0.16, 0.22, a)
    love.graphics.rectangle("fill", 0, 0, sw, sh)
  end
end

return Render
