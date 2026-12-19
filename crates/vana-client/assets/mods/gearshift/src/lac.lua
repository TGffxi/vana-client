-- LuAshitacast profiles, run as LuAshitacast runs them: the file returns the profile; its Handle* functions run
-- around every action packet we send (typed, macro or menu alike) and HandleDefault on the send tick while no action
-- is under way; gFunc.Equip / EquipSet fill a buffer sent when the handler returns; gData answers in its names.

local core = require("src.core")
local compat = require("src.compat")
local augment_meta = require("src.augment_meta")
local names = require("src.names")
local LAC = names.LAC

local M = {}

local env, profile, display, source_path, native_state, saved_modes, native_haste, common_includes
M.file = nil
local mode_panel
local buffer, interim = {}, {}
local current = "N/A"
local action, pet_action = nil, nil
local disabled = {}
local last_position, moving = nil, false
local profile_aliases, pending_mode_commands = {}, {}
local lock = nil          -- {set, ends}
local delayed = nil       -- {set, ends}
local debug = false
local sent_at = {}        -- slot -> time (predicted for 0.2 s)

local SLOT_ID = {}
for i, n in ipairs(LAC.SLOTS) do SLOT_ID[n:lower()] = i - 1 end

local function slot_of(k)
  if type(k) == "number" then return (k >= 1 and k <= 16) and k - 1 or nil end
  if type(k) ~= "string" then return nil end
  return SLOT_ID[k:lower()]
end

local function say(text) chat.add("Gearshift: " .. text) end

local function defaults()
  return { AllowAddSet = false, Debug = false, SafeCall = true, AllowSyncEquip = true, HorizonMode = false,
    EquipBags = { 8, 10, 11, 12, 13, 14, 15, 16, 0 }, PetskillDelay = 4.0, WeaponskillDelay = 3.0, AbilityDelay = 2.5,
    SpellOffset = 1.0, RangedBase = 10.0, RangedOffset = 0.5, ItemBase = 8, ItemOffset = 1.0, FastCast = 0, Snapshot = 0 }
end

-- ---- Running the profile ----

local function call(name, ...)
  local f = profile and profile[name]
  if f == nil then return false end
  if type(f) ~= "function" then say(name .. " is not a function") return false end
  local prev = current
  current = name
  if env.gSettings.SafeCall ~= false then
    local ok, err = pcall(f, ...)
    if not ok then
      say(name .. ": " .. tostring(err))
      current = prev
      return false
    end
  else
    f(...)
  end
  current = prev
  return true
end

-- ---- Equipping ----

local function item_want(v)
  if type(v) == "string" then
    local l = v:lower()
    if l == "remove" then return { remove = true, priority = -100 } end
    if l == "displaced" then return { displaced = true } end
    if l == "ignore" then return nil end
    return { name = v }
  end
  if type(v) == "table" and type(v.Name) == "string" then
    local l = v.Name:lower()
    if l == "remove" then return { remove = true, priority = tonumber(v.Priority) or -100 } end
    if l == "ignore" then return nil end
    local augs = v.Augment
    if type(augs) == "string" then augs = { augs } end
    local bag = v.Bag
    if type(bag) == "string" then bag = LAC.CONTAINERS[bag] end
    return { name = v.Name, augments = augs, bag = bag, priority = tonumber(v.Priority) or 0,
      test = augment_meta.constraint(v.AugPath, v.AugRank, v.AugTrial) }
  end
end

local function resolve_set(set)
  local out = {}
  for k, v in pairs(set) do
    local s = slot_of(k)
    if s then out[s] = v end
  end
  return out
end

-- The buffer as packets in a style: "set" (one 0x051), "single" (0x050s), "auto" (0x050s up to 8 pieces).
local function packets_for(buf, style, label)
  if lock and clock() < lock.ends then buf = resolve_set(lock.set) elseif lock then lock = nil end
  local wants = {}
  for s, v in pairs(buf) do
    if not disabled[s] then
      local w = item_want(v)
      if w and not w.displaced then wants[s] = w end
    end
  end
  if next(wants) == nil then return {} end
  local list = core.resolve(wants, { log_names = false, bags = env.gSettings.EquipBags })
  if debug and #list > 0 then
    local t = {}
    for _, c in ipairs(list) do
      local r = c.id and core.record(c.id)
      t[#t + 1] = LAC.SLOTS[c.slot + 1] .. ": " .. (r and r.name or "remove")
    end
    say((label or current) .. ": " .. table.concat(t, ", "))
  end
  return core.packets(list, style == "set" and "set" or (style == "single" and "single" or "auto"), 8)
end

local function take(buf_name)
  local b = buf_name == "interim" and interim or buffer
  if buf_name == "interim" then interim = {} else buffer = {} end
  return b
end

-- ---- gFunc ----

local function equip_into(buf, slot, item)
  local s = slot_of(slot)
  if not s then say("invalid slot: " .. tostring(slot)) return end
  if type(item) == "string" and item:lower() == "ignore" then buf[s] = nil return end
  buf[s] = item
end

local function find_set(name)
  if type(name) == "table" then return name end
  if type(name) ~= "string" or not profile or type(profile.Sets) ~= "table" then return nil end
  local t = profile.Sets
  for part in name:gmatch("[^%.]+") do
    if type(t) ~= "table" then return nil end
    local found
    for k, v in pairs(t) do
      if type(k) == "string" and k:lower() == part:lower() then found = v break end
    end
    t = found
  end
  return t
end

local function equip_set_into(buf, set)
  local t = find_set(set)
  if type(t) ~= "table" then say("set not found: " .. tostring(set)) return end
  for k, v in pairs(t) do
    if slot_of(k) then equip_into(buf, k, v) end
  end
end

local function make_gfunc()
  local g = {}
  g.Equip = function(slot, item) equip_into(buffer, slot, item) end
  g.EquipSet = function(set) equip_set_into(buffer, set) end
  g.InterimEquip = function(slot, item) equip_into(interim, slot, item) end
  g.InterimEquipSet = function(set) equip_set_into(interim, set) end
  g.ForceEquip = function(slot, item)
    local b = {}
    equip_into(b, slot, item)
    core.send(packets_for(b, "auto"))
  end
  g.ForceEquipSet = function(set)
    local b = {}
    equip_set_into(b, set)
    core.send(packets_for(b, "auto"))
  end
  g.LockSet = function(set, seconds)
    local t = find_set(set)
    if type(t) ~= "table" then say("set not found: " .. tostring(set)) return end
    lock = { set = t, ends = clock() + (tonumber(seconds) or 0) }
    core.send(packets_for(resolve_set(t), "auto"))
  end
  g.LockStyle = function() end
  g.CancelAction = function() if action then action.block = true end end
  g.ChangeActionTarget = function(index)
    if not action then return end
    for _, e in ipairs(game.entities() or {}) do
      if e.index == index then core.retarget(action.act, e.id, e.index) return end
    end
  end
  g.ChangeActionId = function() say("ChangeActionId is not supported") end
  g.ClearEquipBuffer = function() buffer = {} end
  g.Combine = function(base, over)
    local out = {}
    for _, t in ipairs({ base or {}, over or {} }) do
      for k, v in pairs(t) do
        local s = slot_of(k)
        if s then out[LAC.SLOTS[s + 1]] = v end
      end
    end
    return out
  end
  g.CompareItem = function() return false end
  g.Disable = function(slot)
    if type(slot) == "string" and slot:lower() == "all" then for s = 0, 15 do disabled[s] = true end
    else local s = slot_of(slot) if s then disabled[s] = true end end
  end
  g.Enable = function(slot)
    if type(slot) == "string" and slot:lower() == "all" then disabled = {}
    else local s = slot_of(slot) if s then disabled[s] = nil end end
  end
  g.Echo = function(_, text) chat.add(tostring(text)) end
  g.Message = function(text) say(tostring(text)) end
  g.Error = function(text) say(tostring(text)) end
  g.LoadFile = function(path) return M.load_file(path) end
  g.SetMidDelay = function(seconds) delayed = { ends = clock() + (tonumber(seconds) or 0) } end
  g.AddSet = function() say("addset is not supported") end
  g.EvaluateLevels = function(sets, level)
    for key, v in pairs(sets) do
      if type(key) == "string" and key:match("_Priority$") and type(v) == "table" then
        local out = {}
        for slot, entry in pairs(v) do
          if type(entry) == "table" and entry[1] ~= nil then
            for _, it in ipairs(entry) do
              local lvl = type(it) == "table" and it.Level
              if not lvl then
                local n = type(it) == "table" and it.Name or it
                for _, f in ipairs(game.find_items(n) or {}) do
                  local r = core.record(f.id)
                  lvl = r and r.level
                  break
                end
              end
              if (lvl or 0) <= level then out[slot] = it break end
            end
          else
            out[slot] = entry
          end
        end
        sets[key:gsub("_Priority$", "")] = out
      end
    end
  end
  g.ApplyBaseSets = function(sets)
    local changed = true
    while changed do
      changed = false
      local function walk(t)
        for _, v in pairs(t) do
          if type(v) == "table" then
            if type(v.BaseSet) == "string" then
              local base = find_set(v.BaseSet) or sets[v.BaseSet]
              if type(base) == "table" and base.BaseSet == nil then
                for k, item in pairs(base) do if slot_of(k) and v[k] == nil then v[k] = item end end
                v.BaseSet = nil
                changed = true
              end
            end
            walk(v)
          end
        end
      end
      walk(sets)
    end
  end
  return g
end

-- ---- gData ----

-- Present both native fields and the conventional Ashita resource names.
-- Only map values whose meaning is documented; no fabricated resource fields.
local function resource_view(r, kind, id)
  if type(r) ~= "table" then return nil end
  local out = {}
  for k, v in pairs(r) do out[k] = v end
  out.Id = r.id or id
  if r.name then out.Name = { [1] = r.name } end
  if r.description then out.Description = { [1] = r.description } end
  out.Targets = r.targets
  out.Skill = r.skill
  if kind == "item" then
    out.Flags, out.StackSize, out.Type = r.flags, r.stack, r.type
    out.Level, out.Slots, out.Races, out.Jobs = r.level, r.slots, r.races, r.jobs
    out.Damage, out.Delay = r.damage, r.delay
  elseif kind == "spell" then
    out.Index, out.Type, out.Element, out.ManaCost = r.id or id, r.kind, r.element, r.mp
    out.CastTime = r.cast_time and r.cast_time * 4
    out.RecastDelay = r.recast and r.recast * 4
  elseif kind == "ability" then
    out.Type, out.RecastTimerId = r.kind, r.recast_id
  end
  return out
end

-- Read a copy of the confirmed item, without exposing mutable native state.
local function item_view(bag, slot, expected)
  for _, it in ipairs(game.items(bag) or {}) do
    if it.slot == slot and (expected == nil or it.id == expected) then
      return { Id = it.id, Index = it.slot, Count = it.count, Flags = it.locked,
        ExtData = it.extdata, Price = it.price }
    end
  end
end

local function entity_table(e)
  if not e then return nil end
  local t = "Unknown"
  if e.me or e.in_party then t = "Party" elseif e.in_alliance then t = "Alliance"
  elseif e.kind == "player" then t = "PC" elseif e.kind == "npc" then t = "NPC" elseif e.kind == "mob" then t = "Monster" end
  return { Distance = e.distance, HPP = e.hpp, Id = e.id, Index = e.index, Name = e.name,
    Status = LAC.STATUS[e.status] or "Unknown", Type = t }
end

local function action_table()
  if not action then return nil end
  local a, p = action.act, game.player()
  if a.kind == "item" then
    local id
    for _, x in ipairs(game.items(a.bag) or {}) do if x.slot == a.index then id = x.id break end end
    local r = id and core.record(id)
    return { ActionType = "Item", Name = r and r.name, Id = id, Resource = resource_view(r, "item", id),
      CastTime = r and (r.cast_time or 0) * 1000, Recast = r and (r.reuse_delay or 0) * 1000, Resend = false }
  elseif a.category == 3 then
    local r = res.spell(a.param) or {}
    local mp = r.mp
    local remaining = type(p.mp) == "number" and type(mp) == "number" and (p.mp - mp) or nil
    return { ActionType = "Spell", Name = r.name, Id = a.param, Resource = resource_view(r, "spell", a.param), Resend = false,
      CastTime = (r.cast_time or 0) * 1000, Recast = (r.recast or 0) * 1000, MpCost = mp,
      Element = LAC.ELEMENTS[r.element or 15] or "Unknown", Skill = LAC.SKILLS[r.skill or 0] or "Unknown",
      Type = LAC.SPELL_TYPES[r.kind or 0] or "Unknown", MpAftercast = remaining,
      MppAftercast = remaining and p.mp_max and p.mp_max > 0 and (remaining * 100 / p.mp_max) or nil }
  elseif a.category == 16 then
    return { ActionType = "Ranged", Name = "Ranged", Id = 0, Resend = false }
  elseif a.category == 7 then
    local r = res.ability(a.param) or {}
    return { ActionType = "Weaponskill", Name = r.name, Id = a.param, Resource = resource_view(r, "ability", a.param), Resend = false }
  else
    local r = res.ability(a.param + 0x200) or {}
    return { ActionType = "Ability", Name = r.name, Id = a.param, Resource = resource_view(r, "ability", a.param + 0x200), Resend = false,
      Type = LAC.ABILITY_TYPES[r.recast_id or -1] or "Unknown" }
  end
end

-- Sample once per profile update; a zone change resets the baseline.
local function sample_movement(p)
  local pos = p.pos
  if type(pos) ~= "table" or type(pos.x) ~= "number" or type(pos.z) ~= "number" then
    last_position, moving = nil, false
    return
  end
  local previous = last_position
  moving = false
  if previous and previous.id == p.id and previous.zone == p.zone then
    local dx, dz = pos.x - previous.x, pos.z - previous.z
    moving = dx * dx + dz * dz >= 0.0001
  end
  last_position = { id = p.id, zone = p.zone, x = pos.x, z = pos.z }
end

local function make_gdata()
  local d = {}
  d.GetCurrentCall = function() return current end
  d.GetAction = action_table
  d.GetActionTarget = function()
    if not action then return nil end
    return entity_table(game.entity(action.act.target))
  end
  d.GetEntity = function(index)
    for _, e in ipairs(game.entities() or {}) do if e.index == index then return entity_table(e) end end
    local me = game.player()
    if me.index == index then return entity_table(game.entity(me.id)) end
    return nil
  end
  d.GetTarget = function() return entity_table(game.target()) end
  d.GetBuffCount = function(b)
    local n = 0
    local want = type(b) == "string" and b:lower() or b
    for _, x in ipairs(game.buffs() or {}) do
      if x.id == want or (type(want) == "string" and (res.status(x.id) or ""):lower() == want) then n = n + 1 end
    end
    return n
  end
  d.GetEnvironment = function()
    local t, w, p = game.time(), game.weather(), game.player()
    local storm
    for _, b in ipairs(game.buffs() or {}) do storm = storm or names.STORMS[b.id] end
    local ew = storm or w
    return { Area = res.zone(p.zone or 0), Day = LAC.DAYS[t.weekday], DayElement = LAC.DAY_ELEMENTS[t.weekday],
      MoonPhase = res.moon(t.moon_phase), MoonPercent = t.moon, RawWeather = LAC.WEATHER[w] or "Unknown",
      RawWeatherElement = LAC.WEATHER_ELEMENT[w] or "None", Weather = LAC.WEATHER[ew] or "Unknown",
      WeatherElement = LAC.WEATHER_ELEMENT[ew] or "None", Time = t.hour + t.minute / 100,
      Timestamp = { day = t.day, hour = t.hour, minute = t.minute } }
  end
  d.GetEquipment = function()
    local out = {}
    for s, w in pairs(core.worn()) do
      local r = core.record(w.id)
      local item = item_view(w.bag, w.index, w.id) or { Id = w.id, Index = w.index }
      out[LAC.SLOTS[s + 1]] = { Container = w.bag, Item = item, Name = r and r.name, Resource = resource_view(r, "item", w.id) }
    end
    return out
  end
  d.GetEquipScreen = function()
    local stats = game.stats() or {}
    local r = stats.resist or {}
    return { Attack = stats.attack, Defense = stats.defense,
      FireResistance = r[1], IceResistance = r[2], WindResistance = r[3],
      EarthResistance = r[4], LightningResistance = r[5], WaterResistance = r[6],
      LightResistance = r[7], DarkResistance = r[8] }
  end
  d.GetPet = function()
    local e = game.entity_by_tag("pet")
    if not e or e.hpp == 0 or e.status == 2 or e.status == 3 then return nil end
    local t = entity_table(e)
    t.TP, t.MPP = e.tp, e.mpp
    return t
  end
  d.GetPetAction = function() return pet_action end
  d.GetPlayer = function()
    local p = game.player()
    local jobs = type(game.jobs) == "function" and game.jobs() or {}
    local levels = jobs.levels or {}
    return { HP = p.hp, MaxHP = p.hp_max, HPP = p.hpp, MP = p.mp, MaxMP = p.mp_max, MPP = p.mpp, TP = p.tp,
      Name = p.name, Status = LAC.STATUS[p.status] or "Unknown", MainJob = res.job(p.main_job or 0),
      SubJob = res.job(p.sub_job or 0), MainJobLevel = levels[p.main_job] or p.main_level,
      SubJobLevel = levels[p.sub_job] or p.sub_level,
      MainJobSync = p.main_level, SubJobSync = p.sub_level, IsMoving = moving }
  end
  local function group_state(alliance)
    local p = game.player()
    local target = game.target()
    local action_id = action and action.act.target
    local out = { Count = 0, Target = false, ActionTarget = false }
    local other_party = false
    for _, member in ipairs(game.party() or {}) do
      local own_party = member.party == 0 or (member.party == nil and member.slot and member.slot < 6)
      if not own_party then other_party = true end
      if alliance or own_party then
        out.Count = out.Count + 1
        if target and target.id == member.id then out.Target = true end
        if action_id and action_id == member.id then out.ActionTarget = true end
      end
    end
    -- The documented native party list normally includes the local player.
    if out.Count == 0 and p.id then
      out.Count = 1
      out.Target = target ~= nil and target.id == p.id
      out.ActionTarget = action_id ~= nil and action_id == p.id
    end
    if alliance then out.InAlly = other_party else out.InParty = out.Count > 1 end
    return out
  end
  d.GetParty = function() return group_state(false) end
  d.GetAlliance = function() return group_state(true) end
  d.GetEquipSlot = function(s) local id = slot_of(s) return id and id + 1 or 0 end
  return d
end

-- Ashita's API, the parts profiles reach most: chat commands and the player's jobs.
local function make_ashitacore(run_command)
  local player = {
    GetMainJob = function() return game.player().main_job end,
    GetSubJob = function() return game.player().sub_job end,
    GetMainJobLevel = function() return game.player().main_level end,
    GetSubJobLevel = function() return game.player().sub_level end,
    GetHPPercent = function() return game.player().hpp end,
    GetMPPercent = function() return game.player().mpp end,
    GetHPMax = function() return game.player().hp_max end,
    GetMPMax = function() return game.player().mp_max end,
    GetJobLevel = function(_, id)
      local j = type(game.jobs) == "function" and game.jobs() or {}
      return (j.levels or {})[id]
    end,
    GetAttack = function() local s = game.stats() return s and s.attack end,
    GetDefense = function() local s = game.stats() return s and s.defense end,
    GetJobPointsSpent = function(_, id)
      local all = type(game.job_points) == "function" and game.job_points() or {}
      return all[id] and all[id].spent
    end,
  }
  -- Unsupported methods must not masquerade as real zero-valued status.
  local function obj(t)
    return setmetatable(t, { __index = function(_, name)
      return function() error("Unsupported Ashita method: " .. tostring(name), 2) end
    end })
  end
  local chatm = obj({ QueueCommand = function(_, _, cmd) run_command(cmd) end })
  local function member(slot)
    if slot == 0 then return game.player() end
    for _, m in ipairs(game.party() or {}) do
      if m.slot == slot then return m end
    end
  end
  local party = {
    GetMemberName = function(_, slot) local m = member(slot) return m and m.name or "" end,
    GetMemberIsActive = function(_, slot) return member(slot) and 1 or 0 end,
  }
  local fields = {
    GetMemberHP = "hp", GetMemberMP = "mp", GetMemberTP = "tp",
    GetMemberHPPercent = "hpp", GetMemberMPPercent = "mpp",
    GetMemberMainJob = "main_job", GetMemberSubJob = "sub_job",
    GetMemberMainJobLevel = "main_level", GetMemberSubJobLevel = "sub_level",
    GetMemberZone = "zone", GetMemberServerId = "id",
  }
  for method, field in pairs(fields) do
    party[method] = function(_, slot) local m = member(slot) return m and m[field] end
  end
  local inventory = {
    GetContainerCountMax = function(_, bag)
      if type(bag) ~= "number" or bag < 0 or bag > 17 or bag % 1 ~= 0 then return nil end
      if type(game.bag_size) ~= "function" then return nil end
      return game.bag_size(bag)
    end,
    GetContainerCount = function(_, bag)
      if type(bag) ~= "number" or bag < 0 or bag > 17 or bag % 1 ~= 0 then return nil end
      return #(game.items(bag) or {})
    end,
    GetContainerItem = function(_, bag, slot)
      if type(bag) ~= "number" or bag < 0 or bag > 17 or bag % 1 ~= 0
        or type(slot) ~= "number" or slot < 1 or slot % 1 ~= 0 then return nil end
      return item_view(bag, slot)
    end,
  }
  local recast = require("src.ashita_recast").new(game, res)
  local memory = obj({ GetPlayer = function() return obj(player) end, GetParty = function() return party end,
    GetInventory = function() return inventory end, GetRecast = function() return recast end })
  local resources = {
    GetItemById = function(_, id) return resource_view(res.item(id), "item", id) end,
    GetSpellById = function(_, id) return resource_view(res.spell(id), "spell", id) end,
    GetAbilityById = function(_, id) return resource_view(res.ability(id), "ability", id) end,
    GetAbilityByTimerId = function(_, id)
      local ability = recast.ability_by_timer(id)
      return ability and resource_view(ability, "ability", ability.id)
    end,
    GetString = function(_, category, id)
      if category == "jobs.names_abbr" then return res.job(id) or "?" end
      error("Unsupported resource string category: " .. tostring(category), 2)
    end,
  }
  return obj({ GetChatManager = function() return chatm end, GetMemoryManager = function() return memory end,
    GetResourceManager = function() return resources end })
end

-- ---- Loading ----

function M.dirs()
  local p = game.player()
  return { "ashitacast/" .. p.name .. "_" .. p.id .. "/", "ashitacast/" }
end

local function find_file(dir, name)
  local lname = name:lower()
  for _, n in ipairs(fs.list(dir) or {}) do
    if n:lower() == lname then return dir .. n end
  end
end

function M.find()
  local p = game.player()
  local short = res.job(p.main_job or 0)
  if not short then return nil end
  return find_file("ashitacast/" .. p.name .. "_" .. p.id .. "/", short .. ".lua") or find_file("ashitacast/", p.name .. "_" .. short .. ".lua")
end

local run_command

local function resolve_file(path)
  if type(path) ~= "string" then error("LoadFile expects a path", 2) end
  path = path:gsub("\\", "/")
  local candidates, seen = {}, {}
  local function add(p)
    for _, c in ipairs({ p, p .. ".lua" }) do
      if not seen[c] then candidates[#candidates + 1], seen[c] = c, true end
    end
  end
  -- Modules beside the caller (e.g. common/jobChange.lua requires "event").
  local dir = source_path and source_path:match("^(.*[/])")
  if dir then add(dir .. path) end
  for _, root in ipairs(M.dirs()) do
    add(root .. path)
    if not path:find("/", 1, true) then add(root .. "common/" .. path) end
  end
  add(path)
  for _, c in ipairs(candidates) do
    local folder, name = c:match("^(.-)([^/]+)$")
    if folder then
      local f = find_file(folder, name)
      if f then return f end
    end
  end
end

local function execute_file(path)
  local source = fs.read(path)
  if type(source) ~= "string" then return false, "file not found: " .. path end
  local helpers = require("src.gc_compat")
  source = helpers.prepare(path, source)
  local chunk, err = load(source, "@" .. path, "t", env)
  if not chunk then return false, err end
  local previous = source_path
  source_path = path
  local ok, value = pcall(chunk)
  source_path = previous
  if ok and type(value) == "table" and path:lower():match("/gcdisplay%.lua$") then
    mode_panel = helpers.attach(value, say)
  end
  return ok, value
end

local function haste_fallback(path)
  local key = path:gsub("\\", "/"):lower():gsub("%.lua$", "")
  if key ~= "common/j-haste" and key ~= "j-haste" then return nil end
  if not native_haste then
    native_haste = require("src.haste_estimate").new(env.gData)
    say("Using native J-Haste estimate; exact buff potency is not available.")
  end
  return native_haste
end

function M.load_file(path)
  local f = resolve_file(path)
  if not f then
    local fallback = haste_fallback(path)
    if fallback then return fallback end
    say("file not found: " .. path) return nil
  end
  -- These shared state libraries are imported by both the job file and
  -- its includes. Reinitializing them splits toggle state and leaks HUDs.
  local name = f:lower():match("/common/([^/]+)$")
  local shared = name == "gcdisplay.lua" or name == "gcinclude.lua" or name == "j-haste.lua"
  if shared and common_includes[f] ~= nil then return common_includes[f] end
  local ok, v = execute_file(f)
  if not ok then say(f .. ": " .. tostring(v)) return nil end
  if shared and type(v) == "table" then common_includes[f] = v end
  return v
end

local function make_env()
  local e = {}
  common_includes = {}
  for _, k in ipairs({ "type", "tonumber", "pairs", "ipairs", "next", "select", "assert", "error", "pcall", "xpcall",
    "setmetatable", "getmetatable", "rawset", "rawget", "rawequal", "rawlen", "os", "coroutine", "utf8" }) do
    e[k] = _G[k]
  end
  compat.install(e)
  e.print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end say(table.concat(t, " ")) end
  e._G = e
  e.chat = compat.ashita_chat()
  e.gFunc, e.gData = make_gfunc(), make_gdata()
  e.gSettings = defaults()
  e.gState = {}
  e.AshitaCore = make_ashitacore(function(cmd) run_command(cmd) end)
  display = require("src.ashita_display").new(say)
  e.ashita = { events = display.events,
    tasks = { once = function(delay, f) timer.after(delay or 0, f) end } }
  e.coroutine = setmetatable({ sleep = function(s) sleep(s) end }, { __index = coroutine })
  local modules, loading = {}, {}
  e.require = function(name)
    assert(type(name) == "string", "module name must be a string")
    local key = name:gsub("\\", "/"):gsub("%.lua$", "")
    key = key:gsub("%.", "/")
    if key == "fonts" then return display.fonts end
    local f = resolve_file(key)
    if not f then
      local haste = haste_fallback(key)
      if haste then return haste end
      -- Optional native equivalents for the original packet-dependent state libraries.
      local kind = key:lower():match("^common/([^/]+)$") or key:lower():match("^([^/]+)$")
      if kind == "buffchange" or kind == "jobchange" or kind == "zonechange" or kind == "event" then
        if not native_state then
          native_state = require("src.ashita_state").new(game, res, say)
        end
        return native_state.modules[kind]
      end
      error("could not load module: " .. name, 2)
    end
    if common_includes[f] ~= nil then return common_includes[f] end
    if modules[f] ~= nil then return modules[f] end
    if loading[f] then error("circular module dependency: " .. name, 2) end
    loading[f] = true
    local ok, value = execute_file(f)
    loading[f] = nil
    if not ok then error(f .. ": " .. tostring(value), 2) end
    if value == nil then value = true end
    modules[f] = value
    return value
  end
  return e
end

function M.unload()
  if mode_panel then mode_panel.close() mode_panel = nil end
  if profile then call("OnUnload") end
  if display then display.clear() end
  display, source_path, native_state, saved_modes, native_haste, common_includes = nil, nil, nil, nil, nil, nil
  disabled = {}
  profile_aliases, pending_mode_commands = {}, {}
  last_position, moving = nil, false
  env, profile, M.file, action, buffer, interim, lock, delayed = nil, nil, nil, nil, {}, {}, nil, nil
end

function M.load(path)
  M.unload()
  env = make_env()
  sample_movement(game.player())
  local source = fs.read(path)
  if type(source) ~= "string" then
    say("could not load " .. path .. ": file not found")
    M.unload()
    return false
  end
  local chunk, err = load(source, "@" .. path, "t", env)
  if not chunk then say("could not load " .. path .. ": " .. tostring(err)) M.unload() return false end
  source_path = path
  local ok, p = pcall(chunk)
  source_path = nil
  if not ok then say("could not load " .. path .. ": " .. tostring(p)) M.unload() return false end
  if type(p) ~= "table" then
    say("could not load " .. path .. ": profile must return a table (got " .. type(p) .. ")")
    M.unload()
    return false
  end
  profile, M.file = p, path
  env.gProfile = p
  p.FilePath, p.FileName = path, path:match("[^/]+$")
  if p.OnLoad ~= nil then
    local ok, loaded = pcall(call, "OnLoad")
    if not ok or not loaded then
      say("profile initialization failed: " .. path .. (ok and "" or (": " .. tostring(loaded))))
      M.unload()
      return false
    end
  end
  say("loaded profile " .. path)
  if type(env.gcdisplay) == "table" then
    saved_modes = require("src.profile_modes").open(fs, json, game.player(), path, env.gcdisplay, say)
    if saved_modes then saved_modes.restore() end
  end
  return true
end

function M.loaded() return profile ~= nil end

function M.frame()
  if profile and display then display.frame() end
end

function M.display_command()
  if profile and display then display.command("/gcdisplay") end
end

-- The item names the loaded profile's sets hold.
function M.gear_names() return type(profile) == "table" and core.set_names(profile.Sets, slot_of) or {} end

-- ---- The action packet ----

local PRE = { [3] = { "HandlePrecast", "set" }, [7] = { "HandleWeaponskill", "auto" }, [9] = { "HandleAbility", "auto" },
  [16] = { "HandlePreshot", "set" } }
local MID = { [3] = "HandleMidcast", [16] = "HandleMidshot" }

local function estimate(act)
  local s = env.gSettings
  if act.kind == "item" then return s.ItemBase + s.ItemOffset end
  if act.category == 3 then
    local r = res.spell(act.param) or {}
    return (r.cast_time or 0) * (100 - (s.FastCast or 0)) / 100 + s.SpellOffset
  end
  if act.category == 7 then return s.WeaponskillDelay end
  if act.category == 16 then return s.RangedBase * (100 - (s.Snapshot or 0)) / 100 + s.RangedOffset end
  return s.AbilityDelay
end

function M.action(act)
  if not profile then return end
  local pre = act.kind == "item" and { "HandleItem", "auto" } or PRE[act.category]
  if not pre then return end
  action = { act = act, block = false, ends = clock() + estimate(act) }
  delayed = nil
  buffer, interim = {}, {}
  call(pre[1])
  if action.block then
    action, buffer = nil, {}
    return false
  end
  core.send(packets_for(take(), pre[2], pre[1]))
  core.H.inject(act.packet)
  local mid = act.kind ~= "item" and MID[act.category]
  if mid then
    action.ends = clock() + estimate(act)
    buffer, interim = {}, {}
    call(mid)
    if delayed then
      delayed.set = take()
      core.send(packets_for(take("interim"), "single", mid))
    else
      core.send(packets_for(take(), "single", mid))
    end
  end
  return false
end

local DONE = { [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [14] = true, [15] = true }

function M.on_action(a)
  if not profile then return end
  local me = game.player().id
  if a.actor == me and (DONE[a.category] or ((a.category == 8 or a.category == 12) and a.param == 28787)) then
    action, delayed = nil, nil
  end
end

-- The send tick: actions past their estimate end, a delayed mid set goes, and HandleDefault runs while idle.
function M.tick()
  if not profile then return end
  sample_movement(game.player())
  local queued = pending_mode_commands
  pending_mode_commands = {}
  for _, args in ipairs(queued) do M.command(args) end
  if native_state then native_state.refresh() end
  local now = clock()
  if action and now > action.ends then action = nil end
  if action then
    if delayed and delayed.set and now + 0.4 > delayed.ends then
      core.send(packets_for(delayed.set, "auto"))
      delayed = nil
    end
    return
  end
  buffer, interim = {}, {}
  call("HandleDefault")
  core.send(packets_for(take(), "auto", "HandleDefault"))
end

-- ---- Commands (/lac ...) ----

function M.command(args)
  local cmd = (args[1] or ""):lower()
  if cmd == "fwd" then
    call("HandleCommand", { table.unpack(args, 2) })
    if saved_modes then saved_modes.save() end
    if mode_panel then mode_panel.refresh() end
  elseif cmd == "modes" then
    if not mode_panel then say("No compatible GCDisplay modes loaded.") return end
    mode_panel.toggle(function() if saved_modes then saved_modes.save() end end)
  elseif cmd == "load" then
    local f = args[2] and (find_file("ashitacast/", args[2]) or find_file("ashitacast/", args[2] .. ".lua")) or M.find()
    if f then M.load(f) else say("profile not found") end
  elseif cmd == "reload" then
    if M.file then M.load(M.file) end
  elseif cmd == "unload" then
    M.unload()
    say("profile unloaded")
  elseif cmd == "set" then
    env.gFunc.LockSet(args[2], tonumber(args[3]) or 3)
  elseif cmd == "disable" then
    env.gFunc.Disable(args[2] or "all")
  elseif cmd == "enable" then
    env.gFunc.Enable(args[2] or "all")
  elseif cmd == "equip" then
    local b = {}
    for i = 2, #args - 1, 2 do equip_into(b, args[i], args[i + 1]) end
    core.send(packets_for(b, "auto"))
  elseif cmd == "naked" then
    local b = {}
    for s = 0, 15 do b[s] = "remove" end
    core.send(packets_for(b, "auto"))
    for s = 0, 15 do disabled[s] = true end
  elseif cmd == "debug" then
    debug = args[2] == nil and not debug or args[2] == "on"
    say("debug " .. (debug and "on" or "off"))
  elseif cmd == "list" then
    if profile and type(profile.Sets) == "table" then
      local t = {}
      for k in pairs(profile.Sets) do t[#t + 1] = tostring(k) end
      table.sort(t)
      say(table.concat(t, ", "))
    end
  else
    say("unknown command: " .. cmd)
  end
end

-- Only user-facing equipment/display modes are eligible for profile aliases.
-- Arbitrary commands, native command replacement and alias chaining are excluded.
local mode_aliases = {}
for name in ("ammo autodw automa brdbonus bullet burst dt element fight fishset " ..
  "geobonus hpset kite meleeset mh mwep nukeset oh phalanxset proc pupmode " ..
  "rwep rrset shield sir sub tankset th ullr weapon weaponlock wsdistance"):gmatch("%S+") do
  mode_aliases[name] = true
end

function M.typed(line)
  if not profile then return end
  local t = compat.tokens(line)
  local word = (t[1] or ""):lower()
  local alias = word:match("^/([%w_]+)$")
  if not alias or not profile_aliases[alias] then return end
  -- Defer profile handlers and storage writes to the mod phase.
  if #pending_mode_commands >= 32 then return false end
  local args = { "fwd", alias }
  for i = 2, #t do args[#args + 1] = t[i] end
  pending_mode_commands[#pending_mode_commands + 1] = args
  return false
end

-- Ashita's chat commands from profiles: /lac, /bind, others to the game.
run_command = function(cmd)
  local t = compat.tokens(tostring(cmd))
  local w = (t[1] or ""):lower()
  if w == "/lac" or w == "/luashitacast" then
    M.command({ table.unpack(t, 2) })
  elseif w == "/bind" and t[2] then
    local rest = tostring(cmd):gsub("^%S+%s+%S+%s*", "")
    pcall(binds.set, t[2], function() run_command(rest) end)
  elseif w == "/unbind" and t[2] then
    pcall(binds.unset, t[2])
  elseif w == "/alias" then
    local name = (t[2] or ""):lower():match("^/([%w_]+)$")
    if (t[2] or ""):lower() == "del" then
      local old = (t[3] or ""):lower():match("^/([%w_]+)$")
      if old then profile_aliases[old] = nil end
    elseif name and mode_aliases[name] and #t == 5
      and (t[3] or ""):lower() == "/lac" and (t[4] or ""):lower() == "fwd"
      and (t[5] or ""):lower() == name then
      profile_aliases[name] = true
    end
  elseif w ~= "" then
    commands.run(cmd)
  end
end

return M
