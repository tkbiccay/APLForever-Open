-- Exact full-file Feral v1.9 comparison. Only two independently scoped functional arms.
return function(describe,it,assert)
 local headless=require("Game.harness.headless")
 local fake=require("Game.State.helpers.fake_api")
 local loop=require("Game.harness.loop")
 local stock=require("Forever.helpers.druid_loop_world").Feral
 local root=assert(os.getenv("APLFOREVER_ROOT"))
 local function read(path)
  local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
 end
 local apl={
  working=read("roles/Druid/Current/APL_Druid_Feral_v1.8_ReportedWorking.txt"),
  candidate=read("roles/Druid/Candidates/APL_Druid_Feral_v1.9_Draft.txt"),
 }
 local function install(H,profile)
  local hk=H.Hekili
  assert.are.same({},H.loadErrors);assert.are.same({},hk.Class.loadErrors or {})
  if profile~="shipped" then
   local lists,warnings=hk:ImportSimcAPL("Druid_Feral","APLForever-Feral-"..profile,apl[profile],stock.PACK)
   for _,k in ipairs({"default","precombat","cat","bear","builders","finish"}) do assert.is_table(lists[k],k) end
   assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
   assert.is_falsy((warnings or ""):find("Unknown key",1,true))
   hk.DB.profile.packs[stock.PACK].lists=lists;hk:LoadScripts();hk:ReviewPacks()
   for k in pairs(lists) do assert.is_true(hk:IsListActive(stock.PACK,k),k) end
  end
  assert.are.same({},H.errors)
  local t=hk.DB.profile.toggles
  t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
  t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
  t.defensives.value=false;t.interrupts.value=false;t.movement.value=false;t.potions.value=false;t.potions.override=false
  t.mode.value="single"
  return t
 end
 local function has(xs,key)
  for _,x in ipairs(xs) do if x==key then return true end end
  return false
 end
 local function charge(profile,case)
  local char=stock.character()
  if not case.cat then
   char.form=1 -- released druid_loop_world FORMS: bear=1, cat=3
   -- The Feral fixture starts in Cat with a 1.0s weapon. A Bear probe must
   -- carry the actual Bear period (Druid.lua BEAR_SWING=2.5; stock Guardian).
   -- Keep the original mixed-form fixture as a separate diagnostic control.
   if not case.originalSpeed then char.speed={2.5} end
   char.power={type=1,token="RAGE",max=100,value=case.rage or 60}
  end
  if not case.untrained then
   char.known[#char.known+1]=1238122;char.known[#char.known+1]=16979
  end
  char.ranges=char.ranges or {};char.ranges[1238122]={8,25};char.ranges[16979]={8,25}
  local H=headless.new({character=char,pack=stock.PACK})
  local hk=H.Hekili;local t=install(H,profile)
  t.interrupts.value=not case.off;t.interrupts.separate=not case.inline
  H.ctl.exists.target=true;H.ctl.inRange.target=true
  H.ctl.distance.target=case.secret and fake.SECRET or (case.distance or 12)
  H.ctl.power[1]=case.rage or 60
  H.Fire("PLAYER_TARGET_CHANGED");H.Fire("SPELL_UPDATE_USABLE")
  H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED")
  H.Fire("UNIT_POWER_UPDATE","player",case.cat and "ENERGY" or "RAGE")
  if not case.nocast then
   H.ctl.targetCast={bar=42,channel=false}
   H.Fire("UNIT_SPELLCAST_START","target",nil,nil,42)
   H.Fire(case.uninterruptible and "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" or "UNIT_SPELLCAST_INTERRUPTIBLE","target")
  end
  local out={Primary={},Interrupts={}}
  for _,name in ipairs({"Primary","Interrupts"}) do assert.is_true(hk.Engine.Subscribe(name,function() end)) end
  local start=H.ctl.now
  for i=1,6 do
   if case.fullReset then hk.State.fullNext=true end -- diagnostic only
   local ok,err=headless.cycle(H,start+i*0.4);assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
   for _,name in ipairs({"Primary","Interrupts"}) do
    local o=hk.Engine.Output[name]
    out[name][i]=o and o.count>0 and o.recs[1].actionName or "NO_ACTION"
    if case.rage==0 then
     local rec=o and o.count>0 and o.recs[1]
     print("FERAL_CHARGE_RAGE_PICK",profile,case.name,i,name,out[name][i],
      rec and rec.delay or "none",rec and rec.cost or "none",
      rec and rec.floors and rec.floors.rage or "none",
      rec and rec.resources and rec.resources.rage or "none")
    end
   end
   hk.State.reset("Primary",true)
   local S=hk.State
   assert.is_true(S.spec.feral,"actual Feral specialization")
   assert.are.equal(not case.cat,S.buff.bear_form.up,"actual Bear form")
   assert.are.equal(case.cat==true,S.buff.cat_form.up,"actual Cat form")
   assert.are.equal(not case.nocast,S.debuff.casting.up,"actual cast observation")
   if case.uninterruptible then assert.are.equal(1,S.debuff.casting.v2) end
   if case.rage==0 then
    print("FERAL_CHARGE_RAGE_OBS",profile,case.name,i,H.ctl.power[1],S.rage.actual,S.rage.lo,S.mainhand_speed,S.swing.mh.remains,S.debuff.casting.remains)
    assert.is_true(S.rage.lo<5)
   end
   if case.untrained then assert.is_false(S.action.feral_charge_interrupt.known) end
  end
  print("FERAL_CHARGE",profile,case.name,table.concat(out.Primary,","),table.concat(out.Interrupts,","))
  if profile~="shipped" then
   assert.is_false(has(out.Primary,"bear_form"),"no forced Bear shift")
  end
  return out
 end
 describe("Feral Bear-only charge arm",function()
  for _,case in ipairs({
   {name="separate positive",expected="Interrupts",shipped=true},
   {name="inline positive",inline=true,expected="Primary"},
   {name="too close",distance=4},{name="too far",distance=30},
   {name="secret range",secret=true},{name="OFF",off=true},
   {name="no cast",nocast=true},{name="uninterruptible",uninterruptible=true},
   {name="low Rage",rage=0},{name="untrained",untrained=true},
   {name="Cat not Bear",cat=true},
  }) do
   it(case.name,function()
    local a,b=charge("working",case),charge("candidate",case)
    for _,d in ipairs({"Primary","Interrupts"}) do
     assert.is_false(has(a[d],"feral_charge_interrupt"))
     assert.are.equal(case.expected==d,has(b[d],"feral_charge_interrupt"),"actual charge opportunity or suppression")
    end
    if case.shipped then
     local shipped=charge("shipped",case)
     assert.is_true(has(shipped.Interrupts,"feral_charge_interrupt"),"shipped positive")
    end
   end)
  end
 end)
 -- The original fixture combined Cat weapon speed with Bear Form. Record
 -- counterfactuals, without counting diagnostic observations as safety passes.
 describe("Feral low-Rage charge diagnosis",function()
  it("original versus Bear-speed and full-reset observations",function()
   for _,case in ipairs({
    {name="original Cat speed",rage=0,originalSpeed=true},
    {name="original Cat speed full reset",rage=0,originalSpeed=true,fullReset=true},
    {name="Bear speed",rage=0},
    {name="Bear speed full reset",rage=0,fullReset=true},
   }) do
    charge("candidate",case);charge("shipped",case)
   end
  end)
 end)
 local function progression(profile,seed,lane)
  local C=setmetatable({
   SCENARIO="game",
   WORLD=setmetatable({power=100,attackers=1,distance=4,targetLevel=60,mobHealth=1e9},{__index=stock.WORLD}),
   character=function()
    local char=stock.character()
    local exclude={}
    if lane=="missing-both" or lane=="Bite-only" then
     for _,id in ipairs(assert(stock.IDS.rip)) do exclude[id]=true end
    end
    if lane=="missing-both" then
     for _,id in ipairs(assert(stock.IDS.ferocious_bite)) do exclude[id]=true end
    end
    for i=#char.known,1,-1 do if exclude[char.known[i]] then table.remove(char.known,i) end end
    return char
   end,
  },{__index=stock})
  local L=loop.new(C);local H=L.us;local hk=H.Hekili;install(H,profile)
  assert.are.equal(lane=="normal",hk.State.action.rip.known,"actual Rip availability")
  assert.are.equal(lane~="missing-both",hk.State.action.ferocious_bite.known,"actual Bite availability")
  local v={builders=0,capBuilders=0,capSamples=0,raw=0,trace={}}
  local installed=false
  local r=loop.run(L,seed,{duration=75,on=function(w,_,time)
   if time>=loop.PULL and w.W.res(w.us,4)>=5 then v.capSamples=v.capSamples+1 end
   if installed then return end;installed=true
   local press=w.W.press
   w.W.press=function(e,key,p)
    local cp=w.W.res(e,4) -- true pool after selection, used only for scoring
    local good,why=press(e,key,p)
    if e==w.us and w.W.t>=loop.PULL then
     if good then
      v.trace[#v.trace+1]=key
      if key=="claw" or key=="shred" or key=="rake" then
       v.builders=v.builders+1
       if cp>=5 then v.capBuilders=v.capBuilders+1 end
      end
     else v.raw=v.raw+1;print("FERAL_CAP_REFUSAL",profile,seed,lane,key,why,w.W.t) end
    end
    return good,why
   end
  end},{{H=H}})
  assert.are.equal(0,r.errors);assert.are.equal(0,r.raises)
  v.counts=r.pressedBy or {};v.energy=r.us.power;v.rawTotal=0
  for _,n in pairs(r.refused or {}) do v.rawTotal=v.rawTotal+n end
  print("FERAL_CAP",profile,seed,lane,v.builders,v.capBuilders,v.capSamples,v.rawTotal,v.counts.rip or 0,v.counts.ferocious_bite or 0,v.energy)
  if profile~="shipped" then
   assert.are.equal(0,v.rawTotal)
   assert.is_true(v.builders>0,"actual ordinary builder progression")
   if lane=="missing-both" then
    assert.is_true(v.capSamples>0,"actual capped CP reached")
    assert.are.equal(0,(v.counts.rip or 0)+(v.counts.ferocious_bite or 0))
   end
  end
  return v
 end
 describe("Feral capped CP with no trained finisher and ordinary parity",function()
  for _,seed in ipairs({30417,30503,30509}) do
   for _,lane in ipairs({"missing-both","Bite-only","normal"}) do
    it(seed.." "..lane,function()
     local a,b=progression("working",seed,lane),progression("candidate",seed,lane)
     progression("shipped",seed,lane)
     if lane=="missing-both" then
      assert.are.equal(0,a.capBuilders,"working dead-end reproduced")
      assert.is_true(b.capBuilders>=3,"repeatable accepted capped-CP fallback")
      assert.is_true(b.builders>a.builders,"actual continuation improved")
     else
      assert.are.same(a.trace,b.trace,"known finisher ordinary parity")
      assert.are.same(a.counts,b.counts)
      assert.are.equal(a.energy,b.energy)
      assert.are.equal(0,b.capBuilders,"no wasteful capped builder with known finisher")
     end
    end)
   end
  end
 end)
end
