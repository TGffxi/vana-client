-- Opt-in UI. Uses the same checked actions as the client menus; no packet hooks.
local session=require("src.session")
local navigation=require("src.navigation")
local burst=require("src.burst")
local weapon=require("src.weapon")
local san_spells={}
local function refresh_san()
  san_spells={}
  for _,id in ipairs(game.spells() or {}) do
    local r=res.spell(id)
    local en=res.name("spell",id,"en") or (r and r.name)
    if r and en then
      local element=burst.san_element(en)
      if element~=nil then san_spells[#san_spells+1]={id=id,name=en,element=element,cast=r.cast_time or 0} end
    end
  end
end
local function choose_burst(chain,left)
  if settings.get("burst_san")==false then return nil,"disabled" end
  local recasts=(game.recasts() or {}).spells or {}
  return burst.choose(chain,left,san_spells,function(id)
    return game.usable("spell",id)
  end,recasts)
end
local function plan(s,from,goal,within)
  return navigation.plan(s,from,goal,within,{floor=game.floor,raycast=game.raycast})
end
local WIN="vanafarm"
local radii={5,10,15,20,25,30,40,50,60,80}
local radius_at=6
local skills,selected={},nil
local current
local status="Inactive"
local function say(t) chat.add("VanaFarm: "..t) end

local function refresh_skills()
  skills={}
  for _,id in ipairs(game.abilities() or {}) do
    local r=res.ability(id)
    if id>0 and id<0x200 and r and r.name and r.name~="" and r.kind==3 and (r.sub or 0)==0 then
      skills[#skills+1]={id=id,name=r.name}
    end
  end
  table.sort(skills,function(a,b) return a.name<b.name end)
end

local function redraw()
  local names={"Select weapon skill"}
  local at=1
  for i,v in ipairs(skills) do names[i+1]=v.name; if v.id==selected then at=i+1 end end
  local rs={}
  for i,r in ipairs(radii) do rs[i]=r.." yalms" end
  ui.window(WIN,{title="VanaFarm",width=300,hud=true,elements={
    {type="dropdown",id="radius",label="Radius",items=rs,at=radius_at},
    {type="dropdown",id="ws",label="Weapon skill",items=names,at=at},
    {type="text",id="tp",text="Weapon skill: 1000 TP"},
    {type="text",id="status",text=status},
    {type="text",id="origin",text="Start point: --"},
    {type="buttons",id="control",items={"Start","Stop"}},
  }})
  if current and current.active then
    ui.update(WIN,"origin",{text=("Start: %.1f / %.1f | %d y"):format(current.origin.x,current.origin.z,current.radius)})
  end
end

local function show_status()
  if ui.is_open(WIN) then
    ui.update(WIN,"status",{text=status})
    local me=game.player()
    ui.update(WIN,"tp",{text=("TP: %d / 1000"):format(me and me.tp or 0)})
    local text="Start point: --"
    if current then text=("Start: %.1f / %.1f | %d y"):format(current.origin.x,current.origin.z,current.radius) end
    ui.update(WIN,"origin",{text=text})
  end
end

local function dispatch(a)
  if not a then return true end
  local ok,err=pcall(function()
    if a.kind=="ws" then
      local line,why=weapon.prepare(a,game.player(),game.action_ready(),res.ability(a.id),game.usable("ability",a.id))
      if not line then
        current.ws_tries=math.max(0,(current.ws_tries or 1)-1)
        current.ws_due=clock()+0.5
        status="WS deferred: "..why
        return
      end
      -- Use the same typed-command path as a player's manual weapon skill.
      -- No redundant target switch, native ability wrapper or simultaneous turn.
      commands.run(line)
      status="WS submitted: "..line
    elseif a.kind=="mb" then
      local record=res.spell(a.id)
      local en=res.name("spell",a.id,"en") or (record and record.name)
      local recasts=(game.recasts() or {}).spells or {}
      local usable=game.usable("spell",a.id)
      local line,why=burst.prepare(a,game.player(),game.action_ready(),record,en,recasts[a.id],usable,clock())
      if not line then
        -- A recast/readiness change can still leave time for an alternative San.
        if (why=="recast changed" or why=="action pending") and clock()<a.until_at then
          current.burst={target=a.target,chain=a.chain,not_before=a.not_before,until_at=a.until_at}
        end
        status="MB deferred: "..why
        return
      end
      commands.run(line)
      status="MB submitted: "..line
    else
      if a.heading then actions.turn(a.heading) end
      if a.kind=="run" then actions.run_to(a.x,a.z,a.within)
      elseif a.kind=="stop" then actions.stop()
      elseif a.kind=="attack" then actions.attack(a.target) end
    end
  end)
  if not ok then
    if current then current.active=false; current.moving=false end
    pcall(actions.stop)
    status="Stopped: action unavailable"
    say(status.." ("..tostring(err)..")")
  end
  return ok
end

local function stop(why)
  if current and current.active then dispatch(session.stop(current,why or "Stopped")) end
  status=why or "Stopped"
  show_status()
end

local function start()
  if current and current.active then return end
  refresh_skills()
  refresh_san()
  local found=false
  for _,v in ipairs(skills) do if v.id==selected then found=true; break end end
  if not found then status="Select a usable weapon skill"; redraw(); show_status(); return end
  local p=game.player()
  local i=game.info()
  if not i or i.event or i.mog_house or game.event() or i.autorun or i.follow then
    status="Stop movement / leave event first"; show_status(); return
  end
  local next_session,err=session.start(p,radii[radius_at],selected,clock())
  if not next_session then status=err; show_status(); return end
  -- Explicit manual start each session. No automatic start on loading, login or zone change.
  current=next_session
  -- Start was a deliberate click in this HUD. Return keyboard focus to the
  -- field without closing the visible status panel or ignoring other menus.
  ui.close(WIN); ui.show(WIN)
  status=current.state
  show_status()
end

ui.on(WIN,function(_,e)
  if e.kind=="close" then stop("Stopped: window closed"); return end
  if e.kind=="set" and e.id=="radius" and radii[e.index] then
    if not current or not current.active then radius_at=e.index end
    ui.update(WIN,"radius",{at=radius_at})
  elseif e.kind=="set" and e.id=="ws" then
    if not current or not current.active then selected=skills[e.index-1] and skills[e.index-1].id or nil end
    local at=1
    for i,v in ipairs(skills) do if v.id==selected then at=i+1 end end
    ui.update(WIN,"ws",{at=at})
  elseif e.kind=="press" and e.id=="control" then
    if e.index==1 then start() elseif e.index==2 then stop("Stopped") end
  end
end)

commands.register("vanafarm",function(arg)
  if arg=="stop" then stop("Stopped"); return end
  if not ui.is_open(WIN) then refresh_skills(); redraw(); ui.show(WIN) end
end)

timer.every(0.25,function()
  if not current or not current.active then return end
  local p=game.player()
  local i=game.info()
  if not i or not ui.is_open(WIN) then stop("Stopped: session unavailable"); return end
  local blocked=not not (i.event or i.chat_open or game.event()
    or (i.menu_open and not (p and p.status==1 and i.combat_root_only)))
  local function ws_ready(id)
    return game.usable("ability",id)
  end
  local ok,a=pcall(session.tick,current,p,game.entities({kinds={"mob"}}),game.action_ready(),clock(),blocked,plan,ws_ready,choose_burst)
  if not ok then
    stop("Stopped: navigation or session error")
    say(tostring(a))
    return
  end
  status=current.state
  dispatch(a)
  show_status()
end)
events.on("action",function(a)
  if current and current.active then session.note_action(current,a,clock()) end
end)
events.on("zone_change",function() stop("Stopped: zone changed") end)
events.on("logout",function() stop("Stopped: logout") end)
events.on("unload",function() stop("Stopped: unloaded") end)
events.on("job_change",function()
  stop("Stopped: job changed")
  if ui.is_open(WIN) then refresh_skills(); redraw() end
end)
events.on("event_start",function() stop("Stopped: event") end)
