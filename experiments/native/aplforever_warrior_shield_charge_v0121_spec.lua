-- Breadth 46: isolate stock Shield Block charge-state omission, not mitigation.
local loop=require("Game.harness.loop")
local fake=require("Game.State.helpers.fake_api")
local protection=require("Forever.helpers.protection_gate")
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local current=read("roles/Warrior/Current/APL_Warrior_Protection_Tank_v1.0_PendingInGame.txt")
local candidate=read("roles/Warrior/Candidates/APL_Warrior_Protection_v1.1_Draft.txt")
-- Pinned WoWSims core/constants.go: SpellBatchWindow = 10 ms.
-- This adapter only models aura lifetime, not additional block chance or damage.
local BATCH=0.010
local function trial(profile,seed,lane,adapter)
 local C=protection.content(60)
 local stockWorld=C.WORLD
 local originalResolve=C.resolve
 local auraId, generation, pending=2565,0,nil
 local v={applied=0,spends=0,depleted=0,batchExtra=0,expiry=0,refresh=0,cancelled=0,
  blocks=0,raw=0,follow=0,post=0,samples=0,falseUp=0,falseDown=0,stockOne=0,stockBlockNoSpend=0}
 local depletionAt={}
 if adapter then
  C.resolve=function(key,H,e)
   local p=originalResolve(key,H,e)
   if key=="shield_block" then
    assert.is_function(p.effect)
    p.effect=function(W,actor)
     -- Released selfAura effect has no other behaviour; preserve resolved press cost/CD.
     generation=generation+1
     if pending then v.cancelled=v.cancelled+1;pending=nil end
     if actor.auras[auraId] then v.refresh=v.refresh+1 end
     W.applyAura(actor,auraId,7,2,2)
     assert.are.equal(2,actor.auras[auraId].stacks)
     v.applied=v.applied+1
    end
   end
   return p
  end
 end
 C.WORLD=setmetatable({distance=4,attackers=lane.attackers,mobPeriod=1.8,
  mobDamage={2,3},mobHealth=1e9,power=lane.rage,targetLevel=60,
  script=function(W,e)
   if stockWorld.script then stockWorld.script(W,e) end
   -- Separate diagnostic context only; both arms have identical nonzero rates.
   -- Released entities.lua defaults to block=0. This 25% stress rate is NOT
   -- a claim of actual Shield Block chance, gear, mitigation or damage.
   if lane.blockStress then
    assert.are.equal(0,e.avoid.block)
    e.avoid.block=0.25
   end
   local previous=e.took
   e.took=function(world,src,act,...)
    local a=e.auras[auraId]
    local before=a and a.stacks or 0
    local expiry=a and a.expires or 0
    if previous then previous(world,src,act,...) end
    if act=="BLOCK" then v.blocks=v.blocks+1 end
    if not adapter then
     if before>0 and act=="BLOCK" then
      local after=e.auras[auraId]
      if after and after.stacks==before then v.stockBlockNoSpend=v.stockBlockNoSpend+1 end
     end
     return
    end
    if not a or expiry<=world.t or (act~="BLOCK" and act~="BLOCKED") then return end
    assert.are.equal(a,e.auras[auraId],"unmodelled original consumption hook")
    if pending and pending.a==a and pending.g==generation then
     v.batchExtra=v.batchExtra+1;return
    end
    v.spends=v.spends+1
    if before>1 then
     a.stacks=before-1
     world.emit({kind="aura",dst=e,aura=auraId,stacks=a.stacks,expires=a.expires,duration=a.duration})
     assert.are.equal(expiry,a.expires)
    else
     local token={a=a,g=generation}
     pending=token
     -- Last charge remains active until the batch end; recast/expiry invalidates token.
     world.at(world.t+BATCH,function()
      if pending~=token then return end
      pending=nil
      if e.auras[auraId]==a and generation==token.g and a.expires>world.t then
       e.auras[auraId]=nil
       v.depleted=v.depleted+1
       depletionAt[world.t]=(depletionAt[world.t] or 0)+1
       world.emit({kind="aura",dst=e,aura=auraId,stacks=0,expires=0,duration=0})
      end
     end)
    end
   end
  end},{__index=stockWorld})
 local saved=fake.new
 fake.new=function(...)
  local api,ctl=saved(...);ctl.role="DAMAGER"
  api.UnitThreatSituation=function(unit) if unit=="player" then return 3 end end
  return api,ctl
 end
 local ok,L=pcall(loop.new,C);fake.new=saved;assert.is_true(ok,tostring(L))
 local H=L.us
 local aura=assert(H.Hekili.Class.auras.shield_block)
 assert.are.same({2565,7,2},{aura.id,aura.duration,aura.max_stack})
 assert.is_true(aura.consumedBy.BLOCK);assert.is_true(aura.consumedBy.BLOCKED)
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 assert.is_true(H.Hekili.State:IsKnown("shield_block"));assert.is_true(H.Hekili.State:IsKnown("revenge"))
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Warrior_Protection","APLForever-W46-"..profile,
   profile=="current" and current or candidate,C.PACK)
  assert.is_table(lists.default);assert.is_table(lists.survival)
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 H.ctl.inGroup=true;H.ctl.groupMembers=2
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false
 t.interrupts.value=false;t.movement.value=false
 local installed,seen=false,false
 local rr=loop.run(L,seed,{duration=85,on=function(w,_,time)
  if time>loop.PULL+1 and not w.us.stopped then
   local a=w.us.auras[auraId]
   local truth=a~=nil and a.expires>w.W.t
   local belief=H.ns.VirtualState.Aura("player",auraId,H.ctl.now)~=nil
   v.samples=v.samples+1
   if belief and not truth then v.falseUp=v.falseUp+1 end
   if truth and not belief then v.falseDown=v.falseDown+1 end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if not ok then
     v.raw=v.raw+1;print("W46_REFUSAL",profile,seed,lane.name,adapter,w.W.t,key,why,(e.castUntil or 0)-w.W.t)
    else
     v.follow=v.follow+1
     if key=="shield_block" then seen=true elseif seen then v.post=v.post+1 end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-lane.rage)<1e-6)
 assert.is_true(v.samples>3)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 assert.are.equal(raw,v.raw)
 local shieldID=H.ns.VirtualState.KnownID(H.Hekili.Class.abilities.shield_block.id)
 local lastCast,paid,casts=nil,0,0
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us and ev.spell==shieldID then
   casts=casts+1;assert.is_true((ev.cost or 0)>0);paid=paid+ev.cost
   if lastCast then assert.is_true(ev.t-lastCast>=4.95,"premature Shield Block recast") end
   lastCast=ev.t
  end
  if ev.kind=="aura" and ev.dst==rr.us and ev.aura==auraId then
   if not adapter and ev.stacks==1 then v.stockOne=v.stockOne+1 end
   if ev.stacks==0 then
    if (depletionAt[ev.t] or 0)>0 then depletionAt[ev.t]=depletionAt[ev.t]-1
    else v.expiry=v.expiry+1 end
   end
  end
 end
 for _,n in pairs(depletionAt) do assert.are.equal(0,n,"missing batch-end removal event") end
 if adapter then assert.are.equal(casts,v.applied,"actual two-stack cast application") end
 local c=rr.pressedBy or {}
 local major=(c.blood_fury or 0)+(c.berserking or 0)+(c.eureka or 0)+(c.elunes_light or 0)+(c.use_items or 0)
 print("W46_RESULT",profile,seed,lane.name,adapter,casts,paid,v.applied,v.spends,v.depleted,v.expiry,
  v.refresh,v.cancelled,v.batchExtra,v.blocks,v.stockOne,v.stockBlockNoSpend,v.samples,v.falseUp,v.falseDown,
  v.follow,v.post,c.revenge or 0,v.raw,rr.us.power,major)
 if profile~="shipped" then
  assert.are.equal(0,v.raw,"real refused press; diagnose before changing assertions")
  assert.are.equal(0,major);assert.is_true(v.follow>=4,"no first plus three accepted actions")
  if casts>0 then assert.is_true(v.post>=3,"no three post-shield accepted actions") end
 end
 if profile=="current" then assert.are.equal(0,casts,"historical native defensive gate") end
 if profile=="candidate" and lane.rage==100 then assert.is_true(casts>0,"no funded Shield Block opportunity") end
 return v
end
describe("Warrior Shield Block two-charge batch lifetime versus released world",function()
 local totals={stock={applied=0,spent=0,depleted=0,expiry=0,stockOne=0,stockBlockNoSpend=0,blocks=0},
  stress={applied=0,spent=0,depleted=0,expiry=0,stockOne=0,stockBlockNoSpend=0,blocks=0}}
 for _,stress in ipairs({false,true}) do
  for _,seed in ipairs({30417,30437,30461}) do
   for _,lane in ipairs({{name="one-full",attackers=1,rage=100},{name="three-full",attackers=3,rage=100},{name="three-zero",attackers=3,rage=0}}) do
    lane.blockStress=stress
    lane.name=lane.name..(stress and "-stress" or "-stock")
    it(("seed %d %s"):format(seed,lane.name),function()
     for _,profile in ipairs({"shipped","current","candidate"}) do
      local a=trial(profile,seed,lane,false)
      local b=trial(profile,seed,lane,true)
      if not stress then
       assert.are.equal(0,a.blocks+b.blocks,"released zero-block control changed")
      end
      if profile=="candidate" then
       local t=totals[stress and "stress" or "stock"]
       t.applied=t.applied+b.applied;t.spent=t.spent+b.spends
       t.depleted=t.depleted+b.depleted;t.expiry=t.expiry+b.expiry
       t.stockOne=t.stockOne+a.stockOne;t.stockBlockNoSpend=t.stockBlockNoSpend+a.stockBlockNoSpend
       t.blocks=t.blocks+a.blocks+b.blocks
      end
     end
    end)
   end
  end
 end
 it("released zero-block control confirms missing charge opportunity",function()
  local t=totals.stock
  print("W46_STOCK_COVERAGE",t.applied,t.spent,t.depleted,t.expiry,t.stockOne,t.stockBlockNoSpend,t.blocks)
  assert.is_true(t.applied>0 and t.stockOne>0)
  assert.are.equal(0,t.spent+t.depleted+t.stockBlockNoSpend+t.blocks)
  assert.is_true(t.expiry>0)
 end)
 it("controlled rate exercises natural RNG blocks, spend, depletion and expiry",function()
  local t=totals.stress
  print("W46_STRESS_COVERAGE",t.applied,t.spent,t.depleted,t.expiry,t.stockOne,t.stockBlockNoSpend,t.blocks)
  assert.is_true(t.applied>0 and t.stockOne>0,"no paired cast/application opportunity")
  assert.is_true(t.spent>0 and t.stockBlockNoSpend>0,"no natural incoming block spend opportunity")
  assert.is_true(t.depleted>0 and t.expiry>0,"no separate early depletion and natural expiry; blocked")
 end)
end)
