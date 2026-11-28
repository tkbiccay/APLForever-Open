-- COSMOS-FIRE-USABLE-LADDER-v1. Passive resource ladder trace and source-defined usable-gain delay control.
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
local function trial(profile,seed,pct,major,usableDelay)
 local initial=F.WORLD.max*pct/100
 local obs={}
 for k,v in pairs(F.OBSERVE) do obs[k]=v end
 obs.usableDelay=usableDelay
 local C=setmetatable({OBSERVE=obs,WORLD=setmetatable({power=initial,distance=25,targetLevel=-1,mobHealth=1e9},{__index=F.WORLD})},{__index=F})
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
 local function ledger(label,world,time,key,pre)
  local I=H.ns.VirtualStateInternal
  local R=I.res
  local r=assert(R.slotOf[0])
  local sid=H.ns.VirtualState.KnownID(H.Hekili.Class.abilities.scorch.id)
  local u=H.ctl.usable[sid]
  local tracked={}
  for a=1,I.ab.n do
   if I.ab.slot[a]==r and I.ab.qid[a]==sid then tracked[#tracked+1]=a end
  end
  local band=H.ns.VirtualState.Power(0,H.ctl.now)
  local regen=H.ns.VirtualState.Regen(0,H.ctl.now)
  local function field(name)
   local a=R[name]
   local v=type(a)=="table" and a[r]
   return v==nil and "unset" or tostring(v)
  end
  print("FIRE_LADDER",label,profile,seed,usableDelay,time,key or "none",pre,
   band.lo,band.est,band.hi,regen.lo,regen.est,regen.hi,I.clock,H.ctl.now,
   sid or "unknown",#tracked,u and tostring(u[1]) or "unset",u and tostring(u[2]) or "unset",
   field("lo0"),field("est0"),field("hi0"),field("over"),field("assume"),field("capT"),field("capB"),
   field("sinceShort"),field("sinceShortEst"),field("sinceYes"),field("sinceSnap"),
   field("ownT"),field("ownV"),field("fsrUntil"),field("snapT"),field("readable"))
 end
 local rr=loop.run(L,seed,{duration=90,on=function(w,steps,time)
  if time>=80 and time<=90 then
   ledger("post_poll",w,time,steps[1].q.name[1],w.preTruth)
   local st=steps[1]
   local band=H.ns.VirtualState.Power(0,st.base+time)
   local q=st.q
   local sid=H.ns.VirtualState.KnownID(H.Hekili.Class.abilities.scorch.id)
   local u=H.ctl.usable[sid]
   print("FIRE_OBS_POLL",profile,seed,usableDelay,time,w.preTruth,w.us.power,band and band.lo or "unknown",band and band.est or "unknown",band and band.hi or "unknown",q.name[1] or "none",q.time[1] or "none",q.cost[1] or "none",u and tostring(u[1]) or "unset",u and tostring(u[2]) or "unset",w.us.castUntil or 0,w.us.gcdUntil or 0)
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local rec=H.Hekili.Engine.Output.Primary.recs[1]
   local floor=rec and rec.actionName==key and rec.floors and rec.floors.mana
   local cost=p.cost or 0
   if e==w.us and w.W.t>=80 and w.W.t<=90 then
    ledger("pre_press",w,w.W.t,key,pre)
   end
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
 for _,ev in ipairs(rr.W.truth) do
  if ev.src==rr.us and ev.t>=80 and ev.t<=90 and (ev.kind=="gain" or ev.kind=="cost" or ev.kind=="cast" or ev.kind=="spell") then
   print("FIRE_OBS_EVENT",profile,seed,usableDelay,ev.t,ev.kind,ev.spell or 0,ev.cost or 0,ev.rage or 0,ev.pt or "unknown",ev.act or "none")
  end
 end
 print("FIRE_OBS_WORLD",profile,seed,usableDelay,v.accepted,v.actual,v.actualScorch,v.raw,v.short,v.scorchShort,v.maxOver,v.combustion,v.mana)
 return v
end
describe("COSMOS-FIRE-USABLE-LADDER-v1",function()
 for _,seed in ipairs({30417,50311}) do
  it("paired usability gain delay seed "..seed,function()
   for _,profile in ipairs({"shipped","current","candidate"}) do
    local a=trial(profile,seed,100,true,0.1)
    local b=trial(profile,seed,100,true,0)
    print("FIRE_LADDER_MATCH",profile,seed,a.actual,b.actual,a.raw,b.raw,a.short,b.short,a.scorchShort,b.scorchShort,a.maxOver,b.maxOver)
    assert.is_true(a.actual>=4 and b.actual>=4)
    if profile=="candidate" then
     assert.are.equal(0,a.raw);assert.are.equal(0,b.raw)
     assert.are.equal(0,a.short);assert.are.equal(0,b.short)
    end
    if profile=="current" and seed==30417 then
     assert.are.equal(1,a.scorchShort,"default observer regression must reproduce")
    end
   end
  end)
 end
end)
