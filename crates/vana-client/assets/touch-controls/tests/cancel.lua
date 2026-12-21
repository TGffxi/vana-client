-- Standalone Lua 5.4 regression test. Run from assets/touch-controls.
package.path="./?.lua;./?/init.lua;"..package.path
local panel=require("src.panel")
local keys=require("src.keys")
local cfg={on=true,floating_sticks=false}
local callbacks,rects,pressed,held={},{},{},{}
local touch,mouse
local mode="field"
local mobile_regions=nil
local addon_regions={}
mods={call=function(id,name) assert(id=="mobile-ui" and name=="touch_regions"); if not mobile_regions then error("not loaded") end;return mobile_regions end}
local obstacles={{name="chat",shown=true,x=0,y=470,w=900,h=250},{name="party",shown=true,x=1050,y=0,w=230,h=210}}
local chat={shown=true,x=0,y=630,w=900,h=90,room={x=0,y=470,w=900,h=250}}
settings={get=function(k)return cfg[k]end}
events={on=function(n,f)callbacks[n]=f end}
game={player=function()return {name="Test"}end}
ui={native={
  panels=function()return obstacles end,
  touch_regions=function()
    local all={}
    for _,r in ipairs(obstacles)do all[#all+1]=r end
    for _,r in ipairs(addon_regions)do all[#all+1]=r end
    return all
  end,
  rect=function(n)if n=="chat" then return chat end end,
  windows=function()if mode=="menu" then return {"menu"} elseif mode=="prompt" then return {"prompt","magic"} else return {} end end,
  menu_open=function()return mode=="menu" or mode=="prompt"end
}}
hud={screen=function()return {width=1280,height=720,ui_scale=1}end,
  rect=function(id,s)rects[id]=s end,text=function()end,remove=function(id)rects[id]=nil end}
input={on_touch=function(f)touch=f end,on_mouse=function(f)mouse=f end,
  send=function(k,d)held[k]=d end,press=function(k)pressed[#pressed+1]=k end,typing=function()return mode=="typing"end}
dofile("init.lua")
local function frame(dt)callbacks.frame(dt or 0.016)end
local function e(kind,id,x,y,blocked)return touch({kind=kind,id=id,x=x,y=y,blocked=blocked})end
local function centre(id)local r=assert(rects["tc2_"..id],id);return r.x+r.w/2,r.y+r.h/2,r end
local function click(id,f)local x,y=centre(id);assert(e("start",f,x,y));assert(e("end",f,x,y))end
local function check_clear()for _,v in pairs(held)do assert(v~=true,"held key leaked")end end
frame()
for id,r in pairs(rects)do
  if not id:find("_knob")then
    for _,p in ipairs(obstacles)do assert(not panel.intersects(r,p),id.." overlaps "..p.name)end
  end
end
click("target",1);click("next",2);click("accept",4);click("cancel",5);click("menu",6)
assert(rects.tc2_prev==nil)
assert(table.concat(pressed,",")=="numpad0,tab,enter,escape,numpad-")
assert(rects.tc2_ctrl and rects.tc2_alt)
click("macro1",20);click("macro10",21)
click("alt",22);click("macro1",23);click("macro10",24)
assert(table.concat(pressed,",")=="numpad0,tab,enter,escape,numpad-,ctrl+1,ctrl+0,alt+1,alt+0")
for slot=1,10 do
  assert(keys.macro_key("ctrl",slot)=="ctrl+"..tostring(slot%10))
  assert(keys.macro_key("alt",slot)=="alt+"..tostring(slot%10))
end
local bx,by=centre("macro3");local count=#pressed
assert(e("start",25,bx,by));assert(e("cancel",25,bx,by));assert(#pressed==count)
click("ctrl",26)
assert(not e("start",7,40,680));assert(not e("move",7,600,300));assert(not e("end",7,600,300))
local mx,my,m=centre("move");local cx,cy,c=centre("cam")
assert(not e("start",8,mx,my,true))
assert(e("start",10,mx,my-m.h*0.38));assert(e("start",11,cx+c.w*0.38,cy))
frame();assert(held.numpad8 and held.right)
assert(e("cancel",10,mx,my));frame();assert(not held.numpad8 and held.right)
assert(e("end",11,cx,cy));frame();check_clear()
-- A menu opening while a stick is held releases movement and never carries it into navigation.
assert(e("start",12,mx,my-m.h*0.35));frame();assert(held.numpad8)
mode="menu"
obstacles[#obstacles+1]={name="command",shown=true,x=1030,y=0,w=250,h=470}
frame();check_clear();assert(rects.tc2_move==nil);assert(rects.tc2_macro1==nil);assert(e("end",12,mx,my))
assert(not e("start",27,1100,300))
for _,r in pairs(rects)do assert(not panel.intersects(r,obstacles[#obstacles]))end
local nx,ny,n=centre("cam")
pressed={};assert(e("start",13,nx,ny-n.h*0.36));frame();assert(pressed[1]=="up")
for i=1,5 do frame(0.1)end
assert(#pressed>=2);assert(not held.up);assert(e("end",13,nx,ny));frame();check_clear()
click("cancel",14);assert(pressed[#pressed]=="escape")
-- Typing releases controls and leaves the chat/keyboard alone.
mode="typing";frame();check_clear();assert(next(rects)==nil)
assert(not e("start",15,100,650))
table.remove(obstacles)
mode="prompt";frame();assert(rects.tc2_target and rects.tc2_cam)
local tx,ty=centre("target");local before=#pressed
assert(e("start",16,tx,ty));assert(e("cancel",16,tx,ty));assert(#pressed==before)
-- No offscreen or overlapping native-control rectangles on common landscape sizes.
for _,wh in ipairs({{854,480},{1280,720},{1536,691},{1920,1080}})do
  local w,h=wh[1],wh[2]
  local p={{name="chat",x=0,y=h*0.65,w=w*0.66,h=h*0.35},{name="command",x=w*0.85,y=0,w=w*0.15,h=h*0.60}}
  for _,mode in ipairs({"field","menu"})do
    local l=panel.layout(w,h,p,mode,{move=1,cam=1,btns=1},keys.buttons)
    assert(l.cam and #l.buttons>0)
    local all={}
    if l.move then all[#all+1]=l.move end;if l.cam then all[#all+1]=l.cam end
    for _,b in ipairs(l.buttons)do all[#all+1]=b end
    if mode=="field" then assert(#l.macros==12,"all 20 native macros reachable through two rows") else assert(#l.macros==0) end
    for _,b in ipairs(l.macros)do all[#all+1]=b end
    for i,a in ipairs(all)do
      assert(a.x>=0 and a.y>=0 and a.x+a.w<=w and a.y+a.h<=h)
      for _,r in ipairs(p)do assert(not panel.intersects(a,r))end
      for j=1,i-1 do assert(not panel.intersects(a,all[j]))end
    end
  end
end
-- An overlay opening on a held stick releases movement, and owns subsequent taps.
mode="field";frame()
local sx,sy,sr=centre("move")
assert(e("start",40,sx,sy-sr.h*0.36));frame();assert(held.numpad8)
mobile_regions={{x=sr.x,y=sr.y,w=sr.w,h=sr.h}}
frame();check_clear()
assert(e("end",40,sx,sy))
assert(not e("start",41,sx,sy))
for _,r in pairs(rects)do assert(not panel.intersects(r,mobile_regions[1]))end
mobile_regions=nil;frame()
-- Floating default: neutral on contact, two independently owned screen halves.
cfg.floating_sticks=nil
callbacks.settings_changed();frame()
assert(not rects.tc2_move and not rects.tc2_cam)
local function free_point(right)
  local first,last=right and 640 or 0,right and 1280 or 640
  for y=35,455,20 do
    for x=first+30,last-20,20 do
      local free=true
      for _,p in ipairs(obstacles)do if panel.contains(p,x,y)then free=false end end
      for _,p in pairs(rects)do if panel.contains(p,x,y)then free=false end end
      if free then return x,y end
    end
  end
  error("no free touch point")
end
local lx,ly=free_point(false);local rx,ry=free_point(true)
assert(not e("start",50,40,680))
assert(not e("start",51,lx,ly,true))
assert(e("start",52,lx,ly));assert(e("start",53,rx,ry))
frame();check_clear()
local lcx,lcy,lr=centre("move");local rcx,rcy,rr=centre("cam")
assert(lcx==lx and lcy==ly and rcx==rx and rcy==ry)
assert(lr.w>=720*0.33 and rr.w>=720*0.33)
assert(not e("start",54,lx,ly))
assert(e("move",52,lx,ly-lr.h*0.4));assert(e("move",53,rx+rr.w*0.4,ry))
frame();assert(held.numpad8 and held.right)
-- Even across the midline, the original finger remains assigned to movement.
assert(e("move",52,900,ly));frame();assert(held.numpad6 and held.right)
assert(e("cancel",52,lx,ly));frame();assert(not held.numpad6 and held.right)
assert(not rects.tc2_move and rects.tc2_cam)
assert(e("end",53,rx,ry));frame();check_clear()
assert(not rects.tc2_move and not rects.tc2_cam)
-- A native HUD appearing over the contact releases the owned keys.
assert(e("start",55,lx,ly));assert(e("move",55,lx,ly-100));frame();assert(held.numpad8)
mobile_regions={{x=lx-5,y=ly-5,w=10,h=10}}
frame();check_clear();assert(not rects.tc2_move)
assert(e("end",55,lx,ly));assert(not e("start",56,lx,ly))
mobile_regions=nil;frame()
-- Any shown addon, including VanaFarm, owns its exact live touch region,
-- even when automatically moved without a normal menu being open.
local ax,ay=free_point(true)
addon_regions={{name="mod:vanafarm:vanafarm",shown=true,x=ax-8,y=ay-8,w=16,h=16}}
assert(not e("start",60,ax,ay)) -- before frame/layout refresh
assert(not e("move",60,ax,ay));assert(not e("end",60,ax,ay))
frame()
assert(not e("start",61,ax,ay))
local px,py=free_point(false)
addon_regions[#addon_regions+1]={name="touch:dropdown:0",shown=true,x=px-5,y=py-5,w=10,h=10}
assert(not e("start",62,px,py))
frame();check_clear()
addon_regions={};frame()
assert(e("start",63,ax,ay));frame()
assert(rects.tc2_cam and rects.tc2_cam.top==false)
addon_regions={{name="mod:vanafarm:vanafarm",shown=true,x=ax-8,y=ay-8,w=16,h=16}}
frame();check_clear();assert(not rects.tc2_cam)
assert(e("end",63,ax,ay));assert(not e("start",64,ax,ay))
addon_regions={};frame()
-- Native menu navigation remains fixed, not a full-screen floating capture.
mode="menu";frame();assert(not rects.tc2_move and rects.tc2_cam)
mode="typing";frame();check_clear();assert(next(rects)==nil)
callbacks.logout();check_clear();assert(next(rects)==nil)
print("Touch Controls 2.3.1: fixed and floating layout, native macros, target keys, multitouch, menu repeat, chat and cancellation passed")
