-- #192 Feral short-target Bite: real estimator, PD-only, in-memory alternative; not DPS.
-- Hekili Forever v0.12.1 a4ca044512d7aacfdebca85cef617b1127115962.
-- No synthetic points, bleed damage, facing, or client DPS claims.
local loop=require("Game.harness.loop")
local F=assert(require("Forever.helpers.druid_loop_world").Feral)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
  local f=assert(io.open(root.."/"..path,"rb"))
  local s=assert(f:read("*a"));f:close();return s
end
local apl={current=read("roles/Druid/Current/APL_Druid_Feral_v1.8_ReportedWorking.txt")}
local n
apl.execute,n=apl.current:gsub("actions%.finish=rip", "actions.finish=ferocious_bite,if=action.ferocious_bite.known&talent.predatory_discipline.enabled&active_enemies=1&combo_points.current>=5&fight_remains<8&energy.lo>=action.ferocious_bite.cost\nactions.finish+=/rip")
assert.are.equal(1,n,"exact one insertion before Rip")
local m
apl.dump,m=apl.current:gsub("actions%.finish=rip", "actions.finish=ferocious_bite,if=action.ferocious_bite.known&talent.predatory_discipline.enabled&active_enemies=1&combo_points.current>=2&fight_remains<=1&energy.lo>=action.ferocious_bite.cost\nactions.finish+=/rip")
assert.are.equal(1,m,"independent shipped floor dump, not combined with five-point branch")
local function trial(profile,seed,case)
  local seconds,targeted,initial,minor=95,case.targeted,case.energy,false
  local obs={}
  for k,v in pairs(F.OBSERVE) do obs[k]=v end
  -- Published observer knob controls targettarget answer, NOT geometric facing.
  obs.notTargeted=not targeted
  local C=setmetatable({OBSERVE=obs,WORLD=setmetatable({
    distance=4,mobHealth=case.hp,power=initial
  },{__index=F.WORLD})},{__index=F})
  local L=loop.new(C);local H=L.us
  assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
  if profile~="shipped" then
    local lists,warnings=H.Hekili:ImportSimcAPL("Druid_Feral",
      "APLForever-Feral-CP-"..profile,apl[profile],C.PACK)
    for _,k in ipairs({"default","precombat","cat","cat_melee","finish","procs","builders","defensives","caster"}) do
      assert.is_table(lists[k])
    end
    assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
    assert.is_falsy((warnings or ""):find("Unknown key",1,true))
    H.Hekili.DB.profile.packs[C.PACK].lists=lists
    H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
    assert.are.same({},H.errors)
    for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
  end
  local toggles=H.Hekili.DB.profile.toggles
  toggles.cooldowns.value=false;toggles.cooldowns.override=false;toggles.cooldowns.infusion=false;toggles.minor_cooldowns.value=minor;toggles.minor_cooldowns.override=false
  toggles.defensives.value=false;toggles.movement.value=false
  toggles.interrupts.value=false
  local A=H.Hekili.Class.auras
  local id=assert(A.rip.id)
  local rakeID=assert(A.rake.id)
  local t={accepted=0,raw=0,activeRefused=0,terminalRefused=0,terminalAccepted=0,
    offense=0,follow=0,rip4=0,rip5=0,ripOther=0,ripCP=0,ripCost=0,ripApplied=0,
    ripAvoid=0,bite=0,invalid=0,claw=0,shred=0,rake=0,cpWaste=0,
    maxCP=0,minEnergy=100,firstRip=-1,first4=-1,actualTargeted=0,postRip=0}
  assert.is_true(H.Hekili.State.talent.predatory_discipline.enabled,"source talent control")
  local capTicks,capRipSafe,capWindow,landedBite,avoidedBite,afterBite=0,0,0,0,0,0
  t.trace={};t.live=0;t.short=0;t.unknown=0;t.minTTD=3600;t.maxEnemies=0;t.shortBite=0;t.shortRip=0;t.shortCap=0;t.trueShort=0;t.cpEnd=0;t.floorWindow=0;t.floorEligible=0;t.floorBite=0;t.floorLanded=0;t.floorAvoided=0;t.floorEvents={};t.floorFirst=nil
  local installed=false
  local rr=loop.run(L,seed,{duration=seconds,arm=case.arm,on=function(w,_,time)
    if time>=loop.PULL and not w.us.stopped then
      local S=H.Hekili.State
      local est=S.fight_remains
      t.maxEnemies=math.max(t.maxEnemies,S.active_enemies)
      if est>=3590 then t.unknown=t.unknown+1 else
        t.live=t.live+1;t.minTTD=math.min(t.minTTD,est)
        if est<8 then t.short=t.short+1;if w.W.res(w.us,4)==5 then t.shortCap=t.shortCap+1 end end
        if est<=1 then
          t.floorWindow=t.floorWindow+1
          if not t.floorFirst then t.floorFirst=time end
          if w.W.res(w.us,4)>=2 and w.us.power>=35 then t.floorEligible=t.floorEligible+1 end
        end
      end
    end
    if time>=loop.PULL and w.W.res(w.us,4)==5 then
      capTicks=capTicks+1
      local aura=w.us.target and w.us.target.auras[id]
      if aura and aura.expires-time>=6 then
        capRipSafe=capRipSafe+1
        if w.us.power>=55 and w.us.power<70 then capWindow=capWindow+1 end
      end
    end
    if installed then return end
    installed=true
    local old=w.W.press
    w.W.press=function(e,key,p)
      if e~=w.us or w.W.t<loop.PULL then return old(e,key,p) end
      local halted=e.stopped==true
      local cp=w.W.res(e,4)
      local energy=e.power
      local actual=e.target and e.target.target==e
      local prior=e.target and e.target.auras[id]
      local expiry=prior and prior.expires
      if not halted and not t.firstEnergy then t.firstEnergy=energy;t.firstKey=key;t.firstTime=w.W.t end
      if not halted and cp==4 and t.first4<0 then t.first4=w.W.t end
      -- loop resets the state before resolving a press. This is the now-state reading,
      -- not proof of the exact forecast offset used by the recommending script.
      local S=H.Hekili.State
      local estimate=S.fight_remains
      local enemies=S.active_enemies
      local ok,why=old(e,key,p)
      if not halted then
        t.trace[#t.trace+1]={w.W.t,key,cp,energy,ok,why,w.W.res(e,4),e.power}
        if (key=="claw" or key=="shred" or key=="rake" or key=="rip" or key=="ferocious_bite") and (p.cost or 0)>energy+1e-6 then t.trueShort=t.trueShort+1 end
        if ok and key=="ferocious_bite" and estimate<8 then t.shortBite=t.shortBite+1 end
        if ok and key=="rip" and estimate<8 then t.shortRip=t.shortRip+1 end
        if ok and (key=="rip" or key=="ferocious_bite") then print("FERAL_TTD_FINISH",profile,case.name,seed,w.W.t,key,cp,energy,p.cost,estimate,enemies,w.W.res(e,4),e.power) end
      end
      if not ok then
        t.raw=t.raw+1
        if halted then t.terminalRefused=t.terminalRefused+1 else t.activeRefused=t.activeRefused+1 end
        print("FERAL_CP_REFUSAL",profile,seed,seconds,tostring(targeted),w.W.t,key,why,cp,energy,tostring(halted))
      elseif halted then
        t.terminalAccepted=t.terminalAccepted+1
        print("FERAL_CP_TERMINAL_ACCEPT",profile,seed,seconds,tostring(targeted),w.W.t,key,cp,energy)
      else
        t.accepted=t.accepted+1
        if actual then t.actualTargeted=t.actualTargeted+1 end
        local after=w.W.res(e,4)
        t.maxCP=math.max(t.maxCP,cp,after)
        t.minEnergy=math.min(t.minEnergy,energy)
        if t.firstRip>=0 and key~="rip" then t.postRip=t.postRip+1 end
        if t.bite>0 and key~="ferocious_bite" then afterBite=afterBite+1 end
        if key=="claw" or key=="shred" or key=="rake" or key=="rip" or key=="ferocious_bite" then
          t.offense=t.offense+1
          if t.offense>1 then t.follow=t.follow+1 end
        end
        if key=="claw" or key=="shred" or key=="rake" then
          t[key]=t[key]+1
          if cp==5 then t.cpWaste=t.cpWaste+1 end
        end
        if key=="rip" then
          if cp==4 then t.rip4=t.rip4+1 elseif cp==5 then t.rip5=t.rip5+1 else t.ripOther=t.ripOther+1 end
          t.ripCP=t.ripCP+cp;t.ripCost=t.ripCost+(p.cost or 0)
          if t.firstRip<0 then t.firstRip=w.W.t end
          local a=e.target and e.target.auras[id]
          if after==0 and cp>0 and a and (not expiry or a.expires>expiry) then
            t.ripApplied=t.ripApplied+1
          elseif cp>0 and after==cp and e.lastHit and e.lastHit.act~="WOUND" then
            t.ripAvoid=t.ripAvoid+1
          else t.invalid=t.invalid+1 end
        elseif key=="ferocious_bite" then
          t.bite=t.bite+1
          local landed=after==0 and cp>0
          local avoided=after==cp and cp>0 and e.lastHit and e.lastHit.act~="WOUND"
          if landed then landedBite=landedBite+1 elseif avoided then avoidedBite=avoidedBite+1 else t.invalid=t.invalid+1 end
          if profile~="shipped" then
            if profile=="dump" then
              if cp<2 then t.invalid=t.invalid+1 end
              if cp<5 and estimate>1 then t.invalid=t.invalid+1 end
            elseif cp~=5 then t.invalid=t.invalid+1 end
          end
          if estimate<=1 then
            t.floorBite=t.floorBite+1
            if landed then t.floorLanded=t.floorLanded+1 elseif avoided then t.floorAvoided=t.floorAvoided+1 end
            t.floorEvents[#t.floorEvents+1]={time=w.W.t,cp=cp,energy=energy,paid=p.cost,landed=landed,avoided=avoided}
          end
          print("FERAL_BITE_TRUTH",profile,seed,targeted,initial,minor,w.W.t,cp,energy,p.cost,e.power,expiry and expiry-w.W.t or 0,after,tostring(landed),tostring(avoided))
        end
      end
      return ok,why
    end
  end},{{H=H}})
  assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
  assert.are.equal(C.WORLD.power,rr.us.power0)
  -- A short fight may die before a finisher; don't force artificial CP or cast counts.
  assert.is_true(t.accepted>0,"no active accepted actions")
  local raw=0;for _,v in pairs(rr.refused or {}) do raw=raw+v end
  assert.are.equal(raw,t.raw,"raw refused count must match")
  assert.are.equal(t.raw,t.activeRefused+t.terminalRefused)
  local pull,stop=loop.PULL,loop.PULL+seconds
  local up,untilTime,ripAuras,rakeAuras=0,pull,0,0
  for _,ev in ipairs(rr.W.truth) do
    if ev.kind=="aura" and ev.dst and ev.dst.kind=="mob" and ev.t>=pull and ev.t<stop and (ev.stacks or 0)>0 then
      if ev.aura==id then
        ripAuras=ripAuras+1
        local start=math.max(ev.t,untilTime)
        local finish=math.min(ev.expires,stop)
        up=up+math.max(0,finish-start)
        untilTime=math.max(untilTime,finish)
      elseif ev.aura==rakeID then rakeAuras=rakeAuras+1 end
    end
  end
  print(("FERAL_CP_TRUTH profile=%s seed=%d seconds=%d targetedProxy=%s actualTargetingAccepted=%d initial=%.2f firstEnergy=%.2f firstKey=%s firstTime=%.3f accepted=%d raw=%d activeRefused=%d terminalRefused=%d terminalAccepted=%d rip4=%d rip5=%d ripOther=%d ripCP=%d ripCost=%.2f ripApplied=%d ripAvoid=%d ripAuras=%d ripSeconds=%.3f rakeAuras=%d first4=%.3f firstRip=%.3f bite=%d claw=%d shred=%d rake=%d capBuilder=%d maxCP=%d minEnergy=%.2f postRip=%d follow=%d invalid=%d"):format(
    profile,seed,seconds,tostring(targeted),t.actualTargeted,rr.us.power0,t.firstEnergy,tostring(t.firstKey),t.firstTime,
    t.accepted,t.raw,t.activeRefused,t.terminalRefused,t.terminalAccepted,t.rip4,t.rip5,t.ripOther,t.ripCP,t.ripCost,
    t.ripApplied,t.ripAvoid,ripAuras,up,rakeAuras,t.first4,t.firstRip,t.bite,t.claw,t.shred,t.rake,t.cpWaste,t.maxCP,
    t.minEnergy,t.postRip,t.follow,t.invalid))
  t.up=up;t.ripAuras=ripAuras;t.capTicks=capTicks;t.capWindow=capWindow;t.landedBite=landedBite;t.avoidedBite=avoidedBite;t.afterBite=afterBite
  print("FERAL_BITE_LANE",profile,seed,targeted,initial,minor,capTicks,capRipSafe,capWindow,landedBite,avoidedBite,afterBite,up,t.raw,t.accepted)
  assert.is_true(up>=0 and up<=seconds+1e-6)
  t.endEnergy=rr.us.power;t.cpEnd=rr.W.res(rr.us,4);t.kill=rr.W.killAt or -1;t.idle=rr.idle
  print("FERAL_TTD_RESULT",profile,case.name,seed,t.live,t.short,t.unknown,t.minTTD,t.maxEnemies,t.shortCap,t.shortBite,t.shortRip,t.landedBite,t.avoidedBite,t.ripApplied,t.ripAvoid,t.offense,t.cpWaste,t.raw,t.activeRefused,t.terminalRefused,t.trueShort,t.cpEnd,t.endEnergy,t.kill,t.idle)
  print("FERAL_DUMP_RESULT",profile,case.name,seed,t.floorWindow,t.floorEligible,t.floorBite,t.floorLanded,t.floorAvoided,t.floorFirst or -1,t.kill,t.cpEnd,t.endEnergy,t.offense,t.raw,t.trueShort)
  for _,ev in ipairs(t.floorEvents) do
    print("FERAL_DUMP_ACTUAL",profile,case.name,seed,ev.time,ev.cp,ev.energy,ev.paid,tostring(ev.landed),tostring(ev.avoided),t.kill>=0 and t.kill-ev.time or -1)
  end
  return t
end
describe("#192 Feral short-target Bite PD-only",function()
  for _,seed in ipairs({30417,30437,30461}) do
    for _,case in ipairs({
      {name="short-solo",hp=3500,arm="ttd",energy=100,targeted=true},
      {name="medium-group-proxy",hp=7000,arm="ttd",energy=100,targeted=false},
      {name="low-energy",hp=7000,arm="ttd",energy=0,targeted=false},
      {name="long",hp=1000000000,arm="ttd",energy=100,targeted=false},
      {name="unknown",hp=7000,arm="lib-absent",energy=100,targeted=false},
      {name="multi",hp=7000,arm="cycle-follow-off",energy=100,targeted=false},
    }) do
      it(case.name.." seed "..seed,function()
        local shipped=trial("shipped",seed,case)
        local old=trial("current",seed,case)
        local new=trial("execute",seed,case)
        local dump=trial("dump",seed,case)
        for _,v in ipairs({old,new,dump}) do
          assert.are.equal(0,v.raw,"raw refusals incl terminal; diagnose rather than waive")
          assert.are.equal(0,v.invalid)
          assert.are.equal(0,v.trueShort)
          assert.are.equal(0,v.cpWaste)
          assert.are.equal(v.bite,v.landedBite+v.avoidedBite)
          assert.are.equal(v.rip4+v.rip5+v.ripOther,v.ripApplied+v.ripAvoid)
        end
        if case.name=="unknown" or case.name=="long" or case.name=="multi" then
          assert.are.equal(0,old.short,"inert control not exercised")
          assert.are.equal(0,new.short,"inert control not exercised")
          if case.name=="unknown" then assert.is_true(old.unknown>0 and new.unknown>0) end
          if case.name=="multi" then assert.is_true(old.maxEnemies>=3 and new.maxEnemies>=3,"multi enemy observation sentinel") end
          assert.are.same(old.trace,new.trace,"inert control trace changed")
          assert.are.equal(old.cpEnd,new.cpEnd)
          assert.are.equal(old.endEnergy,new.endEnergy)
          assert.are.equal(0,dump.short,"floor dump inert control not exercised")
          assert.are.same(old.trace,dump.trace,"floor dump inert trace changed")
          assert.are.equal(old.cpEnd,dump.cpEnd)
          assert.are.equal(old.endEnergy,dump.endEnergy)
        end
        print("FERAL_DUMP_MATCH",case.name,seed,old.floorLanded,dump.floorLanded,old.ripApplied,dump.ripApplied,old.offense,dump.offense,old.cpEnd,dump.cpEnd,old.endEnergy,dump.endEnergy,old.idle,dump.idle,old.kill,dump.kill)
        print("FERAL_TTD_MATCH",case.name,seed,old.shortCap,new.shortCap,old.shortBite,new.shortBite,old.landedBite,new.landedBite,old.ripApplied,new.ripApplied,old.offense,new.offense,old.cpEnd,new.cpEnd,old.endEnergy,new.endEnergy,old.idle,new.idle)
      end)
    end
  end
end)
