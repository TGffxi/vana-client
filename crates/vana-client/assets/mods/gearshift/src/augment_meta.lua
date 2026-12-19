-- Shared item-augment metadata decoder for Ashitacast XML and LuAshitacast.
local M = {}

-- The bits of 24 bytes of extdata, least significant first.
local function bits(ext, from, count)
  local v = 0
  for k = 0, count - 1 do
    local n = from + k
    local byte = ext:byte(n // 8 + 1) or 0
    if byte & (1 << (n % 8)) ~= 0 then v = v | (1 << k) end
  end
  return v
end

-- An item's augment path, rank and Magian trial, as Ashitacast reads them.
function M.decode(ext)
  if type(ext) ~= "string" or #ext < 12 then return 0, 0, 0 end
  local kind, flags = ext:byte(1), ext:byte(2)
  if kind ~= 2 and kind ~= 3 then return 0, 0, 0 end
  if flags & 0x08 ~= 0 then return 0, 0, 0 end
  if flags & 0x20 ~= 0 then return bits(ext, 16, 2) + 1, bits(ext, 18, 4), 0 end
  if flags == 0x83 then return bits(ext, 32, 2) + 1, bits(ext, 50, 5), 0 end
  if flags & 0x80 ~= 0 then return 0, 0, 0 end
  if flags & 0x40 ~= 0 then return 0, 0, bits(ext, 80, 15) end
  return 0, 0, 0
end

-- An explicit metadata constraint must never silently become a name-only match.
function M.constraint(path, rank, trial)
  if path == nil and rank == nil and trial == nil then return nil end
  local p = type(path) == "string" and ({A = 1, B = 2, C = 3, D = 4})[path:upper()] or tonumber(path)
  local r, t = tonumber(rank), tonumber(trial)
  if (path ~= nil and (not p or p % 1 ~= 0 or p < 1 or p > 4))
    or (rank ~= nil and (not r or r % 1 ~= 0 or r < 0 or r > 31))
    or (trial ~= nil and (not t or t % 1 ~= 0 or t < 1 or t > 32767)) then
    return function() return false end
  end
  return function(ext)
    if type(ext) ~= "string" or #ext < 12 then return false end
    local actual_path, actual_rank, actual_trial = M.decode(ext)
    return (p == nil or actual_path == p)
      and (r == nil or (actual_path ~= 0 and actual_rank == r))
      and (t == nil or actual_trial == t)
  end
end

return M
