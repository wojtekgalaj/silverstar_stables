local Iso = {
  TW = 64,
  TH = 32,
}

function Iso.toScreen(x, y, z)
  z = z or 0
  return (x - y) * (Iso.TW * 0.5), (x + y) * (Iso.TH * 0.5) - z
end

function Iso.toWorld(sx, sy)
  local a = sx / (Iso.TW * 0.5)
  local b = sy / (Iso.TH * 0.5)
  return (a + b) * 0.5, (b - a) * 0.5
end

function Iso.depth(x, y)
  return x + y
end

function Iso.tileCenter(tx, ty)
  return tx + 0.5, ty + 0.5
end

function Iso.diamond(sx, sy, hw, hh)
  love.graphics.polygon("fill", sx, sy - hh, sx + hw, sy, sx, sy + hh, sx - hw, sy)
end

function Iso.diamondLine(sx, sy, hw, hh)
  love.graphics.polygon("line", sx, sy - hh, sx + hw, sy, sx, sy + hh, sx - hw, sy)
end

return Iso
