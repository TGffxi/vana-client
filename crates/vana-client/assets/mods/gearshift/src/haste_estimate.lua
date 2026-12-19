-- J-Haste-shaped, read-only estimate for equipment selection. No packet hooks.
-- Buff presence does not identify potency; never label this estimate as exact.
local M = {}
local traits = { NIN = 35, DNC = 35, THF = 30, BLU = 25 }
local subtraits = { NIN = 25, DNC = 15 }

-- Choose the highest sum not exceeding the budget, with at most one piece
-- per slot. Equal sums prefer lower numeric priority, then original order.
-- The bounded dynamic program avoids enumerating 2^n combinations.
function M.choose(pool, budget)
  if type(pool) ~= "table" or type(budget) ~= "number" or budget <= 0 then return {}, 0 end
  budget = math.min(100, math.floor(budget))
  local slots, order = {}, {}
  for index, item in ipairs(pool) do
    if type(item) == "table" and type(item[2]) == "string" and item[3] ~= nil
      and type(item[4]) == "number" and item[4] > 0 and item[4] % 1 == 0 and item[4] <= budget then
      local slot = item[2]:lower()
      if not slots[slot] then slots[slot] = {} order[#order + 1] = slot end
      local options = slots[slot]
      options[#options + 1] = { slot = item[2], item = item[3], dw = item[4],
        priority = tonumber(item[1]) or index, index = index }
    end
  end
  local dp = { [0] = { items = {}, score = 0, tie = 0 } }
  for _, slot in ipairs(order) do
    local nextdp = {}
    local function put(sum, candidate)
      local prev = nextdp[sum]
      if not prev or candidate.score < prev.score or
        (candidate.score == prev.score and candidate.tie < prev.tie) then nextdp[sum] = candidate end
    end
    for sum = 0, budget do
      local prev = dp[sum]
      if prev then
        put(sum, prev)
        for _, piece in ipairs(slots[slot]) do
          if sum + piece.dw <= budget then
            local list = {}
            for i, p in ipairs(prev.items) do list[i] = p end
            list[#list + 1] = piece
            put(sum + piece.dw, { items = list, score = prev.score + piece.priority, tie = prev.tie + piece.index })
          end
        end
      end
    end
    dp = nextdp
  end
  for sum = budget, 0, -1 do
    if dp[sum] then
      local out = {}
      for _, piece in ipairs(dp[sum].items) do out[piece.slot] = piece.item end
      return out, sum
    end
  end
  return {}, 0
end

function M.new(data)
  local proxy = { estimated = true }
  local cfg = { gearHaste = 256, brdBonus = 0, geoBonus = 0, hasteTier = 1 }
  local function count(id) return data.GetBuffCount(id) or 0 end
  local function magic()
    local h = count(33) > 0 and (cfg.hasteTier == 2 and 307 or 150) or 0
    local marches = {126 + 12 * math.min(cfg.brdBonus, 4), 163 + 16 * cfg.brdBonus, 108 + 11 * cfg.brdBonus}
    for i = 1, math.min(3, count(214)) do h = h + marches[i] end
    if count(580) > 0 then h = h + 306 + 11 * cfg.geoBonus end
    if count(604) > 0 then h = h + 150 end
    if count(228) > 0 then h = h + 266 end
    return math.min(448, math.max(0, h))
  end
  local function job_haste()
    -- Do not infer Haste Samba potency from another actor's buff.
    return 0
  end
  local function total() return math.min(819, cfg.gearHaste + magic() + job_haste()) end
  local function needed()
    local p = data.GetPlayer()
    -- Trait assumptions are intended for high-level profiles, not level sync.
    local trait = traits[p.MainJob] or subtraits[p.SubJob]
    if not trait then return "N/A" end
    return math.max(0, math.ceil((1 - 204.8 / (1024 - total())) * 100 - trait))
  end
  function proxy.GetDWGearSet(pool) return M.choose(pool, needed()) end
  -- Martial arts is deliberately unsupported by this NIN-focused fallback.
  function proxy.GetMAGearSet() return {}, 0 end
  local getters = { magicHaste = magic, jobHaste = job_haste, totalHaste = total, dwNeeded = needed,
    maNeeded = function() return "N/A" end }
  return setmetatable(proxy, {
    __index = function(_, k)
      if getters[k] then return getters[k]() end
      return cfg[k]
    end,
    __newindex = function(_, k, v)
      if cfg[k] == nil then return end
      local n = tonumber(v)
      if not n or n ~= n or n == math.huge or n == -math.huge then return end
      if k == "hasteTier" then if n == 1 or n == 2 then cfg[k] = n end
      elseif k == "gearHaste" then cfg[k] = math.max(0, math.min(256, n))
      else cfg[k] = math.max(0, math.min(20, n)) end
    end,
  })
end
return M
