-- COSMOS-FIRE-MANA-FLOOR-v1. Same released source and exact APLs; isolated scratch lower-bound contradiction control.
local loop=require("Game.harness.loop")
local F=assert(require("Forever.helpers.mage_world").Fire)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local apl={
 current=read("roles/Mage/Current/APL_Mage_Fire_v1.0_Draft.txt"),
 candidate=read("roles/Mage/Candidates/APL_Mage_Fire_v1.1_Draft.txt"),
}
local n
apl.exact,n=apl.candidate:gsub("action%.scorch%.cost%+20","action.scorch.cost")
assert.are.equal(2,n,"both Scorch guards, no other changes")
local function trial(profile,seed,pct,major)
 local initial=F.WORLD.max*pct/100
 local C=setmetatable({WORLD=setmetatable({power=initial,distance=25,targetLevel=-1,mobHealth=1e9},{__index=F.WORLD})},{__index=F})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Mage_Fire","APLForever-Fire-Cost-"..profile,apl[profile],C.PACK)
  for _,k in ipairs({"precombat","default","mana_recovery","major_cooldowns","aoe","final_fallback"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true));assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=major;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local v={raw=0,short=0,scorchShort=0,accepted=0,scorch=0,maxOver=0,firstPaid=nil}
 local installed=false
 local rr=loop.run(L,seed,{duration=pct==100 and 90 or 105,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local rec=H.Hekili.Engine.Output.Primary.recs[1]
   local floor=rec and rec.actionName==key and rec.floors and rec.floors.mana
   local cost=p.cost or 0
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if type(floor)=="number" and p.pt==0 then v.maxOver=math.max(v.maxOver,floor-pre) end
    if cost>pre+1e-6 then
     v.short=v.short+1;if key=="scorch" then v.scorchShort=v.scorchShort+1 end
     print("FIRE_PRE_SHORT",profile,seed,pct,major,w.W.t,key,pre,cost,floor or "unknown",rec and rec.delay or "unknown",ok,why or "none")
    end
    if ok then
     v.accepted=v.accepted+1
     if key=="scorch" then v.scorch=v.scorch+1 end
     if cost>0 and not v.firstPaid then v.firstPaid=w.W.t;print("FIRE_FIRST_PAID",profile,seed,pct,major,w.W.t,key,pre,cost) end
    else
     v.raw=v.raw+1
     if v.raw<=10 then print("FIRE_REFUSED",profile,seed,pct,major,w.W.t,key,why,pre,cost,floor or "unknown") end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-initial)<1e-6)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 assert.are.equal(raw,v.raw,"driver/wrapper refusal conservation")
 local keys={};for key,ids in pairs(C.IDS) do for _,id in ipairs(ids) do keys[id]=key end end
 local offense={scorch=true,fire_blast=true,fireball=true,frostfire_bolt=true,pyroblast=true,arcane_blast=true,arcane_missiles=true,blizzard=true,frostbolt=true}
 v.actual=0;v.actualScorch=0
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL then
   local key=keys[ev.spell]
   if offense[key] then v.actual=v.actual+1 end
   if key=="scorch" then v.actualScorch=v.actualScorch+1 end
  end
 end
 v.combustion=(rr.pressedBy or {}).combustion or 0;v.mana=rr.us.power
 print("FIRE_COST_WORLD",profile,seed,pct,major,v.accepted,v.actual,v.actualScorch,v.raw,v.short,v.scorchShort,v.maxOver,v.combustion,v.mana)
 return v
end
local mode=assert(os.getenv("APLFOREVER_FLOOR_MODE"))
assert.is_true(mode=="stock" or mode=="scratch")
describe("COSMOS-FIRE-MANA-FLOOR-v1 "..mode,function()
 for _,seed in ipairs({30417,60411,60421}) do
  for _,pct in ipairs({100,0}) do
   it("seed "..seed.." initial "..pct,function()
    local major=pct==100
    local g={}
    for _,profile in ipairs({"shipped","current","candidate"}) do
     g[profile]=trial(profile,seed,pct,major)
     local x=g[profile]
     print("FIRE_FLOOR_ARM",mode,profile,seed,pct,major,x.actual,x.actualScorch,x.raw,x.short,x.scorchShort,x.combustion,x.mana)
    end
    for _,profile in ipairs({"current","candidate"}) do
     local x=g[profile]
     assert.is_true(x.actual>=4,"rotation progression lost")
     if not major then assert.are.equal(0,x.combustion) end
     if major then assert.is_true(x.combustion>=1,"positive cooldown control") end
     if mode=="scratch" or profile=="candidate" then
      assert.are.equal(0,x.raw,"strict raw safety")
      assert.are.equal(0,x.short,"actual pre-press safety")
     end
    end
    if mode=="stock" and seed==30417 and pct==100 then assert.are.equal(1,g.current.scorchShort,"preserve exact baseline") end
   end)
  end
 end
end)
