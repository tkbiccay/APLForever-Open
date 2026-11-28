-- COSMOS-FERAL-BITE-RESERVE-v1: isolate paid Bite reserve with Predatory Discipline.
-- Hekili Forever v0.12.1 a4ca044512d7aacfdebca85cef617b1127115962.
-- No synthetic points, bleed damage, facing, or client DPS claims.
local loop=require("Game.harness.loop")
local F=assert(require("Forever.helpers.druid_loop_world").Feral)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
  local f=assert(io.open(root.."/"..path,"rb"))
  local s=assert(f:read("*a"));f:close();return s
end
local apl={
  current=read("roles/Druid/Archive/APL_Druid_Feral_v1.5_Draft.txt"),
  four=read("roles/Druid/Current/APL_Druid_Feral_v1.6_Draft.txt")
}
local n
apl.bite,n=apl.four:gsub("!buff%.clearcasting%.up&energy%.lo>=70","!buff.clearcasting.up&energy.lo>=55")
assert(n==1,"exact single paid Bite reserve counterfactual")
local function trial(profile,seed,seconds,targeted,initial,minor)
  local obs={}
  for k,v in pairs(F.OBSERVE) do obs[k]=v end
  -- Published observer knob controls targettarget answer, NOT geometric facing.
  obs.notTargeted=not targeted
  local C=setmetatable({OBSERVE=obs,WORLD=setmetatable({
    distance=4,mobHealth=1000000000,power=initial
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
  local installed=false
  local rr=loop.run(L,seed,{duration=seconds,on=function(w,_,time)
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
      local ok,why=old(e,key,p)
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
          if profile~="shipped" and cp~=5 then t.invalid=t.invalid+1 end
          print("FERAL_BITE_TRUTH",profile,seed,targeted,initial,minor,w.W.t,cp,energy,p.cost,e.power,expiry and expiry-w.W.t or 0,after,tostring(landed),tostring(avoided))
        end
      end
      return ok,why
    end
  end},{{H=H}})
  assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
  assert.are.equal(C.WORLD.power,rr.us.power0)
  assert.is_number(t.firstEnergy)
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
  return t
end
describe("COSMOS-FERAL-BITE-RESERVE-v1",function()
  for _,seed in ipairs({50311,50321,50333}) do
    for _,targeted in ipairs({true,false}) do
      for _,minor in ipairs({false,true}) do
        it(("seed %d targetedProxy=%s Minor=%s"):format(seed,tostring(targeted),tostring(minor)),function()
          local results={}
          for _,profile in ipairs({"shipped","current","four","bite"}) do
            results[profile]=trial(profile,seed,125,targeted,F.WORLD.max,minor)
          end
          for _,profile in ipairs({"current","four","bite"}) do
            local x=results[profile]
            assert.are.equal(0,x.raw,"raw refusal including terminal")
            assert.are.equal(0,x.invalid)
            assert.is_true(x.maxCP<=5)
            assert.is_true(x.follow>=3 and x.postRip>=3 and x.ripApplied>=1)
            assert.are.equal(x.bite,x.landedBite+x.avoidedBite)
            assert.are.equal(x.rip4+x.rip5+x.ripOther,x.ripApplied+x.ripAvoid)
          end
          for _,key in ipairs({"accepted","raw","ripApplied","ripAvoid","claw","shred","rake","bite","up","postRip"}) do
            assert.are.equal(results.current[key],results.four[key],"nonstealth parity: "..key)
          end
          local x,y=results.four,results.bite
          print("FERAL_BITE_MATCH",seed,targeted,minor,x.accepted,y.accepted,x.landedBite,y.landedBite,x.up,y.up,x.capTicks,y.capTicks,x.capWindow,y.capWindow,x.afterBite,y.afterBite)
        end)
      end
    end
  end
end)
