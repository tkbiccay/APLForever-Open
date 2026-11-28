-- Root cause discrimination: published v0.12.1 stock vs observed natural Stealth-loss event.
-- No production APL/engine edits; controlled observation counterfactual, not live-client proof.
local loop=require("Game.harness.loop")
local fake=require("Game.State.helpers.fake_api")
local stock=assert(require("Forever.helpers.rogue_world").Combat)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local f=assert(io.open(root.."/roles/Rogue/Current/APL_Rogue_Combat_v1.0_Draft.txt","rb"))
local current=assert(f:read("*a"));f:close()
local old="actions.opener=garrote,focus=1,if=action.garrote.known&!debuff.garrote.up&(buff.stealth.up|buff.vanish.up|buff.ghostly_strike_next.up)"
local new="actions.opener=garrote,focus=1,if=action.garrote.known&!debuff.garrote.up&((!combat&buff.stealth.up)|buff.vanish.up|buff.ghostly_strike_next.up)"
local escaped=old:gsub("([^%w])","%%%1")
local hypothesis,n=current:gsub(escaped,new)
assert.are.equal(1,n,"precise original Combat opener changed; do not guess fix")
local fc=assert(io.open(root.."/roles/Rogue/Candidates/APL_Rogue_Combat_v1.1_Draft.txt","rb"))
local guarded=assert(fc:read("*a"));fc:close()
assert.are.equal(hypothesis,guarded,
 "stored complete v1.1 Draft differs from exact validated one-line guard")
local function run(profile,seed,energy,duration,lossEvent,bossMajor)
 local world=setmetatable({power=energy,mobHealth=1000000000,targetLevel=bossMajor and -1 or stock.WORLD.level},{__index=stock.WORLD})
 local C=setmetatable({WORLD=world},{__index=stock})
 local L=loop.new(C); local H=L.us
 assert.are.same({},H.loadErrors)
 assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local apl=profile=="current" and current or guarded
  local lists,warnings=H.Hekili:ImportSimcAPL("Rogue_Combat",
   "APLForever-Combat-Stealth-Breadth",apl,C.PACK)
  assert.is_table(lists)
  for _,name in ipairs({"precombat","default","opener","major_cooldowns","final_fallback"}) do
   assert.is_table(lists[name],"missing complete Combat list "..name)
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
 toggle.cooldowns.value=bossMajor==true;toggle.cooldowns.override=false;toggle.cooldowns.infusion=false
 toggle.minor_cooldowns.value=false;toggle.minor_cooldowns.override=false
 toggle.defensives.value=false;toggle.interrupts.value=false;toggle.movement.value=false
 local refusals={}
 local v={loss=0,events=0,garroteRefused=0,falseUp=0,falseDown=0,polls=0,raw=0,actual=0,actualOff=0,follow=0,garrote=0,shank=0,blade=0,rush=0,snd=0,bossPolls=0}
 local stealth=H.Hekili.Class.auras.stealth.id
 local vanish=H.Hekili.Class.auras.vanish.id
 local ghost=H.Hekili.Class.auras.ghostly_strike_next.id
 assert.are.equal(1784,stealth)
 assert.are.equal(11327,vanish)
 local function trueStealth(e) return e.auras[stealth]~=nil or e.auras[vanish]~=nil end
 local function belief() return H.ns.VirtualState.Aura("player",stealth,H.ctl.now)~=nil or H.ns.VirtualState.Aura("player",vanish,H.ctl.now)~=nil end
 local hookInstalled=false
 local rr=loop.run(L,seed,{
  duration=duration,
  on=function(w,steps,time)
   if time>=loop.PULL and not w.us.stopped then
    local actual=trueStealth(w.us);local observed=belief()
    v.polls=v.polls+1
    if H.ctl.level.target==-1 then v.bossPolls=v.bossPolls+1 end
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
    local allowed=own and (before or player.auras[ghost]~=nil)
    local ok,why=original(player,key,resolved)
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
  if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL then
   local key=spellKeys[ev.spell]
   v.actual=v.actual+1
   if key=="blade_flurry" then v.blade=v.blade+1 end
   if key=="adrenaline_rush" then v.rush=v.rush+1 end
   if key=="slice_and_dice" then v.snd=v.snd+1 end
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
  print(("COMBAT_REJECT_V011 profile=%s seed=%d startEnergy=%d reason=%s count=%d"):format(
   profile,seed,energy,tostring(reason),count))
 end
 for i,e in ipairs(refusals) do
  print(("COMBAT_TRACE_V011 profile=%s seed=%d startEnergy=%d idx=%d t=%.3f action=%s cause=%s power=%.1f cost=%s"):format(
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
 print(("COMBAT_BREADTH_V011 profile=%s seed=%d startEnergy=%d accepted=%d combat=%d follow=%d refused=%d garrote=%d mutilate=%d sinister=%d eviscerate=%d snd=%d majors=%d next=%s"):format(
  profile,seed,energy,rr.presses,#accepted,math.max(0,#accepted-1),
  rejected,m.garrote or 0,m.mutilate or 0,m.sinister_strike or 0,
  m.eviscerate or 0,m.slice_and_dice or 0,major,
  table.concat({accepted[2] or "-",accepted[3] or "-",accepted[4] or "-"},",")))
 assert.are.equal(bossMajor and v.polls or 0,v.bossPolls,"scenario boss level mismatch")
 print("COMBAT_COSMOS",profile,lossEvent or false,seed,energy,bossMajor or false,v.loss,v.events,v.polls,v.falseUp,v.falseDown,rejected,v.raw,v.garroteRefused,#accepted,v.actual,v.actualOff,v.follow,v.garrote,v.shank,rr.us.power,major,v.blade,v.rush,v.snd)
 v.driver=rejected;v.major=major;v.combat=#accepted
 return v
end
describe("COSMOS-ROGUE-COMBAT-STEALTH-CD-v1",function()
 local exposures={normal=0,boss=0}
 for _,seed in ipairs({30417,30437,30461}) do
  it("normal full Energy reference "..seed,function()
   for _,profile in ipairs({"shipped","current","guarded"}) do
    local a=run(profile,seed,100,75,false,false)
    assert.are.equal(0,a.major)
    if profile=="guarded" then
     assert.are.equal(0,a.driver+a.raw)
     assert.is_true(a.follow>=3)
    end
   end
  end)
  for _,boss in ipairs({false,true}) do
   it("natural low Energy loss, boss/Major="..tostring(boss).." seed "..seed,function()
    for _,profile in ipairs({"shipped","current","guarded"}) do
     local a=run(profile,seed,25,100,false,boss)
     local b=run(profile,seed,25,100,true,boss)
     local s=run(profile,seed,25,100,"secret",boss)
     if not boss then assert.are.equal(0,a.major+b.major+s.major) end
     exposures[boss and "boss" or "normal"]=exposures[boss and "boss" or "normal"]+b.events+s.events
     if profile=="guarded" then
      assert.are.equal(0,a.driver+b.driver+s.driver,"guarded driver refusal")
      assert.are.equal(0,a.raw+b.raw+s.raw,"guarded wrapper/queued refusal")
      assert.is_true(a.follow>=3 and b.follow>=3 and s.follow>=3)
      -- Blade Flurry/AR suppression is a measured hypothesis, not a forced outcome.
     end
    end
   end)
  end
 end
 it("both environments have actual natural loss-event coverage",function()
  print("COMBAT_COSMOS_COVERAGE",exposures.normal,exposures.boss)
  assert.is_true(exposures.normal>0 and exposures.boss>0)
 end)
end)
