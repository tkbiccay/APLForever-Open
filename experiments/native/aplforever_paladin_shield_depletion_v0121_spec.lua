-- v0.12.1 actual Holy Shield depletion vs expiry, no damage calibration.
-- Preserve full protected v1.0 and existing unselected v1.1.
local loop=require("Game.harness.loop")
local fake=require("Game.State.helpers.fake_api")
local stock=assert(require("Forever.helpers.paladin_world").Protection)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(p)
 local f=assert(io.open(root.."/"..p,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local current=read("roles/Paladin/Current/APL_Paladin_Protection_Tank_v1.0_Draft.txt")
local candidate=read("roles/Paladin/Candidates/APL_Paladin_Protection_v1.1_Draft.txt")
local function trial(profile,seed,attackers,pct)
 local initial=stock.WORLD.max*pct
 local v={blocks=0,spends=0,depleted=0,expired=0,applied=0,raw=0,post=0,follow=0,
  samples=0,truthUp=0,beliefUp=0,falseUp=0,falseDown=0,hitSamples=0}
 local auraId
 local depletionAt={}
 local C=setmetatable({WORLD=setmetatable({distance=4,attackers=attackers,mobPeriod=1.8,
  mobHealth=1e9,power=initial,targetLevel=60,
  script=function(W,e)
   stock.WORLD.script(W,e)
   local previous=assert(e.took)
   e.took=function(world,src,act,...)
    local a=e.auras[auraId]
    local before=a and a.stacks or 0
    local expiry=a and a.expires or 0
    previous(world,src,act,...)
    local after=e.auras[auraId]
    local n=after and after.stacks or 0
    v.hitSamples=v.hitSamples+1
    if act=="BLOCK" then v.blocks=v.blocks+1 end
    if before>0 and act=="BLOCK" then
     assert.are.equal(before-1,n,"released block did not spend exactly one charge")
     v.spends=v.spends+1
     if n==0 then
      v.depleted=v.depleted+1
      assert.is_true(world.t<expiry,"depletion not before expiry")
      depletionAt[world.t]=(depletionAt[world.t] or 0)+1
     else assert.are.equal(expiry,after.expires,"charge spending refreshed duration") end
    else assert.are.equal(before,n,"non-block consumed shield") end
   end
  end},{__index=stock.WORLD})},{__index=stock})
 local saved=fake.new
 fake.new=function(...)
  local api,ctl=saved(...);ctl.role="DAMAGER"
  api.UnitThreatSituation=function(unit) if unit=="player" then return 3 end end
  return api,ctl
 end
 local ok,L=pcall(loop.new,C);fake.new=saved
 assert.is_true(ok,tostring(L))
 local H=L.us
 auraId=assert(H.Hekili.Class.auras.holy_shield.id)
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Paladin_Protection","APLForever-Protection-depletion-"..profile,
    profile=="current" and current or candidate,C.PACK)
  assert.is_table(lists.precombat);assert.is_table(lists.default)
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 H.ctl.inGroup=true;H.ctl.groupMembers=2
 assert.are.equal("DAMAGER",H.ctl.role)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local installed,shieldSeen=false,false
 local rr=loop.run(L,seed,{duration=68,on=function(w,_,time)
  if time>loop.PULL+1 and not w.us.stopped then
   local a=w.us.auras[auraId]
   local truth=a~=nil and a.expires>w.W.t
   local believed=H.ns.VirtualState.Aura("player",auraId,H.ctl.now)~=nil
   v.samples=v.samples+1
   if truth then v.truthUp=v.truthUp+1 end
   if believed then v.beliefUp=v.beliefUp+1 end
   if believed and not truth then v.falseUp=v.falseUp+1 end
   if truth and not believed then v.falseDown=v.falseDown+1 end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if not ok then
     v.raw=v.raw+1;print("PAL_DEPLETION_REFUSAL",profile,seed,attackers,pct,w.W.t,key,why,(e.castUntil or 0)-w.W.t)
    elseif not e.stopped then
     v.follow=v.follow+1
     if key=="holy_shield" then shieldSeen=true elseif shieldSeen then v.post=v.post+1 end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(initial-rr.us.power0)<1e-6)
 assert.is_true(v.samples>3);assert.is_true(v.hitSamples>=3)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 assert.are.equal(raw,v.raw,"raw trace incomplete")
 local zeros=0
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="aura" and ev.dst==rr.us and ev.aura==auraId then
   if ev.stacks==4 then v.applied=v.applied+1
   elseif ev.stacks==0 then
    zeros=zeros+1
    if (depletionAt[ev.t] or 0)>0 then depletionAt[ev.t]=depletionAt[ev.t]-1
    else v.expired=v.expired+1 end
   end
  end
 end
 for _,n in pairs(depletionAt) do assert.are.equal(0,n,"missing depletion aura removal") end
 assert.are.equal(zeros,v.depleted+v.expired)
 local c=rr.pressedBy or {};v.shield=c.holy_shield or 0;v.endMana=rr.us.power
 v.major=(c.eureka or 0)+(c.blood_fury or 0)+(c.berserking or 0)+(c.use_items or 0)
 print("PAL_DEPLETION_RESULT",profile,seed,attackers,pct,v.shield,v.applied,v.blocks,v.spends,
  v.depleted,v.expired,v.samples,v.truthUp,v.beliefUp,v.falseUp,v.falseDown,v.follow,v.post,v.raw,v.endMana,v.major)
 if profile~="shipped" then
  assert.are.equal(0,v.raw,"raw refused action; diagnose before classifying")
  assert.are.equal(0,v.major);assert.is_true(v.follow>=4)
 end
 if profile=="current" then assert.are.equal(0,v.shield,"historical OFF gate changed") end
 if profile=="candidate" and pct==1 then
  assert.is_true(v.shield>=1);assert.is_true(v.applied>=1);assert.is_true(v.post>=3)
 end
 return v
end
describe("Holy Shield actual depletion and expiry under matched attacker pressure",function()
 local depleted,expired=0,0
 for _,seed in ipairs({30417,30437,30461}) do
  for _,attackers in ipairs({1,3}) do
   for _,pct in ipairs({1,0.25}) do
    it(("seed %d attackers %d Mana %.2f"):format(seed,attackers,pct),function()
     local shipped=trial("shipped",seed,attackers,pct)
     local old=trial("current",seed,attackers,pct)
     local new=trial("candidate",seed,attackers,pct)
     depleted=depleted+new.depleted;expired=expired+new.expired
     print("PAL_DEPLETION_MATCH",seed,attackers,pct,shipped.depleted,old.depleted,new.depleted,
      shipped.expired,old.expired,new.expired,old.follow,new.follow,old.endMana,new.endMana)
    end)
   end
  end
 end
 it("natural early depletion and expiry both exercised",function()
  assert.is_true(depleted>0,"no actual early depletion; blocked")
  assert.is_true(expired>0,"no distinct expiry; blocked")
 end)
end)
