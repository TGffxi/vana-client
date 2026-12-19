-- Persist user-selected equipment modes, not executable Lua or automation state.
local M = {}
local toggles = { "AutoDW", "DTset", "Kite", "TH", "Proc" }
local cycles = { "MeleeSet", "MH", "OH", "Ammo" }

local function safe_component(value)
  -- Encode every non-alphanumeric byte; avoid collisions and path separators.
  return (tostring(value):gsub("([^%w])", function(c) return ("_%02X"):format(c:byte()) end))
end

function M.open(fs, json, player, path, display, report)
  if not fs.write or not json or not player.id or not player.main_job then return nil end
  if type(display.GetToggle) ~= "function" or type(display.GetCycle) ~= "function"
    or type(display.AdvanceToggle) ~= "function" or type(display.SetCycle) ~= "function" then return nil end
  local file = "profile-settings/" .. safe_component(player.id) .. "/" .. safe_component(player.main_job)
    .. "/" .. safe_component(path) .. ".json"
  local bridge = { path = file }
  local previous
  local function snapshot()
    local state = { version = 1, toggles = {}, cycles = {} }
    for _, name in ipairs(toggles) do
      local v = display.GetToggle(name)
      if type(v) == "boolean" then state.toggles[name] = v end
    end
    for _, name in ipairs(cycles) do
      local v = display.GetCycle(name)
      if type(v) == "string" and v ~= "Unknown" then state.cycles[name] = v end
    end
    return json.encode(state)
  end
  local function guarded(fn)
    local ok, err = pcall(fn)
    if not ok then report("Profile settings: " .. tostring(err)) end
    return ok
  end
  function bridge.restore()
    return guarded(function()
      local raw = fs.read(file)
      if raw then
        local state = json.decode(raw)
        assert(type(state) == "table" and state.version == 1, "unsupported settings format")
        local ts = type(state.toggles) == "table" and state.toggles or {}
        local cs = type(state.cycles) == "table" and state.cycles or {}
        for _, name in ipairs(toggles) do
          local current, wanted = display.GetToggle(name), ts[name]
          if type(current) == "boolean" and type(wanted) == "boolean" and current ~= wanted then
            display.AdvanceToggle(name)
          end
        end
        for _, name in ipairs(cycles) do
          if type(cs[name]) == "string" and display.GetCycle(name) ~= cs[name] then
            display.SetCycle(name, cs[name])
          end
        end
      end
      previous = snapshot()
    end)
  end
  function bridge.save()
    return guarded(function()
      local current = snapshot()
      if current ~= previous then
        fs.write(file, current)
        previous = current
      end
    end)
  end
  return bridge
end
return M
