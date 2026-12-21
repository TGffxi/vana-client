local W=require("src.weapon")
local p={status=1,tp=1000,target=77,main_target=77}
local a={id=44,target=77}
local r={kind=3,sub=0,name="Blade: Shun"}
assert(W.prepare(a,p,true,r,true)=='/weaponskill "Blade: Shun" <t>')
p.tp=999; assert(not W.prepare(a,p,true,r,true)); p.tp=1000
p.target=78; assert(not W.prepare(a,p,true,r,true)); p.target=77
p.main_target=78; assert(not W.prepare(a,p,true,r,true)); p.main_target=77
assert(not W.prepare(a,p,false,r,true))
assert(not W.prepare(a,p,true,r,false))
assert(not W.prepare(a,p,true,{kind=1,name="Fake"},true))
assert(not W.command('bad"; /logout'))
assert(W.command("Blade: Hi")=='/weaponskill "Blade: Hi" <t>')
print("VanaFarm checked WS text command regression passed")
