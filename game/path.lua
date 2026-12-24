local Path = {}

local function key(x, y, w)
  return x + y * w
end

function Path.find(world, x0, y0, x1, y1, opts)
  opts = opts or {}
  x0, y0 = math.floor(x0), math.floor(y0)
  x1, y1 = math.floor(x1), math.floor(y1)
  if not world:inBounds(x0, y0) or not world:inBounds(x1, y1) then
    return nil
  end
  if not world:walkable(x1, y1, opts) then
    local found = false
    for r = 1, 3 do
      for dy = -r, r do
        for dx = -r, r do
          local nx, ny = x1 + dx, y1 + dy
          if world:walkable(nx, ny, opts) then
            x1, y1 = nx, ny
            found = true
            break
          end
        end
        if found then break end
      end
      if found then break end
    end
    if not found then return nil end
  end
  if x0 == x1 and y0 == y1 then
    return { { x = x0 + 0.5, y = y0 + 0.5 } }
  end

  local w, h = world.w, world.h
  local open = { { x = x0, y = y0, g = 0, f = 0 } }
  local came = {}
  local gScore = {}
  local closed = {}
  gScore[key(x0, y0, w)] = 0

  local function heur(x, y)
    local dx, dy = math.abs(x - x1), math.abs(y - y1)
    return (dx + dy) + (math.sqrt(2) - 2) * math.min(dx, dy)
  end

  local dirs = {
    { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 },
    { 1, 1, 1.414 }, { 1, -1, 1.414 }, { -1, 1, 1.414 }, { -1, -1, 1.414 },
  }

  local steps = 0
  while #open > 0 and steps < 4000 do
    steps = steps + 1
    local bestI, bestF = 1, open[1].f
    for i = 2, #open do
      if open[i].f < bestF then
        bestI, bestF = i, open[i].f
      end
    end
    local cur = table.remove(open, bestI)
    local ck = key(cur.x, cur.y, w)
    if not closed[ck] then
      closed[ck] = true
      if cur.x == x1 and cur.y == y1 then
        local path = {}
        local k = ck
        local cx, cy = cur.x, cur.y
        while k do
          table.insert(path, 1, { x = cx + 0.5, y = cy + 0.5 })
          local prev = came[k]
          if not prev then break end
          cx, cy = prev.x, prev.y
          k = key(cx, cy, w)
        end
        return path
      end

      for i = 1, #dirs do
        local d = dirs[i]
        local nx, ny = cur.x + d[1], cur.y + d[2]
        if world:walkable(nx, ny, opts) then
          if d[1] ~= 0 and d[2] ~= 0 then
            if not world:walkable(cur.x + d[1], cur.y, opts) or not world:walkable(cur.x, cur.y + d[2], opts) then
              goto continue
            end
          end
          local nk = key(nx, ny, w)
          if not closed[nk] then
            local tentative = cur.g + d[3]
            if not gScore[nk] or tentative < gScore[nk] then
              gScore[nk] = tentative
              came[nk] = { x = cur.x, y = cur.y }
              open[#open + 1] = { x = nx, y = ny, g = tentative, f = tentative + heur(nx, ny) }
            end
          end
        end
        ::continue::
      end
    end
  end
  return nil
end

function Path.follow(entity, dt, speed)
  if not entity.path or entity.pathIndex > #entity.path then
    entity.moving = false
    return true
  end
  local node = entity.path[entity.pathIndex]
  local dx, dy = node.x - entity.x, node.y - entity.y
  local dist = math.sqrt(dx * dx + dy * dy)
  if dist < 0.08 then
    entity.pathIndex = entity.pathIndex + 1
    if entity.pathIndex > #entity.path then
      entity.moving = false
      entity.path = nil
      return true
    end
    return false
  end
  local step = speed * dt
  if step >= dist then
    entity.x, entity.y = node.x, node.y
  else
    entity.x = entity.x + dx / dist * step
    entity.y = entity.y + dy / dist * step
  end
  entity.facing = dx >= 0 and 1 or -1
  if math.abs(dx) + math.abs(dy) > 0 then
    entity.dirx, entity.diry = dx / dist, dy / dist
  end
  entity.moving = true
  return false
end

return Path
