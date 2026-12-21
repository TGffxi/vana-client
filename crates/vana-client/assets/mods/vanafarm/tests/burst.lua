local b=require("src.burst")
local names={"Katon: San","Hyoton: San","Huton: San","Doton: San","Raiton: San","Suiton: San"}
local spells={}
for i,n in ipairs(names) do
  assert(b.san_element(n)==i-1)
  spells[i]={id=i,element=i-1,name=n,cast=1.5}
end
assert(b.san_element("Katon: Ni")==nil)
assert(b.confirmed({{miss=0,proc={kind=1}}})==13)
assert(b.confirmed({{miss=0,proc={kind=2}}})==14)
assert(not b.confirmed({{miss=1,proc={kind=1}}}))
assert(not b.confirmed({{miss=0}}))
local all=function()return true end
assert(b.choose(11,5,spells,all).name=="Katon: San")
assert(b.choose(10,5,spells,all).name=="Suiton: San")
assert(b.choose(12,5,spells,all).name=="Huton: San")
assert(b.choose(13,5,spells,function(id)return id==5 end).name=="Raiton: San")
assert(b.choose(14,5,spells,function(id)return id==2 end).name=="Hyoton: San")
assert(not b.choose(11,1,spells,all))
assert(not b.choose(1,5,spells,all))
print("VanaFarm San burst checks passed")

-- Recast-aware fallback across consecutive chains. Never wait for the preferred
-- San if another valid element is ready now.
local cd={[1]=30}
assert(b.choose(13,5,spells,all,cd).name=="Huton: San")
cd[3]=30
assert(b.choose(13,5,spells,all,cd).name=="Raiton: San")
cd[5]=30
local none,why=b.choose(13,5,spells,all,cd)
assert(not none and why=="unavailable")
cd={[6]=25,[2]=0}
assert(b.choose(10,5,spells,all,cd).name=="Hyoton: San")
cd={[6]=2,[2]=30}
local sp,reason,wait=b.choose(10,5,spells,all,cd)
assert(not sp and reason=="cooldown" and wait==2)
assert(b.choose(10,5,spells,all,{}).name=="Suiton: San")
assert(not b.choose(11,5,spells,all,{[1]=30})) -- no second San for Fusion
print("Consecutive skillchain recast fallback checks passed")

-- Test the final command, not only the selected spell.
local a={id=1,target=77,chain=13,until_at=10}
local p={status=1,target=77,main_target=77}
local r={id=1,name="Katon: San",cast_time=1.5}
assert(b.prepare(a,p,true,r,"Katon: San",0,true,5)=='/ma "Katon: San" <t>')
assert(not b.prepare(a,p,true,r,"Katon: San",3,true,5))
assert(not b.prepare(a,p,true,r,"Katon: San",0,true,9))
assert(not b.prepare(a,p,false,r,"Katon: San",0,true,5))
assert(not b.prepare(a,p,true,r,"Katon: San",0,false,5))
assert(not b.prepare(a,p,true,r,"Hyoton: San",0,true,5))
assert(not b.prepare(a,p,true,r,"Katon: Ni",0,true,5))
p.target=78; assert(not b.prepare(a,p,true,r,"Katon: San",0,true,5)); p.target=77
p.main_target=78; assert(not b.prepare(a,p,true,r,"Katon: San",0,true,5)); p.main_target=77
r.name="Localized Katon"; assert(b.prepare(a,p,true,r,"Katon: San",0,true,5)=='/ma "Localized Katon" <t>')
print("VanaFarm checked magic burst text command passed")
