-- Gearshift with a fake game: a GearSwap file and a LuAshitacast profile each wear their precast gear before a
-- Cure's action packet and their midcast gear after it, in one batch; the client's packet is dropped.

local sent, said = {}, {}
local ITEMS = {
  [1001] = { name = "Fast Hat", log_name = "Fast Hat", slots = 1 << 4, jobs = 1 << 3, level = 1 },
  [1002] = { name = "Cast Coat", log_name = "Cast Coat", slots = 1 << 5, jobs = 1 << 3, level = 1 },
  [1003] = { name = "Heal Gloves", log_name = "Healing Gloves", slots = 1 << 6, jobs = 1 << 3, level = 1 },
  [1004] = { name = "Idle Hat", log_name = "Idle Hat", slots = 1 << 4, jobs = 1 << 3, level = 1 },
}
local FILES = {}
game = {
  player = function() return { name = "Tester", id = 100, index = 1, main_job = 3, main_level = 75, sub_job = 4,
    sub_level = 37, hp = 900, mp = 500, tp = 0, hpp = 100, mpp = 100, hp_max = 900, mp_max = 500, status = 0, zone = 230 } end,
  equipment = function() return {} end,
  items = function(bag) if bag ~= 0 then return {} end
    return { { bag = 0, slot = 1, id = 1001, count = 1, locked = 0 }, { bag = 0, slot = 2, id = 1002, count = 1, locked = 0 },
      { bag = 0, slot = 3, id = 1003, count = 1, locked = 0 }, { bag = 0, slot = 4, id = 1004, count = 1, locked = 0 } } end,
  buffs = function() return {} end,
  target = function() return nil end,
  entity = function(id) return { id = id, index = 5, name = "Tester", kind = "player", me = true, hpp = 100, distance = 0, status = 0 } end,
  entity_by_tag = function() return nil end,
  time = function() return { weekday = 0, moon_phase = 0, moon = 50, hour = 12, minute = 0, day = 1 } end,
  weather = function() return 0 end,
  info = function() return { mog_house = false, zone = 230 } end,
  party = function() return {} end,
  find_items = function() return {} end,
  entities = function() return {} end,
}
res = setmetatable({
  item = function(id) return ITEMS[id] end,
  spell = function(id) if id == 1 then return { name = "Cure", kind = 1, skill = 33, element = 6, mp = 8, cast_time = 2, recast = 5, targets = 63 } end end,
  ability = function() return nil end,
  job = function(id) return ({ "WAR", "MNK", "WHM", "BLM" })[id] end,
  status = function() return nil end,
  zone = function() return "Somewhere" end,
  day = function() return "Firesday" end, moon = function() return "Full Moon" end, weather = function() return "Clear" end,
}, { __index = function() return function() return nil end end })
packets.inject_out = function(d) sent[#sent + 1] = d end
fs = { list = function(dir) local t = {} for k in pairs(FILES) do local n = k:match("^" .. dir:gsub("%p", "%%%0") .. "([^/]+)$") if n then t[#t + 1] = n end end return t end,
  read = function(p) return FILES[p] end, exists = function(p) return FILES[p] ~= nil end }
chat = { add = function(t) said[#said + 1] = t end }
local function cast_packet()
  return packets.build(0x01A, string.pack("<I4I2I2I4fff", 100, 1, 3, 1, 0, 0, 0))
end
local function ids()
  local t = {}
  for _, d in ipairs(sent) do t[#t + 1] = string.format("%03X", string.unpack("<I2", d) & 0x1ff) end
  return table.concat(t, " ")
end
local core = require("src.core")

FILES["gearswap/Tester_WHM.lua"] = [[
  function get_sets()
    sets.precast = { FC = { head = "Fast Hat", body = "Cast Coat" } }
    sets.midcast = { Cure = { hands = "Healing Gloves" } }
  end
  function precast(spell) if spell.action_type == "Magic" then equip(sets.precast.FC) end end
  function midcast(spell) if spell.english == "Cure" then equip(sets.midcast.Cure) end end
]]
local gs = require("src.gs")
assert(gs.find() == "gearswap/Tester_WHM.lua", tostring(gs.find()))
assert(gs.load(gs.find()), table.concat(said, " | "))
gs.typed('/ma "Cure" <me>')
local act = core.parse_action({ id = 0x01A, data = cast_packet() })
assert(gs.action(act) == false)
local gs_order = ids()
assert(sent[#sent]:sub(5, 8) == string.pack("BBBB", 3, 6, 0, 0), "the gloves after the action")
gs.unload()

sent = {}
core.sent = {}
FILES["ashitacast/Tester_100/WHM.lua"] = [[
  local profile = {}
  profile.Sets = { Precast = { Head = "Fast Hat", Body = "Cast Coat" }, Cure = { Hands = "Heal Gloves" } }
  profile.HandlePrecast = function() gFunc.EquipSet("precast") end
  profile.HandleMidcast = function() if gData.GetAction().Name == "Cure" then gFunc.EquipSet(profile.Sets.Cure) end end
  return profile
]]
local lac = require("src.lac")
assert(lac.find() == "ashitacast/Tester_100/WHM.lua", tostring(lac.find()))
assert(lac.load(lac.find()), table.concat(said, " | "))
act = core.parse_action({ id = 0x01A, data = cast_packet() })
assert(lac.action(act) == false)
local lac_order = ids()
lac.unload()

sent = {}
core.sent = {}
FILES["ashitacast/Tester_WHM.xml"] = [[<?xml version="1.0"?>
  <ashitacast>
    <sets>
      <set name="Base"><head>Idle Hat</head></set>
      <set name="FC" baseset="Base"><head>Fast Hat</head><body>Cast Coat</body></set>
    </sets>
    <precast><equip set="FC"/></precast>
    <midcast>
      <if ad_name="Cure*" p_mainjob="WHM"><equip><hands>Heal Gloves</hands></equip></if>
      <else><echo>not a cure</echo></else>
    </midcast>
  </ashitacast>]]
local ac = require("src.acxml")
assert(ac.find() == "ashitacast/Tester_WHM.xml", tostring(ac.find()))
assert(ac.load(ac.find()), table.concat(said, " | "))
act = core.parse_action({ id = 0x01A, data = cast_packet() })
assert(ac.action(act) == false)
-- GearSwap: two pieces as single equips, then the action, then the midcast piece.
assert(gs_order == "050 050 01A 050", gs_order)
-- LuAshitacast: its precast one equipset, its midcast single equips.
assert(lac_order == "051 01A 050", lac_order)
-- Ashitacast XML: precast as single equips, the action, midcast as one equipset.
local xml = ids()
assert(xml == "050 050 01A 051", xml)


-- Profile loading must report failures, not leave a partial profile active.
ac.unload()
FILES["gearswap/Scoped.lua"] = [[include("Broken.lua", {})]]
FILES["gearswap/Broken.lua"] = [[error("scoped include failed")]]
assert(not gs.load("gearswap/Scoped.lua"))
assert(not gs.loaded() and gs.file == nil)
assert(table.concat(said, " | "):find("scoped include failed", 1, true))
FILES["gearswap/Scoped.lua"] = [[
  local scope = include("Good.lua", {})
  assert(scope.value == 42)
]]
FILES["gearswap/Good.lua"] = [[value = 42]]
assert(gs.load("gearswap/Scoped.lua"))
gs.unload()

assert(not lac.load("ashitacast/Absent.lua"))
assert(not lac.loaded() and lac.file == nil)
for _, source in ipairs({ "", "return false", "return 42", "return 'invalid'" }) do
  FILES["ashitacast/Invalid.lua"] = source
  assert(not lac.load("ashitacast/Invalid.lua"))
  assert(not lac.loaded() and lac.file == nil)
end
assert(table.concat(said, " | "):find("profile must return a table", 1, true))
assert(lac.load("ashitacast/Tester_100/WHM.lua"))
lac.unload()


-- Imported Ashita libraries retain their original Windows paths and chat syntax.
game.stats = function() return { attack = 123, defense = 456 } end
FILES["ashitacast/Tester_100/common/Helper.lua"] = [[return { value = 42 }]]
FILES["ashitacast/Tester_100/Compat.lua"] = [=[
  local helper = gFunc.LoadFile('common\\Helper.lua')
  assert(helper.value == 42)
  local p = AshitaCore:GetMemoryManager():GetPlayer()
  assert(p:GetAttack() == 123 and p:GetDefense() == 456)
  assert(AshitaCore:GetResourceManager():GetString("jobs.names_abbr", p:GetMainJob()) == "WHM")
  print(chat.header("Compatibility"):append(chat.message("loaded")))
  return {}
]=]
assert(lac.load("ashitacast/Tester_100/Compat.lua"))
assert(table.concat(said, " | "):find("[Compatibility] loaded", 1, true))
lac.unload()


-- GCDisplay-style font object, colour runs and command lifecycle.
local rendered = {}
hud = { text = function(id, spec) rendered[id] = spec end,
  rect = function(id, spec) rendered[id] = spec end,
  remove = function(id) rendered[id] = nil end,
  screen = function() return { width = 1000, height = 800, ui_scale = 1 } end,
  bounds = function(id)
    local d = rendered[id]
    return d and d.text and { w = #d.text * 10, h = 18 * d.size }
  end }
FILES["ashitacast/Tester_100/common/Once.lua"] = [[return {}]]
FILES["ashitacast/Tester_100/Display.lua"] = [=[
  local a = require("common/Once")
  assert(a == require("common.Once"))
  local fonts = require("fonts")
  local font = fonts.new(T{visible = true, position_x = 30, position_y = 40})
  ashita.events.register("d3d_present", "display", function()
    font.text = "|cFF00FF00|Enabled|r"
  end)
  ashita.events.register("command", "toggle", function(e)
    if e.command:args()[1] == "/gcdisplay" then font.visible = not font.visible end
  end)
  return {}
]=]
assert(lac.load("ashitacast/Tester_100/Display.lua"))
lac.frame()
require("src.texts").frame()
local found = false
for _, spec in pairs(rendered) do
  if spec.text == "Enabled" then
    assert(spec.colour[1] == 0 and spec.colour[2] == 255 and spec.colour[3] == 0)
    found = true
  end
end
assert(found)
lac.display_command()
require("src.texts").frame()
assert(next(rendered) == nil)
lac.display_command()
lac.frame()
require("src.texts").frame()
assert(next(rendered) ~= nil)
lac.unload()
assert(next(rendered) == nil)


-- J-Haste-style libraries mix fully qualified, dotted and sibling module names.
FILES["ashitacast/Tester_100/common/Event.lua"] = [[return {}]]
FILES["ashitacast/Tester_100/common/JobChange.lua"] = [[return require("event")]]
FILES["ashitacast/Tester_100/common/J-Haste.lua"] = [[
  local e = require("common/event")
  assert(e == require("common.jobChange"))
  return e
]]
FILES["ashitacast/Tester_100/Nested.lua"] = [[
  local a = gFunc.LoadFile("common/J-Haste.lua")
  assert(a ~= nil and a == require("common.Event"))
  return {}
]]
assert(lac.load("ashitacast/Tester_100/Nested.lua"))
lac.unload()

-- Circular dependencies are errors, never partially initialized modules.
FILES["ashitacast/Tester_100/common/A.lua"] = [[return require("B")]]
FILES["ashitacast/Tester_100/common/B.lua"] = [[return require("A")]]
FILES["ashitacast/Tester_100/Circular.lua"] = [[require("common/A"); return {}]]
assert(not lac.load("ashitacast/Tester_100/Circular.lua"))
assert(not lac.loaded())
assert(table.concat(said, " | "):find("circular module dependency", 1, true))


-- Native state adapters: current buffs at import, independent duplicate counts,
-- one-shot callbacks, job and zone transitions, and isolation on reload.
local native = require("src.ashita_state")
local buff_list = {{id = 33}, {id = 214}, {id = 214}}
local player_state = { main_job = 3, sub_job = 4, zone = 230 }
local errors = {}
local st = native.new({
  buffs = function() return buff_list end,
  player = function() return player_state end,
}, res, function(e) errors[#errors + 1] = e end)
local bc = st.modules.buffchange
assert(bc.buffs[33] == 1 and bc.buffs[214] == 2)
local gained, lost, once, sub, zone = 0, 0, 0, nil, nil
bc.buffGain:register(function(id)
  assert(id == 604 and bc.buffs[604] == 1)
  gained = gained + 1
end)
bc.buffGain:once(function() once = once + 1 end)
bc.buffLoss:register(function(id)
  assert(id == 214 and bc.buffs[214] == 1)
  lost = lost + 1
end)
st.modules.jobchange.onSubJobChange:register(function(job) sub = job end)
st.modules.zonechange:register(function(new, old) assert(old == 230) zone = new end)
buff_list = {{id = 33}, {id = 214}, {id = 604}}
player_state.sub_job, player_state.zone = 2, 231
st.refresh()
st.refresh()
assert(gained == 1 and lost == 1 and once == 1 and sub == "MNK" and zone == 231)
assert(#errors == 0)
local other = native.new({buffs = function() return {} end,
  player = function() return player_state end}, res, function() end)
assert(other.modules.buffchange.buffs[33] == nil)
assert(other.modules.buffchange ~= bc)

-- Use the native equivalent only when no user module resolves.
FILES["ashitacast/Tester_100/Native.lua"] = [[
  local buffs = require("common/buffChange")
  assert(type(buffs.buffs) == "table")
  assert(buffs == require("buffChange"))
  return {}
]]
assert(lac.load("ashitacast/Tester_100/Native.lua"))
lac.unload()


-- Augmented copies must not be interchangeable simply because their names match.
local meta = require("src.augment_meta")
local path_a = string.char(2, 0x20, 4) .. string.rep("\0", 21)
local path_d = string.char(2, 0x20, 7) .. string.rep("\0", 21)
local trial = string.char(2, 0x40) .. string.rep("\0", 8) .. string.pack("<I2", 5462) .. string.rep("\0", 12)
assert(meta.constraint("D", 1)(path_d))
assert(not meta.constraint("D", 1)(path_a))
assert(not meta.constraint("D", 2)(path_d))
assert(meta.constraint(nil, nil, 5462)(trial))
assert(not meta.constraint(nil, nil, 5463)(trial))
assert(not meta.constraint("unknown")(path_d))
assert(not meta.constraint("D")(nil))
assert(not meta.constraint(nil, 0)(string.rep("\0", 24)))

ITEMS[1005] = { name = "Augmented Hat", slots = 1 << 4, jobs = 1 << 3, level = 1 }
game.items = function(bag)
  if bag ~= 0 then return {} end
  return {
    { bag = 0, slot = 1, id = 1005, count = 1, extdata = path_a },
    { bag = 0, slot = 2, id = 1005, count = 1, extdata = path_d },
    { bag = 0, slot = 3, id = 1005, count = 1, extdata = trial },
  }
end
FILES["ashitacast/Tester_100/Augments.lua"] = [[
  return { HandleDefault = function()
    gFunc.Equip("Head", { Name = "Augmented Hat", AugPath = "D", AugRank = 1 })
  end }
]]
core.sent = {}
assert(lac.load("ashitacast/Tester_100/Augments.lua"))
lac.tick()
assert(core.sent[4] and core.sent[4].index == 2, "path D must select the second copy")
lac.unload()
core.sent = {}
FILES["ashitacast/Tester_100/Trial.lua"] = [[
  return { HandleDefault = function()
    gFunc.Equip("Head", { Name = "Augmented Hat", AugTrial = 5462 })
  end }
]]
assert(lac.load("ashitacast/Tester_100/Trial.lua"))
lac.tick()
assert(core.sent[4] and core.sent[4].index == 3, "trial must select the third copy")
lac.unload()
core.sent = {}
FILES["ashitacast/Tester_100/InvalidAug.lua"] = [[
  return { HandleDefault = function()
    gFunc.Equip("Head", { Name = "Augmented Hat", AugPath = "unknown" })
  end }
]]
assert(lac.load("ashitacast/Tester_100/InvalidAug.lua"))
lac.tick()
assert(not core.sent[4], "invalid path must not equip an arbitrary copy")
lac.unload()


-- User-selected equipment modes persist separately for each character, job and profile.
local modes = require("src.profile_modes")
local writes = 0
local files = {}
local storage = { read = function(path) return files[path] end,
  write = function(path, value) files[path] = value writes = writes + 1 end }
local function make_display()
  local toggles = { AutoDW = true, DTset = false, AutoNIN = false }
  local cycles = { MH = "Default", MeleeSet = "Default" }
  return {
    GetToggle = function(n) return toggles[n] end,
    AdvanceToggle = function(n) toggles[n] = not toggles[n] end,
    GetCycle = function(n) return cycles[n] or "Unknown" end,
    SetCycle = function(n, v)
      if v == "Default" or v == "Hybrid" then cycles[n] = v end
    end,
  }
end
local who = { id = 100, main_job = 13 }
local d = make_display()
local settings_a = modes.open(storage, json, who, "ashitacast/Tester/NIN.lua", d, error)
assert(settings_a.restore())
assert(settings_a.save() and writes == 0)
d.AdvanceToggle("DTset")
d.AdvanceToggle("AutoNIN")
d.SetCycle("MeleeSet", "Hybrid")
assert(settings_a.save() and writes == 1)
assert(settings_a.save() and writes == 1)
local stored = json.decode(files[settings_a.path])
assert(stored.toggles.DTset and stored.toggles.AutoNIN == nil)
local d2 = make_display()
local settings_b = modes.open(storage, json, who, "ashitacast/Tester/NIN.lua", d2, error)
assert(settings_b.restore() and d2.GetToggle("DTset") and not d2.GetToggle("AutoNIN"))
assert(d2.GetCycle("MeleeSet") == "Hybrid")
local d3 = make_display()
local other_job = modes.open(storage, json, { id = 100, main_job = 3 }, "ashitacast/Tester/NIN.lua", d3, error)
assert(other_job.restore() and not d3.GetToggle("DTset"))
assert(settings_b.path ~= other_job.path)
local other_char = modes.open(storage, json, { id = 101, main_job = 13 }, "ashitacast/Tester/NIN.lua", d3, error)
assert(other_char.path ~= settings_b.path)


-- J-Haste-compatible native estimate: duplicate slot candidates cannot count twice.
local haste = require("src.haste_estimate")
local pool = {{1, "Ear1", "A", 5}, {2, "Ear1", "B", 6}, {3, "Ear2", "C", 4}, {4, "Back", {Name="Cape"}, 10}}
local chosen, dw = haste.choose(pool, 11)
assert(dw == 10 and chosen.Ear1 == "B" and chosen.Ear2 == "C" or dw == 10 and chosen.Back.Name == "Cape")
local duplicate, total = haste.choose({{1,"Ear1","A",5},{2,"ear1","B",6}}, 11)
assert(total == 6 and duplicate.ear1 == "B")
local zero, sum = haste.choose(pool, 0)
assert(next(zero) == nil and sum == 0)
local active = {}
local est = haste.new({GetPlayer=function() return {MainJob="NIN",SubJob="WAR"} end,
  GetBuffCount=function(id) return active[id] or 0 end})
assert(est.estimated and est.totalHaste == 256 and est.dwNeeded == 39)
active[33] = 1
assert(est.magicHaste == 150 and est.dwNeeded < 39)
est.hasteTier = 2
assert(est.magicHaste == 307)
active[214] = 3
assert(est.magicHaste == 448 and est.dwNeeded == 1)
est.hasteTier = 3
assert(est.hasteTier == 2)
-- Original files still take priority. Missing J-Haste has one shared instance.
FILES["ashitacast/Tester_100/common/J-Haste.lua"] = nil
FILES["ashitacast/Tester_100/Estimate.lua"] = [[
  local a = gFunc.LoadFile("common/J-Haste.lua")
  assert(a and a.estimated and a == require("common/J-Haste"))
  assert(a == gFunc.LoadFile("common/J-Haste.lua"))
  return {}
]]
assert(lac.load("ashitacast/Tester_100/Estimate.lua"))
lac.unload()


-- Imported profile initialization errors are not reported as successful loads.
FILES["ashitacast/Tester_100/InitError.lua"] = [[
  return { OnLoad = function() error("initialization failed in fixture") end }
]]
assert(not lac.load("ashitacast/Tester_100/InitError.lua"))
assert(not lac.loaded())
assert(table.concat(said, " | "):find("initialization failed in fixture", 1, true))
-- Shared GCDisplay is loaded only once even when both profile and include import it.
FILES["ashitacast/Tester_100/common/gcdisplay.lua"] = [[return {}]]
FILES["ashitacast/Tester_100/common/gcinclude.lua"] = [[
  return { display = gFunc.LoadFile("common/gcdisplay.lua") }
]]
FILES["ashitacast/Tester_100/Shared.lua"] = [=[
  local gc = gFunc.LoadFile("common/gcinclude.lua")
  local display = gFunc.LoadFile("common\\gcdisplay.lua")
  assert(gc.display == display and display == require("common.gcdisplay"))
  return {}
]=]
assert(lac.load("ashitacast/Tester_100/Shared.lua"))
lac.unload()


-- Existing profile equipment aliases are local, explicit and defer to the mod phase.
FILES["ashitacast/Tester_100/ManualModes.lua"] = [[
  local function alias(cmd)
    AshitaCore:GetChatManager():QueueCommand(-1, cmd)
  end
  return {
    OnLoad = function()
      alias("/alias /MH /lac fwd MH")
      alias("/alias /dt /lac fwd dt")
      alias("/alias /say /lac fwd say")
      alias("/alias /oh /lac fwd dt")
      alias("/alias /kite /ma Cure <me>")
    end,
    HandleCommand = function(args)
      print(table.concat(args, "|"))
    end,
  }
]]
assert(lac.load("ashitacast/Tester_100/ManualModes.lua"))
local before = #said
assert(lac.typed('/MH "Example Sword"') == false)
assert(lac.typed("/dt") == false)
assert(#said == before)
assert(lac.typed("/say hi") == nil)
assert(lac.typed("/oh") == nil)
assert(lac.typed("/kite") == nil)
assert(lac.typed("//mh") == nil)
lac.tick()
assert(said[#said - 1]:find("mh|Example Sword", 1, true))
assert(said[#said]:find("dt", 1, true))
lac.unload()
assert(lac.typed("/dt") == nil)
assert(lac.load("ashitacast/Tester_100/ManualModes.lua"))
assert(lac.typed("/dt") == false)
local count = #said
lac.unload()
lac.tick()
assert(#said == count)


-- Movement gear and party-name queries use actual read-only character state.
local original_player, original_party = game.player, game.party
local pos = { x = 1, y = 0, z = 2 }
local zone = 230
game.player = function()
  local p = original_player()
  p.pos, p.zone = pos, zone
  return p
end
game.party = function()
  return {{slot=0, name="Tester"}, {slot=3, name="Partner"}}
end
FILES["ashitacast/Tester_100/Movement.lua"] = [[
  local party = AshitaCore:GetMemoryManager():GetParty()
  assert(party:GetMemberName(0) == "Tester")
  assert(party:GetMemberName(3) == "Partner")
  assert(party:GetMemberName(2) == "")
  return {
    HandleDefault = function()
      local moving = gData.GetPlayer().IsMoving
      assert(moving == gData.GetPlayer().IsMoving)
      print(moving and "movement" or "stationary")
    end,
  }
]]
assert(lac.load("ashitacast/Tester_100/Movement.lua"))
lac.tick()
assert(said[#said]:find("stationary", 1, true))
pos.x = 2
lac.tick()
assert(said[#said]:find("movement", 1, true))
lac.tick()
assert(said[#said]:find("stationary", 1, true))
zone, pos.z = 231, 100
lac.tick()
assert(said[#said]:find("stationary", 1, true))
pos.z = 101
lac.tick()
assert(said[#said]:find("movement", 1, true))
lac.unload()
assert(lac.load("ashitacast/Tester_100/Movement.lua"))
lac.tick()
assert(said[#said]:find("stationary", 1, true))
lac.unload()
game.player, game.party = original_player, original_party


-- Documented LuAshitacast status fields: no guessed resistance or job level.
local old_player, old_party, old_target, old_jobs, old_stats = game.player, game.party, game.target, game.jobs, game.stats
local selected = { id = 101 }
local party_members = {{slot=0,party=0,id=100,name="Tester"},
  {slot=2,party=0,id=101,name="Friend"},
  {slot=6,party=1,id=102,name="Alliance"}}
game.party = function() return party_members end
game.target = function() return selected end
game.jobs = function() return {levels={[3]=99,[4]=75}} end
game.stats = function() return {attack=123,defense=456,resist={1,2,3,4,5,6,7,8}} end
FILES["ashitacast/Tester_100/StatusFields.lua"] = [[
  local p = gData.GetPlayer()
  assert(p.MainJobLevel == 99 and p.MainJobSync == 75)
  assert(p.SubJobLevel == 75 and p.SubJobSync == 37)
  local stats = gData.GetEquipScreen()
  assert(stats.Attack == 123 and stats.Defense == 456)
  assert(stats.FireResistance == 1 and stats.IceResistance == 2 and stats.WindResistance == 3)
  assert(stats.EarthResistance == 4 and stats.LightningResistance == 5 and stats.WaterResistance == 6)
  assert(stats.LightResistance == 7 and stats.DarkResistance == 8)
  local player = AshitaCore:GetMemoryManager():GetPlayer()
  assert(player:GetHPMax() == 900 and player:GetMPMax() == 500 and player:GetJobLevel(3) == 99)
  assert(gData.GetEntity(999) == nil)
  local party = gData.GetParty()
  local alliance = gData.GetAlliance()
  assert(party.Count == 2 and party.InParty and party.Target and not party.ActionTarget)
  assert(alliance.Count == 3 and alliance.InAlly and alliance.Target)
  return {
    HandleDefault = function()
      local a, b = gData.GetParty(), gData.GetAlliance()
      print(tostring(a.Target) .. "|" .. tostring(b.Target))
    end,
  }
]]
assert(lac.load("ashitacast/Tester_100/StatusFields.lua"))
selected = {id=102}
lac.tick()
assert(said[#said]:find("false|true", 1, true))
selected = nil
lac.tick()
assert(said[#said]:find("false|false", 1, true))
lac.unload()
game.stats = function() return nil end
FILES["ashitacast/Tester_100/UnknownStats.lua"] = [[
  local s = gData.GetEquipScreen()
  assert(s.Attack == nil and s.FireResistance == nil)
  return {}
]]
assert(lac.load("ashitacast/Tester_100/UnknownStats.lua"))
lac.unload()
game.player, game.party, game.target, game.jobs, game.stats = old_player, old_party, old_target, old_jobs, old_stats


-- Conventional resource names and read-only party status.
local previous_party, previous_jp, previous_stats = game.party, game.job_points, game.stats
local previous_item, previous_ability = res.item, res.ability
game.party = function()
  return {{slot=2,party=0,id=200,name="Other",hp=700,mp=100,tp=500,hpp=70,mpp=50,
    main_job=1,sub_job=2,main_level=99,sub_level=49,zone=230}}
end
game.job_points = function() return {[3]={spent=1200}} end
game.stats = function() return nil end
res.item = function(id)
  if id == 4321 then return {id=id,name="Example Ring",flags=1,stack=1,level=99,slots=8192,jobs=8} end
  return previous_item(id)
end
res.ability = function(id)
  if id == 600 then return {id=id,name="Example Ability",kind=1,recast_id=42} end
  return previous_ability(id)
end
FILES["ashitacast/Tester_100/ResourceStatus.lua"] = [[
  local mem = AshitaCore:GetMemoryManager()
  local p = mem:GetParty()
  assert(p:GetMemberHP(0) == 900 and p:GetMemberMP(2) == 100)
  assert(p:GetMemberTP(2) == 500 and p:GetMemberHPPercent(2) == 70)
  assert(p:GetMemberMainJobLevel(2) == 99 and p:GetMemberServerId(2) == 200)
  assert(p:GetMemberIsActive(2) == 1 and p:GetMemberIsActive(4) == 0)
  assert(p:GetMemberHP(4) == nil)
  local pl = mem:GetPlayer()
  assert(pl:GetJobPointsSpent(3) == 1200 and pl:GetJobPointsSpent(9) == nil)
  assert(pl:GetAttack() == nil and pl:GetDefense() == nil)
  local r = AshitaCore:GetResourceManager()
  local item = r:GetItemById(4321)
  assert(item.Name[1] == "Example Ring" and item.Id == 4321 and item.Level == 99)
  assert(item.name == "Example Ring" and item.Slots == 8192)
  assert(r:GetItemById(65534) == nil)
  local spell = r:GetSpellById(1)
  assert(spell.Name[1] == "Cure" and spell.ManaCost == 8)
  assert(spell.CastTime == 8 and spell.RecastDelay == 20)
  local ability = r:GetAbilityById(600)
  assert(ability.Name[1] == "Example Ability" and ability.RecastTimerId == 42)
  return {}
]]
assert(lac.load("ashitacast/Tester_100/ResourceStatus.lua"), table.concat(said, " | "))
lac.unload()
game.party, game.job_points, game.stats = previous_party, previous_jp, previous_stats
res.item, res.ability = previous_item, previous_ability


-- Read-only inventory and equipment views retain unknown values and slot identity.
local old_items, old_bag_size, old_equipment, old_entity_by_tag = game.items, game.bag_size, game.equipment, game.entity_by_tag
local equipped = { [4] = {bag=8,slot=3,id=1001} }
local pet = {id=300,index=30,name="Example Pet",kind="npc",hpp=85,mpp=40,tp=1250,distance=4,status=1}
game.items = function(bag)
  if bag == 8 then return {{bag=8,slot=3,id=1001,count=1,locked=0,extdata="example"}} end
  return old_items(bag)
end
game.bag_size = function(bag) return bag == 8 and 80 or 0 end
game.equipment = function() return equipped end
game.entity_by_tag = function(tag) if tag == "pet" then return pet end end
core.sent = {}
FILES["ashitacast/Tester_100/InventoryStatus.lua"] = [[
  local inv = AshitaCore:GetMemoryManager():GetInventory()
  assert(inv:GetContainerCountMax(8) == 80)
  assert(inv:GetContainerCount(8) == 1)
  assert(inv:GetContainerItem(8,3).Id == 1001)
  assert(inv:GetContainerItem(8,3).Count == 1)
  assert(inv:GetContainerItem(8,0) == nil and inv:GetContainerItem(8,2) == nil)
  assert(inv:GetContainerItem(999,3) == nil)
  local item = gData.GetEquipment().Head
  assert(item.Container == 8 and item.Item.Index == 3)
  assert(item.Item.Count == 1 and item.Item.ExtData == "example")
  assert(item.Resource.Name[1] == "Fast Hat")
  local pet = gData.GetPet()
  assert(pet.HPP == 85 and pet.TP == 1250 and pet.MPP == 40)
  return {}
]]
assert(lac.load("ashitacast/Tester_100/InventoryStatus.lua"), table.concat(said, " | "))
lac.unload()
pet.status = 2
FILES["ashitacast/Tester_100/DeadPet.lua"] = [[assert(gData.GetPet() == nil); return {}]]
assert(lac.load("ashitacast/Tester_100/DeadPet.lua"))
lac.unload()
game.items, game.bag_size, game.equipment, game.entity_by_tag = old_items, old_bag_size, old_equipment, old_entity_by_tag


-- Unsupported status methods fail explicitly rather than inventing zero.
FILES["ashitacast/Tester_100/UnavailableStatus.lua"] = [[
  local p = AshitaCore:GetMemoryManager():GetPlayer()
  local ok, err = pcall(function() return p:GetNonexistentStatus() end)
  assert(not ok and tostring(err):find("Unsupported Ashita method",1,true))
  return {}
]]
assert(lac.load("ashitacast/Tester_100/UnavailableStatus.lua"), table.concat(said, " | "))
lac.unload()


-- Recast views use the original 60-Hz units, with no fabricated shared-ability name.
local recast_adapter = require("src.ashita_recast")
local recast_state = {spells={[1]=1.25},abilities={[0]=30,[42]=2.5,[9]=0}}
local abilities = {600,601}
local records = {[600]={id=600,name="One",recast_id=42},[601]={id=601,name="Two",recast_id=9}}
local view = recast_adapter.new({recasts=function() return recast_state end,
  abilities=function() return abilities end},{ability=function(id) return records[id] end})
assert(view:GetSpellTimer(1) == 75 and view:GetSpellTimer(2) == 0)
assert(view:GetAbilityTimerId(0) == 0 and view:GetAbilityTimer(0) == 1800)
assert(view:GetAbilityTimerId(1) == 9 and view:GetAbilityTimer(1) == 0)
assert(view:GetAbilityTimerId(2) == 42 and view:GetAbilityTimer(2) == 150)
assert(view:GetAbilityTimerId(32) == nil)
assert(view.ability_by_timer(42).name == "One")
records[601].recast_id = 42
assert(view.ability_by_timer(42) == nil)
recast_state = nil
assert(view:GetSpellTimer(1) == nil and view:GetAbilityTimer(0) == nil)


-- Initialization uses the known compatibility block, not generic delayed action rewriting.
local gc = require("src.gc_compat")
local legacy = [[function gcinclude.Initialize()
  gcdisplay.Initialize:once(2);
  gcinclude.SetVariables:once(2);
  gcinclude.SetAlias:once(2);
end
local function untouched() other:once(8) end]]
local converted = gc.prepare("common/gcinclude.lua", legacy)
assert(converted:find("gcinclude.SetVariables()",1,true))
assert(converted:find("other:once(8)",1,true))
assert(gc.prepare("other.lua",legacy) == legacy)
local old_ui = ui
local visible, rendered_spec, handler = false, nil, nil
ui = {
  window=function(_, spec) rendered_spec=spec end,
  open=function() visible=true end, close=function() visible=false end,
  is_open=function() return visible end,
  on=function(_, cb) handler=cb end
}
local init_count, save_count = 0, 0
local values = {}
local d = {
  Initialize=function() init_count=init_count+1 end,
  CreateToggle=function(n,v) values[n]=v end,
  GetToggle=function(n) return values[n] end,
  AdvanceToggle=function(n) values[n]=not values[n] end,
  CreateCycle=function(n,v) values[n]=v[1] end,
  GetCycle=function(n) return values[n] end,
  AdvanceCycle=function(n) values[n]="Hybrid" end,
}
local menu=gc.attach(d,error)
d.Initialize()
d.Initialize()
assert(init_count == 1)
d.CreateToggle("DTset",false)
d.CreateToggle("AutoNIN",false)
d.CreateCycle("MeleeSet",{"Default","Hybrid"})
menu.toggle(function() save_count=save_count+1 end)
assert(visible and #rendered_spec.elements == 3)
handler(nil,{kind="press",id="DTset",index=1})
assert(values.DTset and save_count == 1)
handler(nil,{kind="press",id="MeleeSet",index=1})
assert(values.MeleeSet == "Hybrid" and save_count == 2)
handler(nil,{kind="press",id="AutoNIN",index=1})
assert(not values.AutoNIN and save_count == 2)
local stale=handler
menu.close()
assert(not visible)
stale(nil,{kind="press",id="DTset",index=1})
assert(values.DTset and save_count == 2)
ui=old_ui


-- Integrate the actual loader, a representative legacy include and a shared
-- display. This fixture is synthetic; it contains no player's profile or gear.
do
  local original_ui = ui
  local shown, spec, cb = false, nil, nil
  ui = {
    window = function(_, s) spec = s end,
    open = function() shown = true end,
    close = function() shown = false end,
    is_open = function() return shown end,
    on = function(_, f) cb = f end,
  }
  FILES["ashitacast/Tester_100/common/gcdisplay.lua"] = [[
    local d, values, n = {}, {}, 0
    function d.Initialize() n = n + 1; assert(n == 1, "duplicate initialization") end
    function d.Unload() n = n - 1; assert(n == 0, "duplicate unload") end
    function d.CreateToggle(name, value) values[name] = value end
    function d.GetToggle(name) return values[name] end
    function d.AdvanceToggle(name) values[name] = not values[name] end
    function d.CreateCycle(name, choices) values[name] = choices[1] end
    function d.GetCycle(name) return values[name] end
    function d.AdvanceCycle(name) values[name] = "Hybrid" end
    function d.SetCycle(name, value) values[name] = value end
    return d
  ]]
  FILES["ashitacast/Tester_100/common/gcinclude.lua"] = [[
    gcdisplay = gFunc.LoadFile("common/gcdisplay.lua")
    gcdisplay.Initialize()
    gcinclude = {}
    function gcinclude.SetVariables() gcdisplay.CreateToggle("DTset", true) end
    function gcinclude.SetAlias() end
    function gcinclude.Initialize()
      gcdisplay.Initialize:once(2);
      gcinclude.SetVariables:once(2);
      gcinclude.SetAlias:once(2);
    end
    function gcinclude.Unload() gcdisplay.Unload() end
    return gcinclude
  ]]
  FILES["ashitacast/Tester_100/IntegratedModes.lua"] = [[
    local include = gFunc.LoadFile("common/gcinclude.lua")
    gcdisplay = gFunc.LoadFile("common/gcdisplay.lua")
    return {
      OnLoad = function()
        include.Initialize()
        gcdisplay.Initialize()
        gcdisplay.CreateToggle("DTset", false)
        gcdisplay.CreateCycle("MeleeSet", {"Default", "Hybrid"})
        assert(gcdisplay.GetToggle("DTset") == false)
      end,
      OnUnload = function() include.Unload(); gcdisplay.Unload() end,
      HandleDefault = function()
        print(gcdisplay.GetCycle("MeleeSet") .. "|" .. tostring(gcdisplay.GetToggle("DTset")))
      end
    }
  ]]
  assert(lac.load("ashitacast/Tester_100/IntegratedModes.lua"), table.concat(said, " | "))
  lac.command({"modes"})
  assert(shown and #spec.elements == 3)
  cb(nil, {kind="press", id="MeleeSet", index=1})
  cb(nil, {kind="press", id="DTset", index=1})
  lac.tick()
  assert(said[#said]:find("Hybrid|true", 1, true))
  local before = #said
  lac.unload()
  assert(not shown and not lac.loaded())
  for i = before + 1, #said do
    assert(not said[i]:find("duplicate unload", 1, true))
  end
  FILES["ashitacast/Tester_100/common/gcdisplay.lua"] = nil
  FILES["ashitacast/Tester_100/common/gcinclude.lua"] = nil
  FILES["ashitacast/Tester_100/IntegratedModes.lua"] = nil
  ui = original_ui
end
