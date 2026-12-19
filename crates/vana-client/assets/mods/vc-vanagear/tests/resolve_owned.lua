-- resolve() uses the builder's owned list before walking every bag (packet-hook budget).

local core = require("src.core")

local bags_read = 0
local OWNED = {
  { id = 200, name = "Nuke Hat", bag = 0, index = 2, extdata = nil },
}
core.H = {
  player = function() return { main_job = 4, main_level = 99 } end,
  equipment = function() return { [4] = { bag = 0, slot = 9, id = 100 } } end,
  items = function(bag)
    bags_read = bags_read + 1
    if bag == 0 then return { { bag = 0, slot = 9, id = 100, count = 1, locked = 0 },
      { bag = 0, slot = 2, id = 200, count = 1, locked = 0 } } end
    return {}
  end,
  item = function(id)
    if id == 100 then return { name = "Old Hat", slots = 1 << 4, level = 1, jobs = 0xffff } end
    if id == 200 then return { name = "Nuke Hat", slots = 1 << 4, level = 1, jobs = 0xffff } end
  end,
  now = function() return 0 end,
}
core.record = core.H.item

bags_read = 0
local list = core.resolve({ [4] = { name = "Nuke Hat" } }, { log_names = false, owned = OWNED })
assert(#list == 1 and list[1].id == 200, "owned index picks the hat")
assert(bags_read == 0, "equip bags not walked when owned list suffices, read " .. bags_read)

-- A matching worn item without augment requirements does not need a bag lookup either.
bags_read = 0
assert(core.wants_met({ [4] = { name = "Old Hat" } }, { log_names = false, owned = OWNED }))
assert(bags_read == 0, "matching plain worn item should not read bags")

-- An explicitly requested bag must not be bypassed by the owned cache.
local constrained, missing = core.resolve({ [4] = { name = "Nuke Hat", bag = 8 } }, { log_names = false, owned = OWNED })
assert(#constrained == 0 and missing[4], "wrong bag is not a valid match")

-- When custom extdata is needed, preserve the real bag fallback for a worn piece absent from the cache.
bags_read = 0
assert(core.wants_met({ [4] = { name = "Old Hat", test = function(ext) return ext == nil end } }, { owned = OWNED }))
assert(bags_read == 1, "custom predicate still gets actual item details")
