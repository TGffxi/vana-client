-- GCInclude initialization compatibility and manual GCDisplay equipment controls.
local M = {}
-- Translate only the recognizable three-call initialization block.
-- Other delayed actions are not translated or scheduled.
function M.prepare(path, source)
  if not path:lower():match("/gcinclude%.lua$") then return source end
  local pattern = "(function%s+gcinclude%.Initialize%s*%(%s*%)%s*)"
    .. "gcdisplay%.Initialize:once%(%s*2%s*%);?%s*"
    .. "gcinclude%.SetVariables:once%(%s*2%s*%);?%s*"
    .. "gcinclude%.SetAlias:once%(%s*2%s*%);?%s*(end)"
  return (source:gsub(pattern, "%1gcdisplay.Initialize(); gcinclude.SetVariables(); gcinclude.SetAlias(); %2", 1))
end

local allowed = { AutoDW="toggle", DTset="toggle", Kite="toggle", TH="toggle", Proc="toggle",
  MeleeSet="cycle", MH="cycle", OH="cycle", Ammo="cycle" }
local order = {"MeleeSet","MH","OH","Ammo","AutoDW","DTset","Kite","TH","Proc"}
function M.attach(d, report)
  local active, initialized, registered = true, false, {}
  local id = "lac_equipment_modes"
  local bridge = {}
  local function wrap_create(method, kind)
    local f = d[method]
    if type(f) ~= "function" then return end
    d[method] = function(name, ...)
      local result = table.pack(f(name, ...))
      if allowed[name] == kind then registered[name] = kind end
      return table.unpack(result, 1, result.n)
    end
  end
  wrap_create("CreateToggle", "toggle")
  wrap_create("CreateCycle", "cycle")
  local init, unload = d.Initialize, d.Unload
  if type(init) == "function" then
    d.Initialize = function(...)
      if initialized then return end
      local results = table.pack(init(...))
      initialized = true
      return table.unpack(results, 1, results.n)
    end
  end
  if type(unload) == "function" then
    d.Unload = function(...)
      if not initialized then return end
      initialized = false
      return unload(...)
    end
  end
  local function value(name, kind)
    if kind == "toggle" and type(d.GetToggle) == "function" then
      local v = d.GetToggle(name)
      if type(v) == "boolean" then return v and "On" or "Off" end
    elseif kind == "cycle" and type(d.GetCycle) == "function" then
      local v = d.GetCycle(name)
      if type(v) == "string" and v ~= "Unknown" then return v end
    end
  end
  local function entries()
    local out = {}
    for _, name in ipairs(order) do
      local kind = registered[name]
      if kind then
        local v = value(name, kind)
        if v then out[#out+1] = {name=name,kind=kind,value=v} end
      end
    end
    return out
  end
  local function available()
    return type(ui) == "table" and type(ui.window) == "function" and type(ui.on) == "function"
      and type(ui.open) == "function" and type(ui.close) == "function" and type(ui.is_open) == "function"
  end
  local function render()
    local elements = {}
    for _, e in ipairs(entries()) do
      elements[#elements+1] = {type="buttons",id=e.name,items={e.name .. ": " .. e.value}}
    end
    if #elements == 0 then elements[1] = {type="text",text="No supported equipment modes registered."} end
    elements[#elements+1] = {type="buttons",id="close",items={"Close"}}
    ui.window(id, {title="LuAshitacast equipment",width=300,elements=elements})
  end
  function bridge.refresh()
    if active and available() and ui.is_open(id) then render() end
  end
  function bridge.toggle(save)
    if not active or not available() then report("Equipment modes window is unavailable.") return end
    if ui.is_open(id) then ui.close(id) return end
    render()
    ui.on(id, function(_, event)
      if not active or event.kind ~= "press" or event.index ~= 1 then return end
      if event.id == "close" then ui.close(id) return end
      local kind = registered[event.id]
      if not kind or not value(event.id, kind) then return end
      local f = kind == "toggle" and d.AdvanceToggle or d.AdvanceCycle
      if type(f) ~= "function" then return end
      local ok, err = pcall(f, event.id)
      if not ok then report("Equipment mode: " .. tostring(err)) return end
      if save then save() end
      render()
    end)
    ui.open(id)
  end
  function bridge.close()
    active = false
    if available() then ui.close(id) end
  end
  return bridge
end
return M
