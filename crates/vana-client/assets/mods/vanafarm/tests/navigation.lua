local nav=require("src.navigation")
local s={origin={x=0,z=0},radius=10}
local from={x=0,y=0,z=0}
local goal={x=9,z=0}
local flat={floor=function() return 0 end,raycast=function() return nil end}
local direct=assert(nav.plan(s,from,goal,2,flat))
assert(math.abs(direct.x-7)<0.001 and math.abs(direct.z)<0.001)
local wall={floor=flat.floor,raycast=function(a,b)
  if a.x<2 and b.x>=2 and math.abs(b.z)<1 then return {} end
end}
local detour=assert(nav.plan(s,from,goal,2,wall))
assert(detour.detour and math.abs(detour.z)>1)
assert(detour.x^2+detour.z^2<=100)
local blocked={floor=flat.floor,raycast=function() return {} end}
assert(not nav.plan(s,from,goal,2,blocked))
assert(not nav.plan(s,from,{x=11,z=0},2,flat))
local cliff={floor=function(x) if x>0.1 then return 6 end return 0 end,raycast=flat.raycast}
-- All trial directions have positive x and encounter a discontinuous floor.
assert(not nav.plan(s,from,goal,2,cliff))
assert(not nav.plan(s,from,goal,2,{floor=function() end,raycast=flat.raycast}))
