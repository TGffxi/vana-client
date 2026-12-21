-- Pure session state. The origin belongs to a session, never to a target or a movement update.
local M = {}
local burst=require("src.burst")
local MB_DELAY=4.0

-- Record only confirmed action results from our own character on the current mob.
function M.note_action(s,a,now)
  if not s or not s.active or not a or a.actor~=s.player or a.category~=3 or not s.target then return end
  for _,t in ipairs(a.targets or {}) do
    if t.id==s.target then
      if a.param==s.ws then
        s.ws_tries=0
        s.ws_due=math.max(s.ws_due or now,now+2.5)
      end
      local chain=burst.confirmed(t.results)
      if chain and not (s.last_burst_target==t.id and s.last_burst_chain==chain
        and now-(s.last_burst_at or -math.huge)<0.5) then
        s.last_burst_at,s.last_burst_target,s.last_burst_chain=now,t.id,chain
        s.burst={target=t.id,chain=chain,not_before=now+MB_DELAY,until_at=now+8.5}
      end
      return
    end
  end
end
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
    due=now, moving=false, progress_at=now, active=true, ws_due=now, turn_due=now }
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

local function move(s,p,goal,now,label,within,plan)
  s.state=label
  if not s.moving then
    s.moving=true
    s.last_pos={x=p.pos.x,z=p.pos.z}
    s.progress_at=now
    s.move_started=now
    s.due=now
  elseif now-s.move_started>=45 then
    return M.stop(s,"Stopped: approach timeout")
  elseif d2(s.last_pos,p.pos)>=0.25 then
    s.progress_at=now
    s.last_pos={x=p.pos.x,z=p.pos.z}
  elseif now-s.progress_at>=6 then
    return M.stop(s,"Stopped: movement blocked")
  end
  if now<s.due then return end
  s.due=now+0.8
  local next_step=plan and plan(s,p.pos,goal,within) or (not plan and {x=goal.x,z=goal.z,within=within})
  if not next_step then return M.stop(s,"Stopped: no safe local route") end
  if next_step.detour then s.state=label.." (detour)" end
  return {kind="run",x=next_step.x,z=next_step.z,within=next_step.within}
end

local function halt(s)
  if s.moving then s.moving=false; return {kind="stop"} end
end

local function heading(p,target)
  if d2(p.pos,target.pos)<0.0625 then return nil end
  return math.atan(-(target.pos.z-p.pos.z),target.pos.x-p.pos.x)%(2*math.pi)
end
local function needs_turn(p,h)
  return h and type(p.heading)=="number" and math.abs((h-p.heading+math.pi)%(2*math.pi)-math.pi)>0.4
end
local function find(entities,id)
  if id then for _,e in ipairs(entities or {}) do if e.id==id then return e end end end
end

function M.tick(s,p,entities,ready,now,blocked,plan,ws_ready,choose_burst)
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

  local target=find(entities,s.target)
  if p.status==1 then
    s.engage_at=nil
    local actual=p.main_target or p.target
    if not s.target then return M.stop(s,"Stopped: different combat target") end
    if actual~=s.target then
      -- Only accept the game's replacement after the old target is gone/dead, and
      -- only a valid in-area target already claimed by us or attacking us.
      local next_target=find(entities,actual)
      local old_dead=not target or (target.hpp or 0)<=0 or target.status==2 or target.status==3
      if old_dead and eligible(s,next_target,p,true)
        and (next_target.claim==p.id or next_target.target_id==p.id) then
        target=next_target
        s.target=actual
        s.burst=nil
        s.lost_at=nil
        s.ws_tries=0
        s.last_ws_tp=nil
      elseif old_dead and (not actual or actual==0) then
        s.state="Waiting for combat to end"
        s.lost_at=s.lost_at or now
        if now-s.lost_at>5 then return M.stop(s,"Stopped: target unavailable") end
        return halt(s)
      else
        return M.stop(s,"Stopped: different combat target")
      end
    end
    if not eligible(s,target,p,true) then
      if target and valid(target.pos) and not inside(s,target.pos) then
        return M.stop(s,"Stopped: target left radius")
      end
      s.state="Waiting for combat to end"
      s.lost_at=s.lost_at or now
      if now-s.lost_at>5 then return M.stop(s,"Stopped: target unavailable") end
      return halt(s)
    end
    s.lost_at=nil
    local distance=target.distance or math.sqrt(d2(p.pos,target.pos))
    if not ready then
      s.state=("Waiting for action | TP %d"):format(p.tp or 0)
      return halt(s)
    end
    if distance>3.5 then
      return move(s,p,target.pos,now,"Following combat target",2.5,plan)
    end
    local h=halt(s)
    if h then return h end
    local tp=p.tp or 0
    s.state=("Fighting | TP %d"):format(tp)
    if tp<1000 or (s.last_ws_tp and tp<s.last_ws_tp) then
      s.ws_tries=0
      s.last_ws_tp=nil
    end
    local face=heading(p,target)
    -- Prefer a single confirmed self-closed magic burst to a new weapon skill.
    -- No cast if the target has changed, the burst is expired, or no usable San
    -- spell can finish before the conservative deadline.
    local b=s.burst
    if b then
      if b.target~=s.target or now>=b.until_at then
        s.burst=nil
      elseif now<(b.not_before or 0) then
        -- The server confirms a chain before its visible animation ends.
        -- Reserve this window; don't fire another WS during the delay.
        s.state=("Magic Burst in %.1fs"):format(b.not_before-now)
        if needs_turn(p,face) and now>=s.turn_due then
          s.turn_due=now+0.25
          return {kind="turn",heading=face}
        end
        return
      elseif choose_burst then
        local sp,reason,wait=choose_burst(b.chain,b.until_at-now)
        if sp then
          if needs_turn(p,face) then
            s.turn_due=now+0.25
            s.state="Preparing Magic Burst: facing target"
            return {kind="turn",heading=face}
          end
          s.burst=nil
          s.state="Magic Burst: "..sp.name
          return {kind="mb",id=sp.id,target=s.target,chain=b.chain,not_before=b.not_before,until_at=b.until_at}
        elseif reason=="cooldown" and wait then
          -- A compatible spell can still finish inside the confirmed burst window.
          -- Re-evaluate every tick, including all alternative elements.
          s.state=("Magic Burst: recast %.1fs"):format(wait)
          return
        elseif reason then
          s.burst=nil
          s.state="Magic Burst: "..reason
        end
      end
    end
    if tp>=1000 and now>=s.ws_due and distance<=4 then
      -- Finish facing first, then submit on a later tick, as a normal
      -- player action. Do not count positioning as a weapon-skill attempt.
      if needs_turn(p,face) then
        s.ws_due=now+0.25
        s.turn_due=now+0.8
        s.state="Preparing weapon skill: facing target"
        return {kind="turn",heading=face}
      end
      if ws_ready then
        local usable,why=ws_ready(s.ws)
        if not usable then
          s.state="WS unavailable"..(why and (" (message "..tostring(why)..")") or "")
          s.ws_due=now+0.5
          return
        end
      end
      if (s.ws_tries or 0)>=3 then return M.stop(s,"Stopped: weapon skill not confirmed") end
      s.ws_tries=(s.ws_tries or 0)+1
      s.last_ws_tp=tp
      s.ws_due=now+3
      s.state=("Weapon skill requested | TP %d"):format(tp)
      return {kind="ws",id=s.ws,target=s.target}
    end
    if needs_turn(p,face) and now>=s.turn_due then
      s.turn_due=now+0.8
      return {kind="turn",heading=face}
    end
    return
  end

  s.lost_at=nil
  s.ws_tries=0
  s.last_ws_tp=nil
  s.burst=nil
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
    if d2(s.origin,p.pos)>1 then return move(s,p,s.origin,now,"Returning to start",0.8,plan) end
    s.state="Waiting for monsters"
    return halt(s)
  end
  if (target.distance or math.sqrt(d2(p.pos,target.pos)))>3 then
    return move(s,p,target.pos,now,"Approaching",2.5,plan)
  end
  local h=halt(s)
  if h then return h end
  s.state="Engaging"
  if ready and now>=s.due then
    s.engage_at=s.engage_at or now
    s.due=now+2.5
    return {kind="attack",target=target.id,heading=heading(p,target)}
  end
end

return M
