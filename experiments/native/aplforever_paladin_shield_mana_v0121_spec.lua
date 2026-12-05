-- #28 Shield Specialization resource sensitivity, paired rank-2 stock vs source-backed gain adapter.
-- Test-only gear and talent observations; no upstream/APL edits, no calibrated mitigation or TPS.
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
local function trial(profile,seed,attackers,pct,returns,baseBlock)
 baseBlock=baseBlock or 0
 local initial=stock.WORLD.max*pct
 local v={blocks=0,spends=0,depleted=0,expired=0,applied=0,raw=0,post=0,follow=0,
  samples=0,truthUp=0,beliefUp=0,falseUp=0,falseDown=0,hitSamples=0}
 local auraId
 local depletionAt={}
 v.blockGains=0;v.strikeGains=0;v.blockMana=0;v.strikeMana=0;v.landedStrikes=0;v.avoidedStrikes=0;v.lastBlock=-math.huge;v.unshieldedBlocks=0;v.unshieldedGains=0;v.short=0;v.trace={};v.minMana=math.huge
 local function restore(W,e,kind)
  local before=e.power
  local amount=0.04*e.powerMax
  W.gain(e,amount)
  local actual=e.power-before
  assert.is_true(math.abs(actual-math.min(amount,e.powerMax-before))<1e-6,"Mana return cap")
  v[kind.."Gains"]=v[kind.."Gains"]+1
  v[kind.."Mana"]=v[kind.."Mana"]+actual
 end
 local C=setmetatable({WORLD=setmetatable({distance=4,attackers=attackers,mobPeriod=1.8,
  mobHealth=1e9,power=initial,targetLevel=60,
  script=function(W,e)
   stock.WORLD.script(W,e)
   -- Explicit sensitivity input, not a calibrated character block chance.
   -- All profiles receive identical base avoidance; stock Holy Shield still adds 0.30.
   assert.are.equal(0,e.avoid.block,"unexpected released base block")
   e.avoid.block=baseBlock
   local previous=assert(e.took)
   e.took=function(world,src,act,...)
    local a=e.auras[auraId]
    local before=a and a.stacks or 0
    local expiry=a and a.expires or 0
    previous(world,src,act,...)
    local after=e.auras[auraId]
    local n=after and after.stacks or 0
    v.hitSamples=v.hitSamples+1
    if act=="BLOCK" then
     v.blocks=v.blocks+1
     if before==0 then v.unshieldedBlocks=v.unshieldedBlocks+1 end
     if returns and world.t-v.lastBlock>=3 then
      restore(world,e,"block");v.lastBlock=world.t
      if before==0 then v.unshieldedGains=v.unshieldedGains+1 end
     end
    end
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
 function C.character()
  local ch=stock.character()
  local talents={};for id,rank in pairs(ch.talents) do talents[id]=rank end
  talents[20150]=2;ch.talents=talents
  return ch
 end
 function C.resolve(key,H,e)
  local p=stock.resolve(key,H,e)
  if key=="holy_strike" then
   local effect=assert(p.effect)
   p.effect=function(W,actor,...)
    local original=W.hit;local landed
    W.hit=function(src,dst,...)
     local result=original(src,dst,...)
     if src==actor and dst==actor.target and landed==nil then landed=result.act=="WOUND" end
     return result
    end
    effect(W,actor,...);W.hit=original
    assert.is_not_nil(landed,"Holy Strike outcome missing")
    if landed then
     v.landedStrikes=v.landedStrikes+1
     if returns then restore(W,actor,"strike") end
    else v.avoidedStrikes=v.avoidedStrikes+1 end
   end
  end
  return p
 end
 local saved=fake.new
 fake.new=function(...)
  local api,ctl=saved(...);ctl.role="DAMAGER"
  -- Synthetic item identity only; real client equip-location/type metadata, no asserted gear stats.
  ctl.inventory[17]=900001;ctl.items[900001]={"Test-only shield","INVTYPE_SHIELD",4,6}
  api.UnitThreatSituation=function(unit) if unit=="player" then return 3 end end
  return api,ctl
 end
 local ok,L=pcall(loop.new,C);fake.new=saved
 assert.is_true(ok,tostring(L))
 local H=L.us
 for _,instance in ipairs({H,L.oracle}) do
  assert.are.equal(2,instance.Hekili.State.talent.shield_specialization.rank,"rank-2 sentinel")
  assert.is_true(instance.Hekili.State.talent.shieldsworn.enabled,"Shieldsworn sentinel")
  assert.is_true(instance.Hekili.State.equipped.shield,"shield gear sentinel")
 end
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
   local before=e.power
   local band=H.ns.VirtualState.Power(0,H.ctl.now)
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL and not e.stopped then
    v.trace[#v.trace+1]={w.W.t,key,before,p.cost,ok,why,e.power}
    if (p.cost or 0)>before+1e-6 then
     v.short=v.short+1
     print("PAL_MANA_SHORT",profile,seed,attackers,pct,tostring(returns),w.W.t,key,before,p.cost,band and band.lo,band and band.hi,band and band.est,tostring(ok))
    end
    v.minMana=math.min(v.minMana,before,e.power)
   end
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
 local actual={};local ids={}
 for k,spellids in pairs(stock.IDS) do for _,id in ipairs(spellids) do ids[id]=k end end
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL and ids[ev.spell] then
   local k=ids[ev.spell];actual[k]=(actual[k] or 0)+1
  end
 end
 v.actual=actual
 assert.are.equal(v.landedStrikes+v.avoidedStrikes,actual.holy_strike or 0,"Holy Strike outcome reconciliation")
 assert.is_true(v.blockGains<=v.blocks)
 if returns then assert.are.equal(v.landedStrikes,v.strikeGains)
 else assert.are.equal(0,v.blockGains+v.strikeGains) end
 print("PAL_MANA_RESULT",profile,seed,attackers,pct,tostring(returns),v.shield,v.applied,v.blocks,v.spends,v.depleted,v.expired,v.blockGains,v.blockMana,v.landedStrikes,v.avoidedStrikes,v.strikeGains,v.strikeMana,v.follow,v.post,v.raw,v.short,v.minMana,v.endMana,actual.holy_strike or 0,actual.holy_shock or 0,actual.consecration or 0,v.falseDown,v.falseUp)
 if profile~="shipped" then assert.are.equal(0,v.major) end
 -- All raw/short counts retained. Product assertions run AFTER all six worlds.
 -- The intentionally missing-return arm is an inconsistent-truth fault injection,
 -- not a faithful build or a passing APL validation.
 if profile=="current" then assert.are.equal(0,v.shield,"Defensives OFF gate") end
 assert.are.equal(v.blocks,v.spends+v.unshieldedBlocks,"all actual blocks attributed to shield or no shield")
 assert.is_true(v.unshieldedGains<=v.unshieldedBlocks)
 print("PAL_BASE_BLOCK",profile,seed,attackers,pct,baseBlock,tostring(returns),v.unshieldedBlocks,v.unshieldedGains,v.blockGains,v.shield,v.follow,v.actual.holy_strike or 0,v.actual.holy_shock or 0,v.actual.consecration or 0,v.endMana,v.raw,v.short)
 return v
end
describe("#28 rank-two Shield Specialization Mana sensitivity",function()
 for _,seed in ipairs({30417,30437,30461}) do
  for _,attackers in ipairs({1,3}) do
   for _,pct in ipairs({1,0.25}) do
    it("seed "..seed.." attackers "..attackers.." mana "..pct,function()
     local plain,adapted={},{}
     for _,profile in ipairs({"shipped","current","candidate"}) do
      plain[profile]=trial(profile,seed,attackers,pct,false)
      adapted[profile]=trial(profile,seed,attackers,pct,true)
     end
     local o,n=plain.candidate,adapted.candidate
     local c=adapted.current
     print("PAL_MANA_MATCH",seed,attackers,pct,o.endMana,n.endMana,c.endMana,o.shield,n.shield,o.follow,n.follow,c.follow,o.actual.holy_strike or 0,n.actual.holy_strike or 0,c.actual.holy_strike or 0,n.blockGains,n.strikeGains,n.blockMana,n.strikeMana)
     -- Fault control must actually reproduce a shortage, not silently waive it.
     assert.is_true(plain.current.short>0,"missing-return fault control not reproduced")
     for _,profile in ipairs({"shipped","current","candidate"}) do
      local v=adapted[profile]
      assert.are.equal(0,v.raw,profile.." matched-return raw refusal; no waiver")
      assert.are.equal(0,v.short,profile.." matched-return true Mana short")
      assert.is_true(v.follow>=4,profile.." no combat progression")
     end
     assert.is_true(n.blockGains+n.strikeGains>0,"no actual source-triggered return; case blocked")
    end)
   end
  end
 end
end)

-- One bounded nonzero base-block sensitivity, not a fitted threshold or real gear estimate.
-- Use independent seeds to avoid repeatedly selecting the same favourable outcomes.
describe("#28 nonzero base-block holdout (synthetic 5 percent)",function()
 for _,attackers in ipairs({1,3}) do
  for _,pct in ipairs({1,0.25}) do
   it("base-block 0.05 attackers "..attackers.." mana "..pct,function()
    local observed=0
    for _,seed in ipairs({40111,40123,40127}) do
     local results={}
     for _,profile in ipairs({"shipped","current","candidate"}) do
      results[profile]=trial(profile,seed,attackers,pct,true,0.05)
     end
     for _,profile in ipairs({"shipped","current","candidate"}) do
      local v=results[profile]
      assert.are.equal(0,v.raw,profile.." holdout raw refusal")
      assert.are.equal(0,v.short,profile.." holdout true Mana short")
      assert.is_true(v.follow>=4,profile.." holdout progression")
     end
     local c,n,b=results.current,results.candidate,results.shipped
     observed=observed+c.unshieldedGains
     print("PAL_BASE_MATCH",seed,attackers,pct,c.follow,n.follow,b.follow,c.follow-c.shield,n.follow-n.shield,b.follow-b.shield,c.endMana,n.endMana,b.endMana,c.blockGains,n.blockGains,b.blockGains,c.unshieldedGains,n.unshieldedGains,b.unshieldedGains,c.actual.holy_strike or 0,n.actual.holy_strike or 0,b.actual.holy_strike or 0)
    end
    assert.is_true(observed>0,"no Current unshielded return across independent seeds; sensitivity blocked")
   end)
  end
 end
end)
