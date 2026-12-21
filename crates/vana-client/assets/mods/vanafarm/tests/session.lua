local M=require("src.session")
local function p(x,z,status,tp,target)
  return {id=1,zone=20,pos={x=x,z=z},status=status or 0,hp=100,tp=tp or 0,main_job=1,target=target}
end
local function e(id,x,z,claim,distance)
  return {id=id,kind="mob",pos={x=x,z=z},claim=claim or 0,master=0,hpp=100,status=0,targetable=true,distance=distance or 1}
end
local function tick(s,me,es,t,ready,blocked) return M.tick(s,me,es,ready~=false,t,blocked) end
local s=assert(M.start(p(10,20),30,44,0))
-- Source position is copied, never shifted when moving toward a monster.
local me=p(10,20)
local other=assert(M.start(me,30,44,0))
me.pos.x=99
assert(other.origin.x==10)
assert(M.inside(s,{x=40,z=20}) and not M.inside(s,{x=40.01,z=20}))
local near=e(2,30,20,0,20)
local outside=e(3,41,20,0,1)
local a=tick(s,p(10,20),{near,outside},0)
assert(a.kind=="run" and a.x==30 and s.target==2)
a=tick(s,p(29,20),{e(2,30,20),outside},1)
assert(a.kind=="stop")
a=tick(s,p(29,20),{e(2,30,20),outside},2)
assert(a.kind=="attack" and a.target==2)
assert(s.origin.x==10 and s.origin.z==20)
assert(not tick(s,p(29,20,1,999,2),{e(2,30,20,1)},5))
assert(not tick(s,p(29,20,1,1000,2),{e(2,30,20,1)},5,false))
a=tick(s,p(29,20,1,1000,2),{e(2,30,20,1)},5)
assert(a.kind=="ws" and a.id==44 and a.target==2)
assert(not tick(s,p(29,20,1,1000,2),{e(2,30,20,1)},5.5))
-- Target dies, another outside radius is not selected. Return to original origin.
assert(s.engage_at==nil,"confirmed engagement clears the engage timer")
a=tick(s,p(29,20),{outside},12)
assert(a.kind=="run" and a.x==10 and a.z==20 and s.target==nil)
a=tick(s,p(10,20),{outside},13)
assert(a.kind=="stop" and s.state=="Waiting for monsters")
assert(s.origin.x==10)
-- New start uses a new origin. Foreign claims and pets are not attackable candidates.
local fresh=assert(M.start(p(100,100),10,44,0))
local pet=e(6,101,100); pet.master=9
assert(not tick(fresh,p(100,100),{e(5,101,100,999),pet},0))
assert(fresh.target==nil)
-- Stop at boundary even if the player manually moves, and do not resume.
local edge=assert(M.start(p(0,0),10,44,0))
a=tick(edge,p(0,0),{e(7,9,0,0,9)},0)
assert(a.kind=="run")
a=tick(edge,p(11,0),{e(7,9,0)},1)
assert(a.kind=="stop" and not edge.active)
assert(not tick(edge,p(0,0),{},2))
-- Stuck movement, wrong target, wrong zone, and pause.
local stuck=assert(M.start(p(0,0),10,44,0))
assert(tick(stuck,p(0,0),{e(7,9,0,0,9)},0).kind=="run")
assert(tick(stuck,p(0,0),{e(7,9,0,0,9)},7).kind=="stop" and not stuck.active)
local pause=assert(M.start(p(0,0),10,44,0))
assert(tick(pause,p(0,0),{e(7,9,0,0,9)},0).kind=="run")
assert(tick(pause,p(0,0),{},1,true,true).kind=="stop")
assert(pause.active)
local z=p(0,0); z.zone=21
tick(pause,z,{},2)
assert(not pause.active)
local wrong=assert(M.start(p(0,0),10,44,0))
wrong.target=7
tick(wrong,p(0,0,1,1000,8),{},1)
assert(not wrong.active)

-- Confirmed engagement does not poison the next fight even after a long combat.
local loop=assert(M.start(p(0,0),10,44,0))
assert(tick(loop,p(0,0),{e(7,1,0)},0).kind=="attack")
tick(loop,p(0,0,1,0,7),{e(7,1,0,1)},1)
assert(loop.engage_at==nil)
assert(tick(loop,p(0,0),{e(8,1,0)},20).kind=="attack")
assert(loop.target==8 and loop.active)

-- Moving monster during combat, including the radius boundary.
local chase=assert(M.start(p(0,0),20,44,0))
assert(tick(chase,p(0,0),{e(7,1,0)},0).kind=="attack")
a=tick(chase,p(0,0,1,1000,7),{e(7,9,0,1,9)},1)
assert(a.kind=="run" and a.x==9 and chase.origin.x==0)
a=tick(chase,p(7,0,1,1000,7),{e(7,9,0,1,2)},2)
assert(a.kind=="stop")
a=tick(chase,p(7,0,1,1000,7),{e(7,9,0,1,2)},3)
assert(a.kind=="ws" and a.heading==nil)
tick(chase,p(7,0,1,1000,7),{e(7,21,0,1,14)},4)
assert(not chase.active)
-- Accept only an in-area replacement already attacking/claimed by us after previous death.
local swap=assert(M.start(p(0,0),20,44,0))
swap.target=7
local dead=e(7,1,0); dead.hpp=0
local next=e(8,2,0,1)
a=tick(swap,p(0,0,1,1000,8),{dead,next},1)
assert(swap.active and swap.target==8 and a.kind=="ws")
local manual=assert(M.start(p(0,0),20,44,0))
manual.target=7
tick(manual,p(0,0,1,1000,8),{e(7,1,0),next},1)
assert(not manual.active)
-- Facing correction without a weapon skill, and bounded WS refusal retries.
local face=assert(M.start(p(0,0),20,44,0))
face.target=7
local me2=p(0,0,1,0,7); me2.heading=math.pi
a=tick(face,me2,{e(7,1,0,1)},1)
assert(a.kind=="turn" and a.heading==0)
local ws=assert(M.start(p(0,0),20,44,0)); ws.target=7
for _,t in ipairs({1,4,7}) do
  assert(tick(ws,p(0,0,1,1000,7),{e(7,1,0,1)},t).kind=="ws")
end
tick(ws,p(0,0,1,1000,7),{e(7,1,0,1)},10)
assert(not ws.active)
-- The local planner's failure must end movement rather than blindly run into the wall.
local no_path=assert(M.start(p(0,0),20,44,0))
a=M.tick(no_path,p(0,0),{e(7,9,0,0,9)},true,0,false,function() return nil end)
assert(a.kind=="stop" and not no_path.active)

-- WS eligibility and actual action confirmations.
local b=assert(M.start(p(0,0),20,44,0)); b.target=7
local enemy=e(7,1,0,1)
local function bt(t,ready,choose)
  return M.tick(b,p(0,0,1,1000,7),{enemy},true,t,false,nil,ready,choose)
end
assert(not bt(1,function() return false,95 end))
assert(b.active and b.state:find("95") and not b.ws_tries)
assert(bt(2,function()return true end).kind=="ws")
M.note_action(b,{actor=999,category=3,param=44,targets={{id=7,results={{miss=0,proc={kind=6}}}}}},2.1)
assert(not b.burst)
M.note_action(b,{actor=1,category=3,param=44,targets={{id=8,results={{miss=0,proc={kind=6}}}}}},2.2)
assert(not b.burst)
M.note_action(b,{actor=1,category=3,param=44,targets={{id=7,results={{miss=1,proc={kind=6}}}}}},2.3)
assert(not b.burst)
M.note_action(b,{actor=1,category=3,param=44,targets={{id=7,results={{miss=0,proc={kind=6}}}}}},2.4)
assert(b.burst and b.burst.chain==11 and b.ws_tries==0)
assert(not bt(3,function()return true end,function()error("early burst")end))
assert(b.burst and b.state:find("Magic Burst in"))
a=bt(6.5,function()return true end,function(chain,left)
  assert(chain==11 and left>4); return {id=321,name="Katon: San"}
end)
assert(a.kind=="mb" and a.target==7 and a.id==321 and a.chain==11 and a.until_at==2.4+8.5 and a.heading==nil and not b.burst)
local follow=bt(6.75,function()return true end,function()error("duplicate burst")end)
assert(not follow or follow.kind~="mb")
print("VanaFarm session checks passed")

-- The next skillchain uses another valid San when the first is cooling down.
local repeat_sc=assert(M.start(p(0,0),20,44,0)); repeat_sc.target=7
local function light(now)
  M.note_action(repeat_sc,{actor=1,category=3,param=44,targets={{id=7,results={{miss=0,proc={kind=1}}}}}},now)
end
local choose=require("src.burst")
local available={{id=1,element=0,cast=1.5,name="Katon: San"},{id=3,element=2,cast=1.5,name="Huton: San"}}
local cds={}
local function tick_mb(t)
  return M.tick(repeat_sc,p(0,0,1,1000,7),{enemy},true,t,false,nil,function()return true end,
    function(c,left)return choose.choose(c,left,available,function()return true end,cds)end)
end
light(1); assert(not tick_mb(4.99)); assert(tick_mb(5).id==1)
cds[1]=30; light(6); assert(not tick_mb(9.99)); assert(tick_mb(10).id==3)
cds[3]=1; light(11); assert(not tick_mb(15) and repeat_sc.state:find("recast"))
cds[3]=0; assert(tick_mb(16).id==3)
light(20); assert(not tick_mb(23.99)); local late=tick_mb(28.6)
assert(not late or late.kind~="mb")

-- Facing is a separate update before a WS, not a simultaneous native turn.
local prepare=assert(M.start(p(0,0),20,44,0));prepare.target=7
local pm=p(0,0,1,1000,7);pm.heading=math.pi
local pa=tick(prepare,pm,{e(7,1,0,1)},1)
assert(pa.kind=="turn" and not prepare.ws_tries)
pm.heading=0
assert(not tick(prepare,pm,{e(7,1,0,1)},1.1))
pa=tick(prepare,pm,{e(7,1,0,1)},1.25)
assert(pa.kind=="ws" and pa.heading==nil and prepare.ws_tries==1)

-- MB facing correction retains the confirmed burst until the next update.
local bm=assert(M.start(p(0,0),20,44,0));bm.target=7
local pm2=p(0,0,1,1000,7);pm2.heading=math.pi
M.note_action(bm,{actor=1,category=3,param=44,targets={{id=7,results={{miss=0,proc={kind=1}}}}}},1)
local function mbtick(t)
  return M.tick(bm,pm2,{enemy},true,t,false,nil,function()return true end,
    function(c,left)return choose.choose(c,left,available,function()return true end,{})end)
end
assert(mbtick(1.25).kind=="turn" and bm.burst)
pm2.heading=0
assert(not mbtick(4.99))
local ma=mbtick(5)
assert(ma.kind=="mb" and ma.heading==nil and not bm.burst)
