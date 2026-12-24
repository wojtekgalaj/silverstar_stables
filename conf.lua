function love.conf(t)
  t.identity = "silverstar_stables"
  t.version = "11.5"
  t.console = false

  t.window.title = "Silverstar Stables"
  t.window.width = 1366
  t.window.height = 768
  t.window.resizable = true
  t.window.minwidth = 960
  t.window.minheight = 540
  t.window.vsync = 1
  t.window.msaa = 2

  t.modules.joystick = false
  t.modules.physics = false
end
