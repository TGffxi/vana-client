-- Small bounded local planner using the game's own collision and floor queries.
-- Never teleports or writes position. No full navmesh: if no safe local step exists, stop.
local M={}
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.z-b.z)^2) end
local function inside(s,p) return distance(s.origin,p)<=s.radius end
local function finite(n) return type(n)=="number" and math.abs(n)<math.huge end

local function clear(from,to,geo)
  local length=distance(from,to)
  if length<0.05 then return true end
  if not finite(from.y) then return false end
  local previous={x=from.x,y=from.y,z=from.z}
  local count=math.max(1,math.ceil(length/1.5))
  for i=1,count do
    local x=from.x+(to.x-from.x)*i/count
    local z=from.z+(to.z-from.z)*i/count
    local y=geo.floor(x,z,previous.y)
    if not finite(y) or math.abs(y-previous.y)>1.2 then return false end
    -- At character torso height, check both the centre and the sides of the walking segment.
    local sx,sz=-(to.z-from.z)/length*0.35,(to.x-from.x)/length*0.35
    for _,side in ipairs({0,-1,1}) do
      local a={x=previous.x+sx*side,y=previous.y-0.8,z=previous.z+sz*side}
      local b={x=x+sx*side,y=y-0.8,z=z+sz*side}
      if geo.raycast(a,b) then return false end
    end
    previous={x=x,y=y,z=z}
  end
  return true
end

function M.plan(s,from,goal,within,geo)
  if not inside(s,from) or not inside(s,goal) or not finite(from.y) then return nil end
  local dist=distance(from,goal)
  if dist<=within then return {x=goal.x,z=goal.z,within=within} end
  local angle=math.atan(goal.z-from.z,goal.x-from.x)
  -- Inspect a short segment only, ending before the target's body.
  local length=math.min(8,math.max(0.25,dist-within))
  local function at(a,l)
    return {x=from.x+math.cos(a)*l,z=from.z+math.sin(a)*l}
  end
  local direct=at(angle,length)
  if inside(s,direct) and clear(from,direct,geo) then
    return {x=direct.x,z=direct.z,within=0.25}
  end
  -- Test bounded side steps; prefer the one that leaves us closer to the goal.
  local best,score
  for _,degrees in ipairs({45,-45,75,-75}) do
    local step=at(angle+math.rad(degrees),math.min(4,math.max(1,length)))
    if inside(s,step) and clear(from,step,geo) then
      local d=distance(step,goal)
      if not best or d<score then best,score=step,d end
    end
  end
  if best then return {x=best.x,z=best.z,within=0.35,detour=true} end
end
return M
