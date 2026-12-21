-- Proc kinds from the bundled skillchain tracker; elements from sc.lua.
-- Only confirmed procs, never predicted combinations.
local M={}
local PROC_CHAIN={13,14,9,12,10,11,2,3,7,5,1,4,6,8,15,16}
local ELEMENTS={
 [1]={6},[2]={7},[3]={0},[4]={3},[5]={5},[6]={2},[7]={1},[8]={4},
 [9]={7,3},[10]={5,1},[11]={6,0},[12]={2,4},
 [13]={6,0,2,4},[14]={7,3,5,1},[15]={6,0,2,4},[16]={7,3,5,1},
}
local SAN={["katon:san"]=0,["hyoton:san"]=1,["huton:san"]=2,["doton:san"]=3,["raiton:san"]=4,["suiton:san"]=5}
function M.san_element(name)
  return SAN[(name or ""):lower():gsub("%s","")]
end
function M.confirmed(results)
  for _,r in ipairs(results or {}) do
    local c=r.miss==0 and r.proc and PROC_CHAIN[r.proc.kind]
    if c then return c end
  end
end
-- Return any compatible ready San before waiting for a preferred spell.
-- If none is ready, report whether a recast could finish inside the window.
function M.choose(chain,left,spells,usable,recasts)
  if left<=0 then return nil,"expired" end
  recasts=recasts or {}
  local soon,compatible
  for _,el in ipairs(ELEMENTS[chain] or {}) do
    for _,s in ipairs(spells or {}) do
      if s.element==el then
        compatible=true
        local cd=math.max(0,tonumber(recasts[s.id]) or 0)
        if s.cast+0.65<left then
          if cd==0 and usable(s.id) then return s,"ready" end
          if cd>0 and cd+s.cast+0.65<left and (not soon or cd<soon) then soon=cd end
        end
      end
    end
  end
  if soon then return nil,"cooldown",soon end
  return nil,compatible and "unavailable" or "no matching San"
end
-- Revalidate the chosen San just before issuing the ordinary game command.
-- Use the localized resource name in the command, and the English name
-- (already used in choose()) for determining the skillchain element.
function M.prepare(a,p,ready,record,en,recast,usable,now)
  if not p or p.status~=1 then return nil,"combat state changed" end
  if p.target~=a.target or (p.main_target and p.main_target~=a.target) then
    return nil,"target changed"
  end
  if not ready then return nil,"action pending" end
  if not record or record.id~=a.id or not record.name then return nil,"invalid spell" end
  local el=M.san_element(en)
  local matches=false
  for _,e in ipairs(ELEMENTS[a.chain] or {}) do if e==el then matches=true end end
  if not matches then return nil,"wrong burst element" end
  if now+(record.cast_time or 0)+0.65>=a.until_at then return nil,"burst expired" end
  if (tonumber(recast) or 0)>0 then return nil,"recast changed" end
  if not usable then return nil,"spell unavailable" end
  local name=record.name
  if type(name)~="string" or name=="" or name:find('[%"%;%c<>]') then
    return nil,"invalid spell name"
  end
  return '/ma "'..name..'" <t>'
end
return M
