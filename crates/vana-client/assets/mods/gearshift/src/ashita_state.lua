-- Native equivalents of the state-only common libraries used by imported profiles.
-- These read Vana's documented game state, not the network or process memory.
local M = {}

local function event_factory(report)
  local event = {}
  function event.new()
    local persistent, once = {}, {}
    local obj = {}
    function obj:register(fn) assert(type(fn) == "function") persistent[fn] = true end
    function obj:once(fn) assert(type(fn) == "function") once[fn] = true end
    function obj:unregister(fn) persistent[fn], once[fn] = nil, nil end
    function obj:trigger(...)
      local snapshot = {}
      for fn in pairs(persistent) do snapshot[#snapshot + 1] = fn end
      local pending = once
      once = {}
      local function run(fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok then report("State event: " .. tostring(err)) end
      end
      for _, fn in ipairs(snapshot) do if persistent[fn] then run(fn, ...) end end
      for fn in pairs(pending) do run(fn, ...) end
    end
    return obj
  end
  return event
end

function M.new(game, res, report)
  local event = event_factory(report)
  local buffs, gain, loss = {}, event.new(), event.new()
  local main_change, sub_change, zone_change = event.new(), event.new(), event.new()
  local function counts()
    local result = {}
    for _, b in ipairs(game.buffs() or {}) do
      if type(b.id) == "number" and b.id ~= 0 and b.id ~= 255 then
        result[b.id] = (result[b.id] or 0) + 1
      end
    end
    return result
  end
  local p = game.player()
  local main, sub, zone = p.main_job, p.sub_job, p.zone
  for id, count in pairs(counts()) do buffs[id] = count end
  local bridge = { modules = {
    event = event, buffchange = { buffs = buffs, buffGain = gain, buffLoss = loss },
    jobchange = { onMainJobChange = main_change, onSubJobChange = sub_change },
    zonechange = zone_change,
  } }
  function bridge.refresh()
    local new = counts()
    local old = {}
    for id, n in pairs(buffs) do old[id] = n buffs[id] = nil end
    for id, n in pairs(new) do buffs[id] = n end
    -- All handlers see the complete new snapshot. Duplicated effects count individually.
    for id, n in pairs(old) do
      for _ = 1, n - (new[id] or 0) do loss:trigger(id) end
    end
    for id, n in pairs(new) do
      for _ = 1, n - (old[id] or 0) do gain:trigger(id) end
    end
    local player = game.player()
    if player.main_job and player.main_job ~= 0 and player.main_job ~= main then
      main = player.main_job
      main_change:trigger(res.job(main))
    end
    if player.sub_job and player.sub_job ~= sub then
      sub = player.sub_job
      sub_change:trigger(res.job(sub))
    end
    if player.zone and player.zone ~= zone then
      local previous = zone
      zone = player.zone
      zone_change:trigger(zone, previous)
    end
  end
  return bridge
end
return M
