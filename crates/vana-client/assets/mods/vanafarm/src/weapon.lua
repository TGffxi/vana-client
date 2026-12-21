-- Independent use of the normal text-command interface. No packet access.
local M={}
function M.command(name)
  if type(name)~="string" or name=="" or name:find('[%"%;%c<>]') then
    return nil,"invalid weapon skill name"
  end
  return '/weaponskill "'..name..'" <t>'
end
-- Check the actual target again just before dispatch. The game command uses
-- <t>, as a manually typed WS does, rather than a numeric target argument.
function M.prepare(a,p,ready,record,usable)
  if not p or p.status~=1 or (p.tp or 0)<1000 then return nil,"TP or combat state changed" end
  if p.target~=a.target or (p.main_target and p.main_target~=a.target) then
    return nil,"target changed"
  end
  if not ready then return nil,"action pending" end
  if not record or record.kind~=3 or (record.sub or 0)~=0 then return nil,"invalid weapon skill" end
  if not usable then return nil,"weapon skill unavailable" end
  return M.command(record.name)
end
return M
