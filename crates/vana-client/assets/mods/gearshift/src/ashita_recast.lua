-- Read-only adapter for documented cooldown state.
-- Native state uses seconds and recast IDs; Ashita exposes 60 Hz timer
-- units and a 32-entry indexed view. This is a virtual view, not native
-- memory ordering. Shared recasts cannot uniquely identify an ability.
local M = {}
local function ticks(seconds)
  if type(seconds) ~= "number" or seconds ~= seconds or seconds == math.huge then return nil end
  return math.max(0, math.ceil(seconds * 60))
end
local function valid_id(id)
  return type(id) == "number" and id >= 0 and id <= 65535 and id % 1 == 0
end
function M.new(game, res)
  local api = {}
  local function read()
    if type(game.recasts) ~= "function" then return nil end
    return game.recasts()
  end
  local function list()
    local state = read()
    if not state or type(state.abilities) ~= "table" then return nil end
    local ids = {}
    for id in pairs(state.abilities) do
      if valid_id(id) and id ~= 0 and id ~= 900 then ids[#ids + 1] = id end
    end
    table.sort(ids)
    -- Index 0 is reserved for timer ID 0, as in the original API.
    local result = { [0] = 0 }
    for i = 1, math.min(31, #ids) do result[i] = ids[i] end
    return result, state
  end
  function api:GetSpellTimer(id)
    if not valid_id(id) then return nil end
    local state = read()
    if not state or type(state.spells) ~= "table" then return nil end
    return ticks(state.spells[id] or 0)
  end
  function api:GetAbilityTimerId(index)
    if not valid_id(index) or index > 31 then return nil end
    local ids = list()
    return ids and (ids[index] or 0)
  end
  function api:GetAbilityTimer(index)
    if not valid_id(index) or index > 31 then return nil end
    local ids, state = list()
    if not ids then return nil end
    local id = ids[index]
    return id and ticks(state.abilities[id] or 0) or 0
  end
  function api.ability_by_timer(id)
    if not valid_id(id) or type(game.abilities) ~= "function" then return nil end
    local match
    for _, ability_id in ipairs(game.abilities() or {}) do
      local a = res.ability(ability_id)
      if a and a.recast_id == id and a.name then
        if match and match.id ~= a.id then return nil end
        match = a
      end
    end
    return match
  end
  return api
end
return M
