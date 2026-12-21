-- Modern direct-screen controls, separate finger ownership for sticks, buttons and native UI.
local keys=require("src.keys")
local panel=require("src.panel")
local layout={buttons={},macros={}}
local macro_row="ctrl"
local protected={}
local claims={}
local sticks={move={x=0,y=0},cam={x=0,y=0}}
local last_mode,last_sig,last_w,last_h
local drawn={}
local last_drag=false
local function cfg(k,default) local v=settings.get(k);if v==nil then return default end;return v end
local function active()
  local p=game.player()
  return cfg("on",true) and p and p.name~=""
end
local function context()
  if not active() then return "typing" end
  if input.typing() then return "typing" end
  local open={}
  for _,w in ipairs(ui.native.windows() or {}) do open[w]=true end
  if open.prompt then return "field" end
  if ui.native.menu_open() or open.choice or open.log_active or open.fulllog then return "menu" end
  return "field"
end
local function protected_rects()
  local out={}
  local function add(r,name)
    if r and r.x and r.y and r.w and r.h and r.w>0 and r.h>0 then
      local x,y=math.floor(r.x),math.floor(r.y)
      out[#out+1]={name=name or r.name,x=x,y=y,w=math.ceil(r.x+r.w)-x,h=math.ceil(r.y+r.h)-y}
    end
  end
  -- The complete visible geometry includes addon windows and their lists.
  -- Fall back to the original API if this mod runs on an older client.
  local regions=ui.native.touch_regions and ui.native.touch_regions() or ui.native.panels()
  for _,p in ipairs(regions or {}) do
    if p.shown then add(p) end
  end
  local chat=ui.native.rect("chat")
  if chat and chat.shown then add(chat.room or chat,"chat") end
  -- Mobile UI's HUD overlays are not native panels; avoid taking their fingers.
  -- Missing/disabled older Mobile UI is a normal case.
  if mods and mods.call then
    local ok, regions = pcall(mods.call, "mobile-ui", "touch_regions")
    if ok and type(regions) == "table" then
      for i,r in ipairs(regions) do
        if i > 12 then break end
        if type(r) == "table" and type(r.x) == "number" and type(r.y) == "number"
          and type(r.w) == "number" and type(r.h) == "number" then
          add(r,"mobile-ui")
        end
      end
    end
  end
  return out
end
local function stop()
  keys.clear_all()
  for _,s in pairs(sticks) do s.x,s.y,s.finger,s.rect=0,0,nil,nil end
  -- Keep claimed ids until release, but invalidate their actions on a context switch.
  for _,c in pairs(claims) do c.invalid=true end
end
local function draw_rect(id,s) drawn[id]=true;hud.rect(id,s) end
local function draw_text(id,s) drawn[id]=true;hud.text(id,s) end
local function draw()
  local old=drawn;drawn={}
  local lite=cfg("lite",true)
  local alpha=cfg("opacity",62)*2.55
  local ui_scale=math.max(0.1,hud.screen().ui_scale or 1)
  local bg={22,30,44,math.floor(alpha)}
  local line={167,190,218,math.floor(math.max(70,alpha))}
  for _,zone in ipairs({"move","cam"}) do
    local s=sticks[zone]
    local r=s.rect or layout[zone]
    if r then
      local id="tc2_"..zone
      -- A floating stick belongs to the field, never to the window layer.
      local top=not s.rect
      local spec={x=r.x,y=r.y,w=r.w,h=r.h,round=r.r,colour=lite and line or bg,top=top}
      if lite then spec.line=2 end
      draw_rect(id,spec)
      local kr=r.r*0.26
      local kx=r.cx+s.x*r.r*0.70
      local ky=r.cy+s.y*r.r*0.70
      draw_rect(id.."_knob",{x=kx-kr,y=ky-kr,w=2*kr,h=2*kr,round=kr,colour={208,221,237,190},top=top})
      draw_text(id.."_label",{x=r.cx,y=r.y+r.h*0.13,text=zone=="move" and "MOVE" or (last_mode=="menu" and "NAV" or "CAM"),align="center",size=math.min(0.9,r.w/(120*ui_scale)),colour={235,242,250,240},shadow=true,top=top})
    end
  end
  for _,b in ipairs(layout.buttons) do
    local id="tc2_"..b.id
    draw_rect(id,{x=b.x,y=b.y,w=b.w,h=b.h,round=math.floor(b.h*0.28),colour=bg,top=true})
    draw_text(id.."_label",{x=b.x+b.w/2,y=b.y+b.h*0.28,text=b.label,align="center",size=math.min(1.15,b.h/(39*ui_scale)),colour={242,245,250,255},shadow=true,top=true})
  end
  for _,b in ipairs(layout.macros or {}) do
    local id="tc2_"..b.id
    local selected=b.row==macro_row
    local colour=selected and {32,102,192,220} or bg
    draw_rect(id,{x=b.x,y=b.y,w=b.w,h=b.h,round=math.floor(b.h*0.20),colour=colour,top=true})
    draw_text(id.."_label",{x=b.x+b.w/2,y=b.y+b.h*0.24,text=b.label,align="center",size=math.min(1.05,b.h/(36*ui_scale)),colour={242,245,250,255},shadow=true,top=true})
  end
  for id in pairs(old) do if not drawn[id] then hud.remove(id) end end
end
local function clear_draw()
  for id in pairs(drawn) do hud.remove(id) end
  drawn={}
end
local function signature(w,h,mode,rects,sc)
  local s={w,h,mode,sc.move,sc.cam,sc.btns,tostring(sc.macros),sc.macro_scale,tostring(sc.floating),tostring(cfg("lite",true)),cfg("opacity",62)}
  for _,r in ipairs(rects) do
    s[#s+1]=r.x;s[#s+1]=r.y;s[#s+1]=r.w;s[#s+1]=r.h
  end
  return table.concat(s,":")
end
local function update_layout(mode)
  local screen=hud.screen()
  protected=protected_rects()
  local sc={move=cfg("move_scale",100)/100,cam=cfg("cam_scale",100)/100,btns=cfg("btns_scale",100)/100,
    macros=cfg("show_macros",true),macro_scale=cfg("macro_scale",100)/100,
    floating=cfg("floating_sticks",true)}
  local sig=signature(screen.width,screen.height,mode,protected,sc)
  if last_sig~=sig then
    -- Never move a held control underneath a finger. If a panel moves over it, release instead.
    if next(claims) and last_sig~=nil then
      local overlap=screen.width~=last_w or screen.height~=last_h
      for _,c in pairs(claims) do
        if not c.invalid and c.rect then
          for _,r in ipairs(protected) do
            -- Floating visuals may extend over an already visible panel; only
            -- cancel if the initial contact itself is covered by a new panel.
            if (c.floating and panel.contains(r,c.rect.cx,c.rect.cy))
              or (not c.floating and panel.intersects(c.rect,r)) then overlap=true end
          end
        end
      end
      if not overlap then return end
      stop()
    end
    layout=panel.layout(screen.width,screen.height,protected,mode,sc,keys.buttons)
    last_sig=sig
    last_w,last_h=screen.width,screen.height
    draw()
  end
end
local function start(id,x,y,blocked)
  if blocked or claims[id] or not active() or input.typing() then return false end
  local mode=context()
  if mode~=last_mode then return false end
  -- Recheck live native UI, not just last frame's hit boxes.
  if panel.blocked(protected_rects(),x,y) then return false end
  for _,b in ipairs(layout.buttons) do
    if panel.contains(b,x,y) then claims[id]={kind="button",rect=b,mode=mode};return true end
  end
  for _,b in ipairs(layout.macros or {}) do
    if panel.contains(b,x,y) then
      claims[id]={kind="macro",rect=b,mode=mode,row=macro_row}
      return true
    end
  end
  -- In field mode the initial touch chooses the half, then owns that stick
  -- until release; crossing the centre cannot steal the other thumb.
  -- Do not intercept mouse clicks or native menu interactions.
  if mode=="field" and cfg("floating_sticks",true) then
    if id=="mouse" then return false end
    local screen=hud.screen()
    local z=x<screen.width/2 and "move" or "cam"
    local s=sticks[z]
    if s.finger then return false end
    local r=panel.floating_stick(screen.width,screen.height,z,x,y,cfg(z.."_scale",100)/100)
    if not r then return false end
    s.finger,s.x,s.y,s.rect=id,0,0,r
    claims[id]={kind="stick",zone=z,rect=r,mode=mode,floating=true}
    return true
  end
  for _,z in ipairs({"move","cam"}) do
    local r=layout[z]
    local s=sticks[z]
    if not s.finger and panel.stick_hit(r,x,y) then
      s.finger=id;s.x,s.y=panel.vector(r,x,y)
      claims[id]={kind="stick",zone=z,rect=r,mode=mode}
      return true
    end
  end
  return false
end
local function move(id,x,y)
  local c=claims[id]
  if not c then return false end
  if not c.invalid and c.kind=="stick" then
    local s=sticks[c.zone]
    s.x,s.y=panel.vector(c.rect,x,y)
  end
  return true
end
local function finish(id,x,y,cancelled)
  local c=claims[id]
  if not c then return false end
  claims[id]=nil
  if c.kind=="stick" then
    local s=sticks[c.zone]
    if s.finger==id then
      s.x,s.y,s.finger,s.rect=0,0,nil,nil
      keys.clear(keys[c.zone])
      if c.zone=="cam" then keys.reset_nav() end
    end
  elseif not cancelled and not c.invalid and active() and not input.typing() and context()==c.mode
      and panel.contains(c.rect,x,y) and not panel.blocked(protected_rects(),x,y) then
    if c.kind=="macro" then
      if c.rect.row then
        macro_row=c.rect.row
        draw()
      elseif c.rect.slot then
        -- Capture the selected row when the finger first touches a macro.
        local key=keys.macro_key(c.row,c.rect.slot)
        if key then input.press(key) end
      end
    else
      input.press(c.rect.key)
    end
  end
  return true
end
if input.on_touch then
  input.on_touch(function(e)
    if e.kind=="start" then return start(e.id,e.x,e.y,e.blocked)
    elseif e.kind=="move" then return move(e.id,e.x,e.y)
    elseif e.kind=="end" or e.kind=="cancel" then return finish(e.id,e.x,e.y,e.kind=="cancel") end
    return false
  end)
end
input.on_mouse(function(e)
  if e.kind=="down" and e.button=="left" then return start("mouse",e.x,e.y,e.blocked)
  elseif e.kind=="move" then return move("mouse",e.x,e.y)
  elseif e.kind=="up" and e.button=="left" then return finish("mouse",e.x,e.y,false) end
  return false
end)
events.on("frame",function(dt)
  local mode=context()
  if mode~=last_mode then stop();last_mode=mode;last_sig=nil end
  if mode=="typing" then
    if next(drawn) then clear_draw() end
    layout={buttons={},macros={}};last_sig=nil
    return
  end
  update_layout(mode)
  local dead=cfg("deadzone",18)/100
  if mode=="menu" then
    keys.clear(keys.move)
    keys.navigate(sticks.cam.x,sticks.cam.y,dead,dt)
  else
    keys.reset_nav()
    keys.apply(keys.move,sticks.move.x,sticks.move.y,dead)
    keys.apply(keys.cam,sticks.cam.x,sticks.cam.y,dead)
  end
  local drag=sticks.move.finger~=nil or sticks.cam.finger~=nil
  if drag or last_drag then draw() end
  last_drag=drag
end)
events.on("settings_changed",function() stop();last_sig=nil end)
events.on("login",function() stop();macro_row="ctrl";last_mode=nil;last_sig=nil end)
local function shutdown() stop();claims={};clear_draw();last_mode=nil;last_sig=nil;last_drag=false;layout={buttons={},macros={}} end
events.on("logout",shutdown)
events.on("unload",shutdown)
