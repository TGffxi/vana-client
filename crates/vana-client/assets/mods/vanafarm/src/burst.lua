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
return M
