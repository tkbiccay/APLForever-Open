-- Root cause discrimination: published v0.12.1 stock vs observed natural Stealth-loss event.
-- No production APL/engine edits; controlled observation counterfactual, not live-client proof.
local loop=require("Game.harness.loop")
local fake=require("Game.State.helpers.fake_api")
local stock=assert(require("Forever.helpers.rogue_world").Subtlety)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local f=assert(io.open(root.."/roles/Rogue/Current/APL_Rogue_Subtlety_v1.0_Draft.txt","rb"))
local current=assert(f:read("*a"));f:close()
local old="actions.opener=garrote,focus=1,if=action.garrote.known&!debuff.garrote.up&(buff.stealth.up|buff.vanish.up|buff.ghostly_strike_next.up)"
local new="actions.opener=garrote,focus=1,if=action.garrote.known&!debuff.garrote.up&((!combat&buff.stealth.up)|buff.vanish.up|buff.ghostly_strike_next.up)"
local escaped=old:gsub("([^%w])","%%%1")
local hypothesis,n=current:gsub(escaped,new)
assert.are.equal(1,n,"precise original Subtlety opener changed; do not guess fix")
local fc=assert(io.open(root.."/roles/Rogue/Candidates/APL_Rogue_Subtlety_v1.1_Draft.txt","rb"))
local guarded=assert(fc:read("*a"));fc:close()
assert.are.equal(hypothesis,guarded,
 "stored complete v1.1 Draft differs from exact validated one-line guard")
local function run(profile,seed,energy,duration,lossEvent)
 local world=setmetatable({power=energy,mobHealth=1000000000},{__index=stock.WORLD})
 local C=setmetatable({WORLD=world},{__index=stock})
 local L=loop.new(C); local H=L.us
 assert.are.same({},H.loadErrors)
 assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local apl=profile=="current" and current or guarded
  local lists,warnings=H.Hekili:ImportSimcAPL("Rogue_Subtlety",
   "APLForever-Subtlety-Stealth-Breadth",apl,C.PACK)
  assert.is_table(lists)
  for _,name in ipairs({"precombat","default","opener","major_cooldowns","final_fallback"}) do
   assert.is_table(lists[name],"missing complete Subtlety list "..name)
  end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists
  H.Hekili:LoadScripts()
  H.Hekili:ReviewPacks()
  for name in pairs(lists) do
   assert.is_true(H.Hekili:IsListActive(C.PACK,name),"inactive "..name)
  end
  assert.are.same({},H.errors)
 end
 local toggle=H.Hekili.DB.profile.toggles
 toggle.cooldowns.value=false;toggle.cooldowns.override=false;toggle.cooldowns.infusion=false
 toggle.minor_cooldowns.value=false;toggle.minor_cooldowns.override=false
 toggle.defensives.value=false;toggle.interrupts.value=false;toggle.movement.value=false
 local refusals={}
 local v={loss=0,events=0,garroteRefused=0,falseUp=0,falseDown=0,polls=0,raw=0,actual=0,actualOff=0,follow=0,garrote=0,shank=0,ghostGarrote=0,ghostAmbush=0,ghostGrants=0,ghostDrops=0}
 local stealth=H.Hekili.Class.auras.stealth.id
 local vanish=H.Hekili.Class.auras.vanish.id
 local ghost=H.Hekili.Class.auras.ghostly_strike_next.id
 assert.are.equal(1784,stealth)
 assert.are.equal(11327,vanish)
 assert.are.equal(1329326,ghost)
 local function trueStealth(e) return e.auras[stealth]~=nil or e.auras[vanish]~=nil end
 local function belief() return H.ns.VirtualState.Aura("player",stealth,H.ctl.now)~=nil or H.ns.VirtualState.Aura("player",vanish,H.ctl.now)~=nil end
 local hookInstalled=false
 local rr=loop.run(L,seed,{
  duration=duration,
  on=function(w,steps,time)
   if time>=loop.PULL and not w.us.stopped then
    local actual=trueStealth(w.us);local observed=belief()
    v.polls=v.polls+1
    if observed and not actual then v.falseUp=v.falseUp+1 end
    if actual and not observed then v.falseDown=v.falseDown+1 end
   end
   if hookInstalled then return end
   local original=w.W.press
   w.W.press=function(player,key,resolved)
    local t=w.W.t
    local own=player==w.us
    local before=own and trueStealth(player)
    local seen=own and belief()
    local power=player.power
    local ghostBefore=own and player.auras[ghost]~=nil
    local allowed=own and (before or ghostBefore)
    local ok,why=original(player,key,resolved)
    -- An actual natural token removal, not just an accepted queue request.
    if own and ghostBefore and not before and player.auras[ghost]==nil and (key=="garrote" or key=="ambush") then
     assert.is_true(ok,"Ghostly consumed by refused action")
     if key=="garrote" then v.ghostGarrote=v.ghostGarrote+1 else v.ghostAmbush=v.ghostAmbush+1 end
    end
    if own and before and not trueStealth(player) then
     assert.is_true(ok,"world lost Stealth on refused press")
     v.loss=v.loss+1
     print("ROGUE_CAUSE_LOSS",profile,lossEvent,seed,energy,t,key,power,seen)
     if lossEvent then
      -- Only the verified natural loss; no synthetic positive Stealth, cast, power or aura.
      H.ctl.stealthed=lossEvent=="secret" and fake.SECRET or false
      H.Fire("UPDATE_STEALTH")
      v.events=v.events+1
     end
    end
    if own and not ok and t>=loop.PULL then
     v.raw=v.raw+1
     if key=="garrote" and why=="requires:not stealthed" then
      v.garroteRefused=v.garroteRefused+1
      assert.is_false(allowed,"world rejected despite true opener eligibility")
     end
     if #refusals<8 then
      refusals[#refusals+1]={key=key,reason=why,t=t,cost=resolved and resolved.cost,power=power,truth=allowed,belief=seen}
      print("ROGUE_CAUSE_REFUSED",profile,lossEvent,seed,energy,t,key,why,power,resolved.cost,allowed,seen)
     end
    end
    return ok,why
   end
   hookInstalled=true
  end,
 },{{H=H}})
 assert.are.equal(0,rr.errors)
 assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-energy)<1e-6)
 assert.is_true(v.polls>0)
 assert.are.equal(lossEvent and v.loss or 0,v.events)
 local spellKeys={}
 for key,ids in pairs(stock.IDS) do for _,id in ipairs(ids) do spellKeys[id]=key end end
 local offense={garrote=true,shank=true,mutilate=true,sinister_strike=true,eviscerate=true,rupture=true,riposte=true,ambush=true,backstab=true,ghostly_strike=true}
 local first=false
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="aura" and ev.dst==rr.us and ev.aura==ghost then
   if ev.stacks>0 then v.ghostGrants=v.ghostGrants+1 else v.ghostDrops=v.ghostDrops+1 end
  end
  if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL then
   local key=spellKeys[ev.spell]
   v.actual=v.actual+1
   if offense[key] then
    v.actualOff=v.actualOff+1
    if first then v.follow=v.follow+1 end;first=true
    if key=="garrote" then v.garrote=v.garrote+1 end
    if key=="shank" then v.shank=v.shank+1 end
   end
  end
 end
 local rejected=0
 for reason,count in pairs(rr.refused or {}) do
  rejected=rejected+count
  print(("SUBTLETY_REJECT_V011 profile=%s seed=%d startEnergy=%d reason=%s count=%d"):format(
   profile,seed,energy,tostring(reason),count))
 end
 for i,e in ipairs(refusals) do
  print(("SUBTLETY_TRACE_V011 profile=%s seed=%d startEnergy=%d idx=%d t=%.3f action=%s cause=%s power=%.1f cost=%s"):format(
   profile,seed,energy,i,e.t,tostring(e.key),tostring(e.reason),
   tonumber(e.power) or -1,tostring(e.cost)))
 end
 local m=rr.pressedBy or {}
 local accepted={}
 for i=1,rr.combat do
  if type(rr.pressed[i])=="string" then accepted[#accepted+1]=rr.pressed[i] end
 end
 local major=(m.cold_blood or 0)+(m.adrenaline_rush or 0)+(m.blade_flurry or 0)
  +(m.eureka or 0)+(m.blood_fury or 0)+(m.elunes_light or 0)+(m.berserking or 0)
 print(("SUBTLETY_BREADTH_V011 profile=%s seed=%d startEnergy=%d accepted=%d combat=%d follow=%d refused=%d garrote=%d mutilate=%d sinister=%d eviscerate=%d snd=%d majors=%d next=%s"):format(
  profile,seed,energy,rr.presses,#accepted,math.max(0,#accepted-1),
  rejected,m.garrote or 0,m.mutilate or 0,m.sinister_strike or 0,
  m.eviscerate or 0,m.slice_and_dice or 0,major,
  table.concat({accepted[2] or "-",accepted[3] or "-",accepted[4] or "-"},",")))
 print("SUBTLETY_COSMOS",profile,lossEvent or false,seed,energy,v.loss,v.events,v.polls,v.falseUp,v.falseDown,rejected,v.raw,v.garroteRefused,v.actualOff,v.follow,v.garrote,v.ghostGrants,v.ghostDrops,v.ghostGarrote,v.ghostAmbush,rr.us.power,major)
 v.driver=rejected;v.major=major;v.combat=#accepted
 return v
end
describe("COSMOS-ROGUE-SUBTLETY-GHOSTLY-v1",function()
 local coverage={full=0,stock=0,plain=0,secret=0}
 for _,seed in ipairs({30417,30437,30461}) do
  it("full Energy untouched stock reference "..seed,function()
   for _,profile in ipairs({"shipped","current","guarded"}) do
    local a=run(profile,seed,100,105,false)
    assert.are.equal(0,a.major)
    if profile=="guarded" then
     assert.are.equal(0,a.driver+a.raw)
     assert.is_true(a.follow>=3)
     coverage.full=coverage.full+a.ghostGarrote
    end
   end
  end)
  it("zero Energy natural Stealth-loss, real Ghostly grant and consume "..seed,function()
   for _,profile in ipairs({"shipped","current","guarded"}) do
    local a=run(profile,seed,0,115,false)
    local b=run(profile,seed,0,115,true)
    local s=run(profile,seed,0,115,"secret")
    assert.are.equal(0,a.major+b.major+s.major)
    if profile=="guarded" then
     assert.are.equal(0,a.driver+b.driver+s.driver,"guarded driver refusal")
     assert.are.equal(0,a.raw+b.raw+s.raw,"guarded wrapper refusal")
     assert.is_true(a.follow>=3 and b.follow>=3 and s.follow>=3)
     coverage.stock=coverage.stock+a.ghostGarrote
     coverage.plain=coverage.plain+b.ghostGarrote
     coverage.secret=coverage.secret+s.ghostGarrote
    end
   end
  end)
 end
 it("positive independent Ghostly-supported Garrote coverage in each observation arm",function()
  for name,count in pairs(coverage) do
   print("SUBTLETY_GHOSTLY_COVERAGE",name,count)
   assert.is_true(count>0,"missing positive natural Ghostly-supported Garrote: "..name)
  end
 end)
end)
