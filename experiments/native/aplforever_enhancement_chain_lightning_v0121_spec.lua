-- #193: bounded Enhancement Chain Lightning opportunity; reuse the exact #45 landed-charge adapter.
-- In-memory alternatives only; no APL published. Single-target spell hit and uncalibrated swing effects, not AoE DPS.
-- WoWSims ab0f00e4fc83 Stormstrike: own landed hit applies 12s one charge;
-- only own landed Bolt/Chain/Earth consumes. Stock world omits target aura.
-- The stock world resolves Bolt at cast completion, NOT real travel time.
local loop=require("Game.harness.loop")
local stock=assert(require("Forever.helpers.shaman_world").Enhancement)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local current=read("roles/Shaman/Current/APL_Shaman_Enhancement_v1.0_Draft.txt")
local candidate=read("roles/Shaman/Candidates/APL_Shaman_Enhancement_v1.1_Draft.txt")
local variant,n=candidate:gsub("actions%.aoe=fire_nova", "actions.aoe=chain_lightning,if=action.chain_lightning.known&talent.elemental_alacrity.rank>=3&(!action.stormstrike.known|debuff.stormstrike.up)&min(mainhand_remains,offhand_remains)>action.chain_lightning.cast&mana.pct_lo>=40\nactions.aoe+=/fire_nova")
assert.are.equal(1,n)
local priority,m=variant:gsub("action%.chain_lightning%.cast&mana%.pct_lo>=40","action.chain_lightning.cast&mana.pct_lo>=40&buff.maelstrom_weapon.stack<5")
assert.are.equal(1,m)
local apl={current=current,candidate=candidate,variant=variant,priority=priority}
local relevant={stormstrike=true,earth_shock=true,lightning_bolt=true,chain_lightning=true}
local function trial(profile,seed,case)
 local pct,adapter=case.pct,true
 local initial=stock.WORLD.max*pct
 local v={apply=0,overwrite=0,spent=0,shock=0,bolt=0,chain=0,miss=0,keptOnMiss=0,unboosted=0,
 samples=0,falseUp=0,falseDown=0,raw=0,post=0,offence=0,seen=false,expired=0}
 v.trace={};v.maxEnemies=0;v.chainPress=0;v.chainAt5=0;v.floorBad=0;v.minMana=math.huge;v.short=0
 local auraId
 local C=setmetatable({WORLD=setmetatable({distance=5,power=initial,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
 -- Real registered spell IDs; copy the character talent map, never mutate the upstream source.
 function C.character()
  local ch=stock.character()
  local talents={};for id,rank in pairs(ch.talents) do talents[id]=rank end
  talents[16578]=case.rank;ch.talents=talents
  stock.IDS.chain_lightning={421,930,2860,10605}
  for _,id in ipairs(stock.IDS.chain_lightning) do ch.known[#ch.known+1]=id end
  return ch
 end
 function C.resolve(key,H,e)
  local p=stock.resolve(key,H,e)
  if not relevant[key] then return p end
  local effect=assert(p.effect)
  p.effect=function(W,actor,...)
   local target=assert(actor.target)
   local before=target.auras[auraId]
   local hit,original=W.hit,W.hit
   hit=nil
   W.hit=function(src,dst,...)
    local result=original(src,dst,...)
    if not hit and src==actor and dst==target then hit=result end
    return result
   end
   effect(W,actor,...)
   W.hit=original
   assert.is_table(hit,"no released first hit for "..key)
   local landed=hit.act=="WOUND"
   if key=="stormstrike" then
    if landed and adapter then
     if before then v.overwrite=v.overwrite+1 end
     W.applyAura(target,auraId,12,1,1);v.apply=v.apply+1
     assert.are.equal(1,target.auras[auraId].stacks)
     assert.are.equal(W.t+12,target.auras[auraId].expires)
    elseif not landed then
     v.miss=v.miss+1
     assert.are.equal(before,target.auras[auraId],"miss changed target aura")
    end
   elseif landed then
    if before and adapter then
     target.auras[auraId]=nil
     W.emit({kind="aura",dst=target,aura=auraId,stacks=0,expires=0,duration=0})
     v.spent=v.spent+1
     if key=="earth_shock" then v.shock=v.shock+1 elseif key=="lightning_bolt" then v.bolt=v.bolt+1 else v.chain=v.chain+1 end
    elseif key=="earth_shock" then v.unboosted=v.unboosted+1 end
   else
    v.miss=v.miss+1
    if before then v.keptOnMiss=v.keptOnMiss+1 end
    assert.are.equal(before,target.auras[auraId],"avoided Nature spell consumed charge")
   end
  end
  return p
 end
 local L=loop.new(C);local H=L.us
 assert.is_true(H.Hekili.State:IsKnown("chain_lightning"),"learned kit control")
 assert.are.equal(case.rank,H.Hekili.State.talent.elemental_alacrity.rank,"actual talent control")
 local a=assert(H.Hekili.Class.auras.stormstrike)
 assert.are.same({17364,12,1},{a.id,a.duration,a.max_stack});auraId=a.id
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Shaman_Enhancement","APLForever-Stormstrike-"..profile,assert(apl[profile]),C.PACK)
  assert.is_table(lists.precombat);assert.is_table(lists.default);assert.is_table(lists.final_fallback)
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for name in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,name),name) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.interrupts.value=false
 local installed=false
 local rr=loop.run(L,seed,{duration=90,arm=case.arm,on=function(w,_,time)
  if time>=loop.PULL and not w.us.stopped then
   v.maxEnemies=math.max(v.maxEnemies,H.Hekili.State.active_enemies or 0)
   v.minMana=math.min(v.minMana,w.us.power)
  end
  if time>loop.PULL+1 and not w.us.stopped then
   local target=w.us.target;local a=target and target.auras[auraId]
   local truth=a~=nil and a.expires>w.W.t
   local believed=H.ns.VirtualState.Aura("target",auraId,H.ctl.now)~=nil
   v.samples=v.samples+1
   if believed and not truth then v.falseUp=v.falseUp+1 end
   if truth and not believed then v.falseDown=v.falseDown+1 end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(actor,key,p)
   local at=w.W.t;local left=math.max(0,(actor.castUntil or 0)-at)
   local before=actor.power
   local stacks=actor.auras[408505] and actor.auras[408505].stacks or 0
   local floor=H.Hekili.State.mana.pct_lo
   local ok,why=press(actor,key,p)
   if actor==w.us and at>=loop.PULL then
    v.trace[#v.trace+1]={at,key,before,p.cost or 0,ok,why,actor.power}
    if (p.cost or 0)>before+1e-6 then v.short=v.short+1 end
    if ok and key=="chain_lightning" then
     v.chainPress=v.chainPress+1
     if stacks>=5 then v.chainAt5=v.chainAt5+1 end
     if floor<40 then v.floorBad=v.floorBad+1 end
    end
   end
   if actor==w.us and at>=loop.PULL then
    if not ok then
     v.raw=v.raw+1;print("ENH_SS_REFUSAL",profile,seed,pct,adapter,at,key,why,left)
    elseif relevant[key] or key=="flame_shock" or key=="fire_nova" then
     v.offence=v.offence+1
     if v.seen then v.post=v.post+1 end
     if key=="stormstrike" then v.seen=true end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(initial-rr.us.power0)<1e-6);assert.is_true(v.samples>3)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 assert.are.equal(raw,v.raw,"raw refusal accounting")
 local applied,removed=0,0
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="aura" and ev.aura==auraId then
   if ev.stacks==1 then applied=applied+1 elseif ev.stacks==0 then removed=removed+1 end
  end
 end
 assert.are.equal(v.apply,applied);assert.is_true(removed>=v.spent)
 v.expired=removed-v.spent
 assert.is_true(v.apply>=v.overwrite+removed,"charge conservation")
 if not adapter then assert.are.equal(0,v.apply+removed) end
 local c=rr.pressedBy or {}
 v.major=(c.rage_of_the_farseer or 0)+(c.blood_fury or 0)+(c.berserking or 0)+(c.use_items or 0)
 v.mana=rr.us.power
 print("ENH_SS_RESULT",profile,seed,pct,tostring(adapter),v.apply,v.overwrite,v.spent,v.shock,v.bolt,v.chain,
  v.expired,v.miss,v.keptOnMiss,v.unboosted,v.samples,v.falseUp,v.falseDown,v.offence,v.post,v.raw,v.mana,v.major)
 local ids={};for k,spellids in pairs(stock.IDS) do for _,id in ipairs(spellids) do ids[id]=k end end
 v.actual={};for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL and ids[ev.spell] then
   local k=ids[ev.spell];v.actual[k]=(v.actual[k] or 0)+1
  end
 end
 print("ENH_CL_RESULT",profile,case.name,seed,case.rank,v.maxEnemies,v.chainPress,v.actual.chain_lightning or 0,v.chainAt5,v.floorBad,v.short,v.raw,v.minMana,v.mana,v.actual.stormstrike or 0,v.actual.lightning_bolt or 0,v.offence,v.apply,v.spent,v.falseUp,v.falseDown)
 if profile=="variant" or profile=="priority" then
  assert.are.equal(0,v.raw,"raw refusal; diagnose, do not waive")
  assert.are.equal(0,v.short,"true short")
  assert.are.equal(0,v.major,"Major OFF")
  assert.are.equal(0,v.floorBad,"Chain Lightning accepted below floor")
 end
 assert.is_true(v.maxEnemies>=case.enemies,"enemy-count sentinel not exercised")
 if case.enemies==1 then assert.are.equal(1,v.maxEnemies) end
 return v
end
describe("#193 Enhancement Chain Lightning opportunity (not damage validation)",function()
 local positive=0
 for _,seed in ipairs({30417,30437,30461}) do
  for _,case in ipairs({
   {name="three-full",arm="cycle-follow-off",enemies=3,rank=3,pct=1},
   {name="three-quarter",arm="cycle-follow-off",enemies=3,rank=3,pct=0.25},
   {name="three-low",arm="cycle-follow-off",enemies=3,rank=3,pct=0.05},
   {name="one-full",arm="default",enemies=1,rank=3,pct=1},
   {name="rank-zero",arm="cycle-follow-off",enemies=3,rank=0,pct=1}
  }) do
   it(case.name.." seed "..seed,function()
    local shipped=trial("shipped",seed,case)
    local old=trial("current",seed,case)
    local anchor=trial("candidate",seed,case)
    local a=trial("variant",seed,case)
    local b=trial("priority",seed,case)
    if case.rank==0 or case.enemies==1 then
     for _,v in ipairs({a,b}) do
      assert.are.same(anchor.trace,v.trace,"inert control trace changed")
      assert.are.same(anchor.actual,v.actual,"inert control actual casts changed")
      assert.are.equal(anchor.mana,v.mana)
      assert.are.equal(0,v.chainPress)
     end
    else
     positive=positive+(a.actual.chain_lightning or 0)+(b.actual.chain_lightning or 0)
     print("ENH_CL_MATCH",case.name,seed,anchor.offence,a.offence,b.offence,anchor.mana,a.mana,b.mana,anchor.actual.stormstrike or 0,a.actual.stormstrike or 0,b.actual.stormstrike or 0,anchor.actual.lightning_bolt or 0,a.actual.lightning_bolt or 0,b.actual.lightning_bolt or 0)
    end
   end)
  end
 end
 it("positive completed Chain Lightning; otherwise opportunity BLOCKED",function()
  assert.is_true(positive>0,"no completed Chain Lightning, not positive evidence")
 end)
end)
