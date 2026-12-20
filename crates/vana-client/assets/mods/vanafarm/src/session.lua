-- Pure session state. The origin belongs to a session, never to a target or a movement update.
local M = {}
local function valid(p)
  return p and type(p.x) == "number" and type(p.z) == "number"
    and math.abs(p.x) < math.huge and math.abs(p.z) < math.huge
end
local function d2(a,b) return (a.x-b.x)^2+(a.z-b.z)^2 end
local function inside(s,p)
  return valid(p) and d2(s.origin,p) <= s.radius^2
end
M.inside = inside

function M.start(p,radius,ws,now)
  if not p or not valid(p.pos) or not p.zone or p.zone == 0 or p.status ~= 0
    or not p.id or not p.hp or p.hp <= 0 or not ws or ws <= 0
    or type(radius) ~= "number" or radius < 5 or radius > 80 then
    return nil, "Start requires an idle, living character and a weapon skill."
  end
  return { origin = {x=p.pos.x,z=p.pos.z}, zone=p.zone, player=p.id, job=p.main_job,
    radius=radius, ws=ws, target=nil, state="Searching", started=now,
    due=now, moving=false, progress_at=now, active=true }
end

function M.stop(s,why)
  if not s or not s.active then return end
  s.active=false
  s.state=why or "Stopped"
  if s.moving then s.moving=false; return {kind="stop"} end
end

local function eligible(s,e,me,selected)
  return e and e.kind=="mob" and e.targetable and not e.hidden and e.master==0
    and not e.trust and not e.pet and (e.hpp or 0)>0 and e.status~=2 and e.status~=3
    and inside(s,e.pos) and (e.claim==0 or (selected and e.claim==me.id))
end

local function pick(s,entities,me)
  local best,dist
  for _,e in ipairs(entities or {}) do
    if eligible(s,e,me,false) then
      local d=d2(me.pos,e.pos)
      if not best or d<dist or (d==dist and e.id<best.id) then best,dist=e,d end
    end
  end
  return best
end

local function move(s,p,goal,now,label,within)
  s.state=label
  if not s.moving then
    s.moving=true
    s.last_pos={x=p.pos.x,z=p.pos.z}
    s.progress_at=now
    s.due=now
  elseif d2(s.last_pos,p.pos)>=0.25 then
    s.progress_at=now
    s.last_pos={x=p.pos.x,z=p.pos.z}
  elseif now-s.progress_at>=6 then
    return M.stop(s,"Stopped: movement blocked")
  end
  if now<s.due then return end
  s.due=now+0.8
  return {kind="run",x=goal.x,z=goal.z,within=within}
end

local function halt(s)
  if s.moving then s.moving=false; return {kind="stop"} end
end

function M.tick(s,p,entities,ready,now,blocked)
  if not s or not s.active then return end
  if not p or not valid(p.pos) or p.id~=s.player or p.zone~=s.zone or p.main_job~=s.job
    or not p.hp or p.hp<=0 or (p.status~=0 and p.status~=1) then
    return M.stop(s,"Stopped: character or zone changed")
  end
  if not inside(s,p.pos) then return M.stop(s,"Stopped: outside radius") end
  if blocked then
    s.state="Paused: game busy"
    return halt(s)
  end

  local target
  if s.target then
    for _,e in ipairs(entities or {}) do if e.id==s.target then target=e; break end end
  end
  if p.status==1 then
    s.engage_at=nil
    if not s.target or (p.main_target or p.target)~=s.target then
      return M.stop(s,"Stopped: different combat target")
    end
    local h=halt(s)
    if h then return h end
    if not eligible(s,target,p,true) then
      s.state="Waiting for combat to end"
      s.lost_at=s.lost_at or now
      if now-s.lost_at>5 then return M.stop(s,"Stopped: target unavailable") end
      return
    end
    s.lost_at=nil
    s.state="Fighting"
    if ready and (p.tp or 0)>=1000 and now>=s.due and (target.distance or math.huge)<=4 then
      s.due=now+3
      return {kind="ws",id=s.ws,target=s.target}
    end
    return
  end

  s.lost_at=nil
  if not eligible(s,target,p,true) then
    s.target=nil
    s.engage_at=nil
    target=pick(s,entities,p)
    if target then s.target=target.id end
  end
  if s.engage_at and now-s.engage_at>=8 then
    return M.stop(s,"Stopped: engage not confirmed")
  end
  if not target then
    s.target=nil
    if d2(s.origin,p.pos)>1 then return move(s,p,s.origin,now,"Returning to start",0.8) end
    s.state="Waiting for monsters"
    return halt(s)
  end
  if (target.distance or math.sqrt(d2(p.pos,target.pos)))>3 then
    return move(s,p,target.pos,now,"Approaching",2.5)
  end
  local h=halt(s)
  if h then return h end
  s.state="Engaging"
  if ready and now>=s.due then
    s.engage_at=s.engage_at or now
    s.due=now+2.5
    return {kind="attack",target=target.id}
  end
end

return M
