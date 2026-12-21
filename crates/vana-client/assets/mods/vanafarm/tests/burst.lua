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
