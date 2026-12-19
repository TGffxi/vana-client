-- Small profile-scoped Ashita display bridge. Uses Vana's existing text renderer.
-- Only display events are supported here; no packet or input interception.
local texts = require("src.texts")
local M = {}

local function rgba(n, default)
  if type(n) ~= "number" then n = default end
  n = math.floor(n)
  return { red = (n >> 16) & 255, green = (n >> 8) & 255, blue = n & 255, alpha = (n >> 24) & 255 }
end

local function colours(value)
  return (tostring(value or ""):gsub("|c(%x%x%x%x%x%x%x%x)|", function(hex)
    local c = rgba(tonumber(hex, 16), 0xFFFFFFFF)
    return ("\\cs(%d,%d,%d)"):format(c.red, c.green, c.blue)
  end):gsub("|r", "\\cr"))
end

function M.new(report)
  local objects, handlers = {}, { d3d_present = {}, command = {} }
  local warned = {}
  local bridge = { fonts = {}, events = {} }
  function bridge.fonts.new(cfg)
    cfg = cfg or {}
    local fg = rgba(cfg.color, 0xFFFFFFFF)
    fg.size = tonumber(cfg.font_height) or 12
    local bg = rgba(cfg.background and cfg.background.color, 0xFF000000)
    bg.visible = cfg.background and cfg.background.visible == true or false
    local box = texts.new("", { pos = { x = cfg.position_x or 0, y = cfg.position_y or 0 }, text = fg, bg = bg })
    local state = { visible = cfg.visible ~= false, text = "" }
    local obj = {}
    local function destroy()
      if objects[obj] then box:destroy() objects[obj] = nil end
    end
    objects[obj] = destroy
    setmetatable(obj, {
      __index = function(_, k) if k == "destroy" then return destroy end return state[k] end,
      __newindex = function(_, k, v)
        if state[k] == v or not objects[obj] then return end
        state[k] = v
        if k == "text" then box:text(colours(v))
        elseif k == "visible" then box:visible(not not v)
        end
      end,
    })
    if state.visible then box:show() end
    return obj
  end
  function bridge.events.register(kind, id, callback)
    if not handlers[kind] then
      if not warned[kind] then warned[kind] = true report("Unsupported Ashita event: " .. tostring(kind)) end
      return
    end
    assert(type(id) == "string" and type(callback) == "function", "invalid display event")
    handlers[kind][id] = callback
  end
  function bridge.events.unregister(kind, id)
    if handlers[kind] then handlers[kind][id] = nil end
  end
  local function dispatch(kind, event)
    local snapshot = {}
    for id, callback in pairs(handlers[kind]) do snapshot[id] = callback end
    for id, callback in pairs(snapshot) do
      if handlers[kind][id] == callback then
        local ok, err = pcall(callback, event)
        if not ok then
          handlers[kind][id] = nil
          report("Ashita display event " .. id .. ": " .. tostring(err))
        end
      end
    end
  end
  function bridge.frame() dispatch("d3d_present", {}) end
  function bridge.command(line) dispatch("command", { command = line, blocked = false }) end
  function bridge.clear()
    local snapshot = {}
    for _, destroy in pairs(objects) do snapshot[#snapshot + 1] = destroy end
    for _, destroy in ipairs(snapshot) do destroy() end
    handlers = { d3d_present = {}, command = {} }
  end
  return bridge
end
return M
