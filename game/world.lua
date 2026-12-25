local Util = require("game.util")
local Palette = require("game.palette")

local World = {}
World.__index = World

World.TILE = {
  GRASS = 1,
  DIRT = 2,
  PATH = 3,
  SAND = 4,
  WOOD = 5,
  STRAW = 6,
  WATER = 7,
  STONE = 8,
  FLOWER = 9,
}

local T = World.TILE

local function idx(self, x, y)
  return x + y * self.w
end

function World.new(seed)
  local self = setmetatable({}, World)
  self.seed = seed or os.time()
  self.rng = Util.rng(self.seed)
  self.w = 42
  self.h = 42
  self.layoutVersion = 2
  self.tiles = {}
  self.blocked = {}
  self.fence = {}
  self.objects = {}
  self.buildings = {}
  self.stalls = {}
  self.zones = {}
  self.gates = {}
  self.roofs = {}
  self:generate()
  return self
end

function World:inBounds(x, y)
  return x >= 0 and y >= 0 and x < self.w and y < self.h
end

function World:get(x, y)
  if not self:inBounds(x, y) then return T.GRASS end
  return self.tiles[idx(self, x, y)]
end

function World:set(x, y, tile)
  if self:inBounds(x, y) then
    self.tiles[idx(self, x, y)] = tile
  end
end

function World:isBlocked(x, y)
  if not self:inBounds(x, y) then return true end
  return self.blocked[idx(self, x, y)] == true
end

function World:setBlocked(x, y, v)
  if self:inBounds(x, y) then
    self.blocked[idx(self, x, y)] = v and true or false
  end
end

function World:walkable(x, y, opts)
  if not self:inBounds(x, y) then return false end
  if self:get(x, y) == T.WATER then return false end
  if self:isBlocked(x, y) then
    if opts and opts.gates and self.gates[idx(self, x, y)] then
      return true
    end
    return false
  end
  return true
end

function World:fillRect(x0, y0, x1, y1, tile)
  for y = y0, y1 do
    for x = x0, x1 do
      self:set(x, y, tile)
    end
  end
end

function World:blockRect(x0, y0, x1, y1, v)
  for y = y0, y1 do
    for x = x0, x1 do
      self:setBlocked(x, y, v)
    end
  end
end

function World:addObject(obj)
  self.objects[#self.objects + 1] = obj
  if obj.block then
    self:setBlocked(math.floor(obj.x), math.floor(obj.y), true)
  end
  return obj
end

function World:paintPath(points, width)
  width = width or 1
  for i = 1, #points - 1 do
    local x0, y0 = points[i][1], points[i][2]
    local x1, y1 = points[i + 1][1], points[i + 1][2]
    local steps = math.max(math.abs(x1 - x0), math.abs(y1 - y0), 1)
    for s = 0, steps do
      local t = s / steps
      local x = Util.round(Util.lerp(x0, x1, t))
      local y = Util.round(Util.lerp(y0, y1, t))
      for oy = -width, width do
        for ox = -width, width do
          if ox * ox + oy * oy <= width * width + 0.2 then
            local tx, ty = x + ox, y + oy
            if self:inBounds(tx, ty) and self:get(tx, ty) ~= T.WATER then
              local cur = self:get(tx, ty)
              if cur == T.GRASS or cur == T.FLOWER or cur == T.DIRT then
                self:set(tx, ty, T.PATH)
              end
            end
          end
        end
      end
    end
  end
end

function World:addFenceRect(x0, y0, x1, y1, gate)
  local function fenceTile(x, y, isGate)
    if not self:inBounds(x, y) then return end
    local i = idx(self, x, y)
    self.fence[i] = true
    if isGate then
      self.gates[i] = true
      self:setBlocked(x, y, false)
    else
      self:setBlocked(x, y, true)
    end
  end

  local gx, gy
  if gate then gx, gy = gate[1], gate[2] end

  for x = x0, x1 do
    fenceTile(x, y0, gx == x and gy == y0)
    fenceTile(x, y1, gx == x and gy == y1)
  end
  for y = y0 + 1, y1 - 1 do
    fenceTile(x0, y, gx == x0 and gy == y)
    fenceTile(x1, y, gx == x1 and gy == y)
  end
end

function World:addBuilding(b)
  b.x1 = b.x + b.w - 1
  b.y1 = b.y + b.h - 1
  self.buildings[#self.buildings + 1] = b

  local floor = b.floor or T.WOOD
  for y = b.y, b.y1 do
    for x = b.x, b.x1 do
      self:set(x, y, floor)
    end
  end

  for y = b.y, b.y1 do
    for x = b.x, b.x1 do
      local edge = x == b.x or y == b.y or x == b.x1 or y == b.y1
      if edge then
        local isDoor = false
        if b.doors then
          for i = 1, #b.doors do
            if b.doors[i][1] == x and b.doors[i][2] == y then
              isDoor = true
              break
            end
          end
        end
        if isDoor then
          self:setBlocked(x, y, false)
          self.gates[idx(self, x, y)] = true
        else
          self:setBlocked(x, y, true)
        end
      end
    end
  end

  self.roofs[#self.roofs + 1] = {
    x = b.x, y = b.y, w = b.w, h = b.h,
    kind = b.kind,
    color = b.roof or Palette.roof,
  }
  return b
end

function World:inBuilding(wx, wy)
  local tx, ty = math.floor(wx), math.floor(wy)
  for i = 1, #self.buildings do
    local b = self.buildings[i]
    if tx >= b.x and ty >= b.y and tx <= b.x1 and ty <= b.y1 then
      return b
    end
  end
  return nil
end

function World:zoneAt(wx, wy)
  for name, z in pairs(self.zones) do
    if wx >= z.x and wy >= z.y and wx <= z.x + z.w and wy <= z.y + z.h then
      return name, z
    end
  end
  return nil
end

function World:randomInZone(name)
  local z = self.zones[name]
  if not z then return self.w * 0.5, self.h * 0.5 end
  for _ = 1, 40 do
    local x = z.x + 1 + self.rng:next() * math.max(1, z.w - 2)
    local y = z.y + 1 + self.rng:next() * math.max(1, z.h - 2)
    if self:walkable(math.floor(x), math.floor(y), { gates = true }) then
      return x, y
    end
  end
  return z.x + z.w * 0.5, z.y + z.h * 0.5
end

function World:generate()
  local rng = self.rng
  local w, h = self.w, self.h

  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local n = Util.hash2(x, y, self.seed)
      local tile = T.GRASS
      if n > 0.92 then tile = T.FLOWER end
      self.tiles[idx(self, x, y)] = tile
      self.blocked[idx(self, x, y)] = false
    end
  end

  -- compact ranch so care, registration, and classes stay close together
  local yard = { x = 11, y = 23, w = 13, h = 8 }
  local stable = { x = 9, y = 12, w = 13, h = 10 }
  local arena = { x = 25, y = 23, w = 13, h = 12 }
  local paddock = { x = 3, y = 31, w = 12, h = 8 }
  local pasture = { x = 3, y = 3, w = 16, h = 8 }
  local office = { x = 3, y = 23, w = 7, h = 6 }
  local haybarn = { x = 24, y = 17, w = 7, h = 5 }
  local tack = { x = 23, y = 12, w = 5, h = 5 }
  local paddockA = paddock
  local paddockB = paddock

  self.zones.yard = yard
  self.zones.stable = { x = stable.x, y = stable.y, w = stable.w, h = stable.h }
  self.zones.arena = arena
  self.zones.paddock = paddock
  self.zones.paddockA = paddock
  self.zones.pasture = pasture
  self.zones.office = office
  self.zones.entrance = { x = 16, y = 34, w = 8, h = 6 }

  local pondX, pondY = 6, 5
  for y = pondY, pondY + 2 do
    for x = pondX, pondX + 3 do
      self:set(x, y, T.WATER)
      self:setBlocked(x, y, true)
    end
  end

  -- yard dirt
  self:fillRect(yard.x, yard.y, yard.x + yard.w - 1, yard.y + yard.h - 1, T.DIRT)

  for y = paddock.y + 1, paddock.y + paddock.h - 2 do
    for x = paddock.x + 1, paddock.x + paddock.w - 2 do
      if rng:chance(0.35) then self:set(x, y, T.DIRT) end
    end
  end

  -- arena sand oval-ish
  local acx, acy = arena.x + arena.w * 0.5, arena.y + arena.h * 0.5
  for y = arena.y, arena.y + arena.h - 1 do
    for x = arena.x, arena.x + arena.w - 1 do
      local dx = (x + 0.5 - acx) / (arena.w * 0.48)
      local dy = (y + 0.5 - acy) / (arena.h * 0.48)
      if dx * dx + dy * dy <= 1 then
        self:set(x, y, T.SAND)
      end
    end
  end

  -- buildings
  local doorStable = { stable.x + math.floor(stable.w / 2), stable.y + stable.h - 1 }
  self:addBuilding({
    kind = "stable",
    name = "Main Stable",
    x = stable.x, y = stable.y, w = stable.w, h = stable.h,
    floor = T.STRAW,
    doors = { doorStable, { doorStable[1] + 1, doorStable[2] } },
    wall = Palette.barn,
    roof = Palette.roof,
    height = 46,
  })

  self:addBuilding({
    kind = "office",
    name = "School Office",
    x = office.x, y = office.y, w = office.w, h = office.h,
    floor = T.WOOD,
    doors = { { office.x + office.w - 1, office.y + 3 } },
    wall = Palette.office,
    roof = { 0.38, 0.28, 0.22 },
    height = 36,
  })

  self:addBuilding({
    kind = "haybarn",
    name = "Hay Barn",
    x = haybarn.x, y = haybarn.y, w = haybarn.w, h = haybarn.h,
    floor = T.WOOD,
    doors = { { haybarn.x + 2, haybarn.y + haybarn.h - 1 } },
    wall = { 0.58, 0.42, 0.24 },
    roof = { 0.46, 0.32, 0.18 },
    height = 40,
  })

  self:addBuilding({
    kind = "tack",
    name = "Tack Room",
    x = tack.x, y = tack.y, w = tack.w, h = tack.h,
    floor = T.WOOD,
    doors = { { tack.x + math.floor(tack.w / 2), tack.y + tack.h - 1 } },
    wall = { 0.64, 0.50, 0.34 },
    roof = Palette.roofDark,
    height = 32,
  })

  local stallId = 1
  local stallSpots = {
    { stable.x + 1, stable.y + 1 },
    { stable.x + 1, stable.y + 5 },
    { stable.x + stable.w - 4, stable.y + 1 },
    { stable.x + stable.w - 4, stable.y + 5 },
  }
  for i = 1, #stallSpots do
    local stall = {
      id = stallId,
      x = stallSpots[i][1], y = stallSpots[i][2], w = 3, h = 3,
      dirty = rng:range(0.15, 0.5),
      horseId = nil,
    }
    self.stalls[#self.stalls + 1] = stall
    stallId = stallId + 1
    self:addObject({
      kind = "hitch",
      x = stall.x + 1.5,
      y = stall.y + 0.6,
      block = false,
    })
  end

  -- fences
  self:addFenceRect(paddock.x, paddock.y, paddock.x + paddock.w - 1, paddock.y + paddock.h - 1,
    { paddock.x + paddock.w - 1, paddock.y + math.floor(paddock.h / 2) })
  self:addFenceRect(pasture.x, pasture.y, pasture.x + pasture.w - 1, pasture.y + pasture.h - 1,
    { pasture.x + math.floor(pasture.w / 2), pasture.y + pasture.h - 1 })
  self:addFenceRect(arena.x, arena.y, arena.x + arena.w - 1, arena.y + arena.h - 1,
    { arena.x, arena.y + math.floor(arena.h / 2) })

  local entranceX = 19
  self:paintPath({
    { entranceX, 41 },
    { entranceX, 32 },
    { yard.x + math.floor(yard.w / 2), yard.y + yard.h - 1 },
    { yard.x + math.floor(yard.w / 2), yard.y + 1 },
    { doorStable[1], doorStable[2] + 1 },
  }, 1)

  self:paintPath({
    { yard.x + yard.w - 1, yard.y + 4 },
    { arena.x, arena.y + math.floor(arena.h / 2) },
  }, 1)

  self:paintPath({
    { yard.x, yard.y + 4 },
    { office.x + office.w, office.y + 3 },
  }, 0)

  self:paintPath({
    { yard.x + 2, yard.y + yard.h - 1 },
    { paddock.x + paddock.w - 1, paddock.y + math.floor(paddock.h / 2) },
  }, 0)

  self:paintPath({
    { haybarn.x + 2, haybarn.y + haybarn.h },
    { arena.x + 2, arena.y },
  }, 0)

  self:paintPath({
    { doorStable[1], stable.y },
    { pasture.x + math.floor(pasture.w / 2), pasture.y + pasture.h - 1 },
  }, 0)

  -- unblocking path tiles that fences might have covered at gates already handled
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      if self:get(x, y) == T.PATH and self.fence[idx(self, x, y)] and not self.gates[idx(self, x, y)] then
        -- keep fence; path stops at fence
      end
    end
  end

  -- props
  local function tryProp(kind, x, y, extra)
    x, y = math.floor(x), math.floor(y)
    if self:walkable(x, y) or kind == "sign" then
      local obj = extra or {}
      obj.kind = kind
      obj.x = x + 0.5
      obj.y = y + 0.5
      if obj.block == nil then obj.block = true end
      self:addObject(obj)
      return obj
    end
  end

  tryProp("trough", paddock.x + 3, paddock.y + 3, { water = rng:range(0.3, 0.8), zone = "paddock" })
  tryProp("trough", pasture.x + 10, pasture.y + 4, { water = rng:range(0.4, 0.9), zone = "pasture" })
  tryProp("trough", stable.x + 6, stable.y + 5, { water = 0.7, zone = "stable", block = false })
  tryProp("pump", yard.x + 2, yard.y + 2, { block = true })
  tryProp("haystack", haybarn.x + 2, haybarn.y + 2, { block = false })
  tryProp("haystack", stable.x + 6, stable.y + 2, { block = false })
  tryProp("bench", yard.x + 3, yard.y + 5, { block = true })
  tryProp("bench", yard.x + 9, yard.y + 5, { block = true })
  tryProp("sign", yard.x + 6, yard.y + 2, { block = false, text = "Yard" })
  tryProp("mounting", yard.x + 10, yard.y + 3, { block = false })
  tryProp("sign", entranceX, 38, { block = false, text = "Silverstar Stables" })
  tryProp("wheelbarrow", stable.x + 6, stable.y + stable.h - 2, { block = false })
  tryProp("jumps", arena.x + 4, arena.y + 4, { block = false })
  tryProp("jumps", arena.x + 8, arena.y + 8, { block = false })
  tryProp("cones", arena.x + 6, arena.y + 6, { block = false })
  tryProp("mounting", arena.x + 2, arena.y + math.floor(arena.h / 2), { block = false })

  -- trees: dense border + scattered
  local function plantTree(x, y)
    if not self:inBounds(x, y) then return end
    if self:isBlocked(x, y) then return end
    local tile = self:get(x, y)
    if tile ~= T.GRASS and tile ~= T.FLOWER then return end
    if self:inBuilding(x + 0.5, y + 0.5) then return end
    local _, zone = self:zoneAt(x + 0.5, y + 0.5)
    if zone and zone ~= self.zones.entrance then
      -- allow some trees in pasture
      if zone ~= self.zones.pasture then return end
    end
    self:addObject({
      kind = "tree",
      x = x + 0.5,
      y = y + 0.5,
      block = true,
      variant = rng:int(1, 4),
      scale = rng:range(0.85, 1.25),
      sway = rng:range(0, 6.28),
    })
  end

  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local border = x < 2 or y < 2 or x >= w - 2 or y >= h - 2
      local n = Util.hash2(x, y, self.seed + 99)
      if border and n > 0.28 then
        plantTree(x, y)
      elseif n > 0.965 then
        plantTree(x, y)
      end
    end
  end

  -- extra pasture trees
  for _ = 1, 4 do
    plantTree(rng:int(pasture.x + 2, pasture.x + pasture.w - 3), rng:int(pasture.y + 2, pasture.y + pasture.h - 3))
  end

  for _ = 1, 14 do
    local x, y = rng:int(3, w - 4), rng:int(3, h - 4)
    if self:get(x, y) == T.GRASS and not self:isBlocked(x, y) then
      self:set(x, y, T.FLOWER)
    end
  end

  self.spawn = {
    player = { x = yard.x + yard.w * 0.5, y = yard.y + yard.h * 0.55 },
    kids = { x = entranceX + 0.5, y = 39.5 },
    wait = { x = office.x + office.w + 1.5, y = office.y + 3.5 },
    register = { x = office.x + office.w + 1.2, y = office.y + 3.2 },
    classWait = { x = yard.x + 4.5, y = yard.y + 5.5 },
    arena = { x = acx, y = acy },
  }

  self.layout = {
    stable = stable,
    yard = yard,
    arena = arena,
    office = office,
    haybarn = haybarn,
    paddock = paddock,
    paddockA = paddock,
    pasture = pasture,
  }
end

function World:stallCenter(stall)
  return stall.x + stall.w * 0.5, stall.y + stall.h * 0.5
end

function World:nearestObject(wx, wy, kind, maxDist)
  maxDist = maxDist or 1.6
  local best, bestD = nil, maxDist
  for i = 1, #self.objects do
    local o = self.objects[i]
    if (not kind or o.kind == kind) then
      local d = Util.dist(wx, wy, o.x, o.y)
      if d < bestD then
        best, bestD = o, d
      end
    end
  end
  return best, bestD
end

function World:nearestStall(wx, wy, maxDist)
  maxDist = maxDist or 2.2
  local best, bestD = nil, maxDist
  for i = 1, #self.stalls do
    local s = self.stalls[i]
    local cx, cy = self:stallCenter(s)
    local d = Util.dist(wx, wy, cx, cy)
    if d < bestD then
      best, bestD = s, d
    end
  end
  return best, bestD
end

function World:serialize()
  local troughs = {}
  for i = 1, #self.objects do
    local o = self.objects[i]
    if o.kind == "trough" then
      troughs[#troughs + 1] = { i = i, water = o.water }
    end
  end
  local stalls = {}
  for i = 1, #self.stalls do
    stalls[i] = { dirty = self.stalls[i].dirty, horseId = self.stalls[i].horseId }
  end
  return { seed = self.seed, troughs = troughs, stalls = stalls }
end

function World:applySave(data)
  if not data then return end
  if data.troughs then
    for i = 1, #data.troughs do
      local t = data.troughs[i]
      if self.objects[t.i] then self.objects[t.i].water = t.water end
    end
  end
  if data.stalls then
    for i = 1, #data.stalls do
      if self.stalls[i] then
        self.stalls[i].dirty = data.stalls[i].dirty
        self.stalls[i].horseId = data.stalls[i].horseId
      end
    end
  end
end

return World
