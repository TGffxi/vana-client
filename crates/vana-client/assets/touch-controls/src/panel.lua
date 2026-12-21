-- Pure layout in window pixels: no input regions over the chat or native panels.
local M = {}
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
function M.intersects(a,b)
  return a.x < b.x+b.w and b.x < a.x+a.w and a.y < b.y+b.h and b.y < a.y+a.h
end
function M.contains(r,x,y)
  return r and x>=r.x and x<r.x+r.w and y>=r.y and y<r.y+r.h
end
function M.blocked(rects,x,y)
  for _,r in ipairs(rects) do if M.contains(r,x,y) then return true end end
  return false
end
local function fit(W,H,w,h,px,py,occupied,margin)
  if w>W-2*margin or h>H-2*margin then return nil end
  local maxx,maxy=W-margin-w,H-margin-h
  local xs={clamp(px,margin,maxx),margin,maxx}
  local ys={clamp(py,margin,maxy),margin,maxy}
  for _,r in ipairs(occupied) do
    xs[#xs+1]=clamp(r.x-w-margin,margin,maxx)
    xs[#xs+1]=clamp(r.x+r.w+margin,margin,maxx)
    ys[#ys+1]=clamp(r.y-h-margin,margin,maxy)
    ys[#ys+1]=clamp(r.y+r.h+margin,margin,maxy)
  end
  local best,cost
  for _,x in ipairs(xs) do
    for _,y in ipairs(ys) do
      local a={x=math.floor(x),y=math.floor(y),w=w,h=h}
      local d=(x-px)^2+(y-py)^2
      if not cost or d<cost then
        local ok=true
        for _,b in ipairs(occupied) do
          if M.intersects(a,b) then ok=false;break end
        end
        if ok then best,cost=a,d end
      end
    end
  end
  if best then occupied[#occupied+1]=best end
  return best
end
function M.layout(W,H,protected,mode,scales,buttons)
  local out={buttons={},macros={}}
  if mode=="typing" or W<240 or H<180 then return out end
  local occupied={}
  for _,r in ipairs(protected) do occupied[#occupied+1]=r end
  local chat_y=H
  for _,r in ipairs(protected) do
    if r.name=="chat" then chat_y=math.min(chat_y,r.y) end
  end
  local m=math.max(6,math.floor(H*0.015))
  local gap=math.max(5,math.floor(H*0.010))
  local function stick(zone,prefer_right)
    local side=math.floor(clamp(H*0.23*(scales[zone] or 1),H*0.15,H*0.34))
    for _,f in ipairs({1,0.82,0.68}) do
      local s=math.floor(side*f)
      local r=fit(W,H,s,s,prefer_right and W-s-m or m,H-s-m,occupied,m)
      if r then r.cx=r.x+r.w/2;r.cy=r.y+r.h/2;r.r=r.w/2;return r end
    end
  end
  -- In menus, preserve the essential action buttons before placing navigation.
  local function tray()
    local shown=buttons
    local size=clamp(H*0.115*(scales.btns or 1),H*0.075,H*0.17)
    for _,f in ipairs({1,0.82,0.68}) do
      local bh=math.floor(size*f)
      local bw=math.floor(bh*1.25)
      for _,cols in ipairs({2,1}) do
        local rows=math.ceil(#shown/cols)
        local w,h=cols*bw+(cols-1)*gap,rows*bh+(rows-1)*gap
        local r=fit(W,H,w,h,W*0.78-w/2,H*0.38-h/2,occupied,m)
        if r then
          for i,b in ipairs(shown) do
            local x=r.x+((i-1)%cols)*(bw+gap)
            local y=r.y+math.floor((i-1)/cols)*(bh+gap)
            local full=cols==2 and i==#shown and i%2==1
            out.buttons[#out.buttons+1]={id=b.id,label=b.label,key=b.key,x=x,y=y,w=full and w or bw,h=bh}
          end
          return
        end
      end
    end
    -- Very crowded UI: place individual buttons, prioritising Back and OK.
    local order={"cancel","accept","menu","target","next"}
    local h=math.floor(H*0.075)
    local w=math.floor(h*1.4)
    for _,id in ipairs(order) do
      for _,b in ipairs(shown) do
        if b.id==id then
          local r=fit(W,H,w,h,W-w-m,H*0.55,occupied,m)
          if r then r.id=b.id;r.key=b.key;r.label=b.label;out.buttons[#out.buttons+1]=r end
        end
      end
    end
  end
  local function macros()
    if scales.macros==false then return end
    -- Prefer a single row above the full-height chat. On compact displays use two rows.
    local size=clamp(H*0.071*(scales.macro_scale or 1),H*0.053,H*0.11)
    for _,f in ipairs({1,0.86,0.72}) do
      local h=math.floor(size*f)
      local w=math.floor(h*1.04)
      local modw=math.floor(w*1.55)
      for _,split in ipairs({false,true}) do
        local width=split and math.max(2*modw+gap,5*w+4*gap) or 2*modw+10*w+11*gap
        local height=split and 3*h+2*gap or h
        local r=fit(W,H,width,height,(W-width)/2,chat_y-height-m,occupied,m)
        if r then
          for i=1,2 do
            local x=split and r.x+(width-2*modw-gap)/2+(i-1)*(modw+gap) or r.x+(i-1)*(modw+gap)
            out.macros[#out.macros+1]={id=i==1 and "ctrl" or "alt",label=i==1 and "STRG" or "ALT",
              row=i==1 and "ctrl" or "alt",x=math.floor(x),y=r.y,w=modw,h=h}
          end
          for i=1,10 do
            local x=split and r.x+(width-5*w-4*gap)/2+((i-1)%5)*(w+gap) or r.x+2*(modw+gap)+(i-1)*(w+gap)
            local y=split and r.y+(1+math.floor((i-1)/5))*(h+gap) or r.y
            out.macros[#out.macros+1]={id="macro"..i,label=tostring(i),slot=i,x=math.floor(x),y=y,w=w,h=h}
          end
          return
        end
      end
    end
  end
  if mode=="menu" then
    tray()
    out.cam=stick("cam",true)
  else
    if not scales.floating then
      out.move=stick("move",false)
      out.cam=stick("cam",true)
    end
    tray()
    macros()
  end
  return out
end
-- A field stick is anchored at the initial touch, even near a screen edge.
-- The visual circle may clip at the edge; its vector origin must never move.
function M.floating_stick(W,H,zone,x,y,scale)
  if W<240 or H<180 or x<0 or y<0 or x>=W or y>=H then return nil end
  if (x<W/2 and zone~="move") or (x>=W/2 and zone~="cam") then return nil end
  local side=math.floor(clamp(H*0.34*(scale or 1),H*0.20,math.min(H*0.48,W*0.48)))
  local r=side/2
  return {x=x-r,y=y-r,w=side,h=side,cx=x,cy=y,r=r}
end
function M.stick_hit(r,x,y)
  return r and (x-r.cx)^2+(y-r.cy)^2<=r.r*r.r
end
function M.vector(r,x,y)
  local dx,dy=(x-r.cx)/r.r,(y-r.cy)/r.r
  local mag=math.sqrt(dx*dx+dy*dy)
  if mag>1 then dx,dy=dx/mag,dy/mag end
  return dx,dy
end
return M
