-- Native FFXI bindings. Keep the two target actions distinct.
local M = {
  move = { up = "numpad8", down = "numpad2", left = "numpad4", right = "numpad6" },
  cam = { up = "up", down = "down", left = "left", right = "right" },
  buttons = {
    { id = "target", label = "Num 0", key = "numpad0" },
    { id = "next", label = "Tab", key = "tab" },
    { id = "accept", label = "OK", key = "enter" },
    { id = "cancel", label = "Cancel", key = "escape" },
    { id = "menu", label = "Menu", key = "numpad-" },
  },
}
-- Slot 10 is the keyboard's 0, not the number pad. Each tap is one native macro key.
function M.macro_key(row, slot)
  if (row ~= "ctrl" and row ~= "alt") or slot < 1 or slot > 10 or slot % 1 ~= 0 then return nil end
  return row .. "+" .. tostring(slot % 10)
end
local held = {}
local nav_dir, nav_time = nil, 0
local function send(k, down)
  if (held[k] == true) ~= down then
    input.send(k, down)
    held[k] = down or nil
  end
end
function M.clear(hat)
  for _, k in pairs(hat) do send(k, false) end
end
function M.reset_nav()
  nav_dir, nav_time = nil, 0
end
function M.clear_all()
  M.clear(M.move)
  M.clear(M.cam)
  M.reset_nav()
end
function M.active(_, x, y, dead)
  local mag = math.sqrt(x*x+y*y)
  if mag <= dead then return {up=false,down=false,left=false,right=false} end
  local nx, ny = x/mag, y/mag
  return { up=ny < -0.38, down=ny > 0.38, left=nx < -0.38, right=nx > 0.38 }
end
function M.apply(hat, x, y, dead)
  local a = M.active(hat,x,y,dead)
  for d,k in pairs(hat) do send(k,a[d]) end
end
-- Explicit menu repeat, cardinal direction only. Never drive the camera in menu mode.
function M.navigate(x,y,dead,dt)
  M.clear(M.cam)
  local dir
  if x*x+y*y > dead*dead then
    if math.abs(x)>math.abs(y) then dir=x>0 and "right" or "left"
    else dir=y>0 and "down" or "up" end
  end
  if not dir then M.reset_nav(); return end
  if dir ~= nav_dir then
    input.press(M.cam[dir])
    nav_dir, nav_time = dir, 0.32
  else
    nav_time = nav_time - math.min(dt or 0,0.10)
    if nav_time <= 0 then
      input.press(M.cam[dir])
      nav_time = 0.12
    end
  end
end
return M
