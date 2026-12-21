local score = require("src.vg.score")
local plan = require("src.vg.plan")
local data = require("src.vg.data")
local function piece(id, slot, speed)
  return { Id=id, Name=tostring(id), Equippable=true, Races=0,
    Server={ level=1, jobs=1<<13, slots=data.SlotBit[slot], mods={ [76]=speed } } }
end
local who = { Job=13, JobName="NIN", Level=99, Sub=0, Race=0 }
local ordinary = piece(999001, 9, 12)
local night = piece(14101, 9, 24) -- legacy static entry must not double count
local dusk = piece(15364, 9, 0)
local belt = piece(999002, 11, 12)
local function build(hour, pool)
  local mode = plan.Mode("Movement")
  mode.TimeHour = hour
  return score.Build(score.Compile(mode), pool, who, {9,11}, {0}, false)
end
local day, _, points = build(12, {ordinary, night, dusk, belt})
assert(day[9] == ordinary or day[11] == belt)
assert(points == 120, "two 12% pieces do not add to 24%")
local n, _, np = build(18, {ordinary, night, belt})
assert(n[9] == night and np == 240 and not n[11], "24% night feet win; redundant belt omitted")
local t, _, tp = build(17, {ordinary, night, dusk})
assert(t[9] == dusk and tp == 240, "dusk-to-dawn starts at 17")
local d, _, dp = build(6, {ordinary, night, dusk})
assert(d[9] == dusk and dp == 240, "dusk-to-dawn lasts until 7")
local q, _, qp = build(7, {ordinary, night, dusk})
assert(q[9] == ordinary and qp == 120, "day starts at 7 for extended boots")
assert(score.MovementSet({hour=5,minute=59}) == "Movement_Night")
assert(score.MovementSet({hour=6}) == "Movement_Twilight")
assert(score.MovementSet({hour=7}) == "Movement")
assert(score.MovementSet({hour=16,minute=59}) == "Movement")
assert(score.MovementSet({hour=17}) == "Movement_Twilight")
assert(score.MovementSet({hour=18}) == "Movement_Night")
assert(score.MovementSet({}) == "Movement")
assert(score.MovementSet(nil) == "Movement")
plan.H.spells = function() return {} end
plan.H.ability = function() return nil end
plan.H.spell = function() return nil end
plan.H.skills = function() return { combat = {} } end
local list = plan.For(who, {}, {})
local have = {}
for _, entry in ipairs(list) do have[entry.Name] = entry.Mode end
assert(have.Movement.TimeHour == 12 and have.Movement_Twilight.TimeHour == 17 and have.Movement_Night.TimeHour == 0)
print("Day, twilight, night and non-stacking movement selection passed")
