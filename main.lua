local Game = require("game.game")

function love.load()
  love.graphics.setDefaultFilter("linear", "linear")
  love.keyboard.setKeyRepeat(true)
  Game.load()
end

function love.update(dt)
  Game.update(dt)
end

function love.draw()
  Game.draw()
end

function love.keypressed(key, scancode, isrepeat)
  Game.keypressed(key, isrepeat)
end

function love.keyreleased(key)
  Game.keyreleased(key)
end

function love.mousepressed(x, y, button)
  Game.mousepressed(x, y, button)
end

function love.mousereleased(x, y, button)
  Game.mousereleased(x, y, button)
end

function love.mousemoved(x, y, dx, dy)
  Game.mousemoved(x, y, dx, dy)
end

function love.wheelmoved(x, y)
  Game.wheelmoved(x, y)
end

function love.resize(w, h)
  Game.resize(w, h)
end

function love.quit()
  Game.quit()
end
