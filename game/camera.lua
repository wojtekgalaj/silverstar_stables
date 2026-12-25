local Util = require("game.util")
local Iso = require("game.iso")

local Camera = {}
Camera.__index = Camera

function Camera.new()
  local self = setmetatable({}, Camera)
  self.x = 0
  self.y = 0
  self.zoom = 1
  self.targetZoom = 1
  self.follow = true
  return self
end

function Camera:setIso(ix, iy)
  self.x = ix
  self.y = iy
end

function Camera:lookAtWorld(wx, wy)
  local ix, iy = Iso.toScreen(wx, wy)
  self:setIso(ix, iy)
end

function Camera:update(dt, targetIx, targetIy)
  self.zoom = Util.lerp(self.zoom, self.targetZoom, 1 - math.exp(-10 * dt))
  if self.follow and targetIx then
    local k = 1 - math.exp(-8 * dt)
    self.x = Util.lerp(self.x, targetIx, k)
    self.y = Util.lerp(self.y, targetIy, k)
  end
end

function Camera:worldToScreen(wx, wy, wz)
  local ix, iy = Iso.toScreen(wx, wy, wz)
  return self:isoToScreen(ix, iy)
end

function Camera:isoToScreen(ix, iy)
  local sw, sh = love.graphics.getDimensions()
  return (ix - self.x) * self.zoom + sw * 0.5, (iy - self.y) * self.zoom + sh * 0.5
end

function Camera:screenToIso(sx, sy)
  local sw, sh = love.graphics.getDimensions()
  local ix = (sx - sw * 0.5) / self.zoom + self.x
  local iy = (sy - sh * 0.5) / self.zoom + self.y
  return ix, iy
end

function Camera:screenToWorld(sx, sy)
  local ix, iy = self:screenToIso(sx, sy)
  return Iso.toWorld(ix, iy)
end

function Camera:apply()
  local sw, sh = love.graphics.getDimensions()
  love.graphics.push()
  love.graphics.translate(sw * 0.5, sh * 0.5)
  love.graphics.scale(self.zoom)
  love.graphics.translate(-self.x, -self.y)
end

function Camera:clear()
  love.graphics.pop()
end

function Camera:visibleBounds(margin)
  margin = margin or 4
  local sw, sh = love.graphics.getDimensions()
  local x0, y0 = self:screenToWorld(0, 0)
  local x1, y1 = self:screenToWorld(sw, 0)
  local x2, y2 = self:screenToWorld(0, sh)
  local x3, y3 = self:screenToWorld(sw, sh)
  local minx = math.min(x0, x1, x2, x3) - margin
  local maxx = math.max(x0, x1, x2, x3) + margin
  local miny = math.min(y0, y1, y2, y3) - margin
  local maxy = math.max(y0, y1, y2, y3) + margin
  return minx, miny, maxx, maxy
end

function Camera:zoomBy(delta)
  self.targetZoom = Util.clamp(self.targetZoom + delta, 0.75, 1.85)
end

return Camera
