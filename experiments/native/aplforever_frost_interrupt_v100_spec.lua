-- Scoped Frost functional gap: native Counterspell only, with no-cast rotation parity.
return function(describe,it,assert)
 local headless=require("Game.harness.headless")
 local loop=require("Game.harness.loop")
 local stock=require("Forever.helpers.mage_world").Frost
 local root=assert(os.getenv("APLFOREVER_ROOT"))
 local function read(path)
  local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
 end
 local apl={
  current=read("roles/Mage/Current/APL_Mage_Frost_v1.0_Draft.txt"),
  candidate=read("roles/Mage/Candidates/APL_Mage_Frost_v1.1_Draft.txt"),
 }
 local function install(H,profile)
  local hk=H.Hekili
  assert.are.same({},H.loadErrors);assert.are.same({},hk.Class.loadErrors or {})
  if profile~="shipped" then
   local lists,warnings=hk:ImportSimcAPL("Mage_Frost","APLForever-Frost-"..profile,apl[profile],stock.PACK)
   assert.is_table(lists.default);assert.is_table(lists.final_fallback)
   if profile=="candidate" then assert.is_table(lists.interrupts) end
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
 local function contains(xs,key)
  for _,x in ipairs(xs) do if x==key then return true end end
  return false
 end
 local function trial(profile,case)
  local char=stock.character()
  if case.untrained then
   for i=#char.known,1,-1 do if char.known[i]==2139 then table.remove(char.known,i) end end
  end
  char.power={type=0,token="MANA",max=char.power.max,value=case.mana or char.power.max}
  local H=headless.new({character=char,pack=stock.PACK})
  local hk=H.Hekili;local t=install(H,profile)
  t.interrupts.value=not case.off;t.interrupts.separate=not case.inline
  H.ctl.exists.target=true;H.ctl.inRange.target=true
  H.ctl.distance.target=case.distance or 20
  H.ctl.power[0]=case.mana or char.power.max
  H.Fire("PLAYER_TARGET_CHANGED");H.Fire("SPELL_UPDATE_USABLE")
  H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED")
  H.Fire("UNIT_POWER_UPDATE","player","MANA")
  if not case.nocast then
   H.ctl.targetCast={bar=42,channel=false}
   H.Fire("UNIT_SPELLCAST_START","target",nil,nil,42)
   H.Fire(case.uninterruptible and "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" or "UNIT_SPELLCAST_INTERRUPTIBLE","target")
  end
  local out={Primary={},Interrupts={}}
  for _,name in ipairs({"Primary","Interrupts"}) do
   assert.is_true(hk.Engine.Subscribe(name,function()
    if case.diagnostic and name=="Interrupts" then
     local S=hk.State
     local o=hk.Engine.Output[name]
     local rec=o and o.count>0 and o.recs[1]
     print("FROST_MANA_CACHE",profile,case.name,H.ctl.now,H.ctl.power[0],
      S.mana.actual,S.mana.actual_lo,S.mana.lo,S.mana.active_regen,S.mana.inactive_regen,
      rec and rec.actionName or "NO_ACTION",rec and rec.delay or "none",
      rec and rec.floors and rec.floors.mana or "none")
    end
   end))
  end
  local start=H.ctl.now
  for i=1,6 do
   if case.fullReset then hk.State.fullNext=true end -- test-only causal counterfactual
   local ok,err=headless.cycle(H,start+i*0.4);assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
   for _,name in ipairs({"Primary","Interrupts"}) do
    local o=hk.Engine.Output[name]
    local rec=o and o.count>0 and o.recs[1]
    out[name][i]=rec and rec.actionName or "NO_ACTION"
    if case.mana then
     print("FROST_INTERRUPT_MANA_PICK",profile,case.name,i,name,out[name][i],rec and rec.delay or "none",rec and rec.cost or "none",rec and rec.floors and rec.floors.mana or "none")
    end
   end
   hk.State.reset("Primary",true)
   local S=hk.State
   assert.are.equal(not case.nocast,S.debuff.casting.up,"actual cast observation")
   if case.uninterruptible then assert.are.equal(1,S.debuff.casting.v2) end
   if case.untrained then assert.is_false(S.action.counterspell.known) end
   if case.distance==35 and not case.untrained then assert.is_false(S.action.counterspell.in_range,"explicit negative spell range") end
   if case.mana then
    print("FROST_INTERRUPT_MANA_OBS",profile,case.name,i,H.ctl.power[0],S.mana.actual,S.mana.lo,S.action.counterspell.cost)
    assert.is_true(S.mana.lo<S.action.counterspell.cost,"actual observed insufficient Mana floor")
   end
  end
  print("FROST_INTERRUPT",profile,case.name,table.concat(out.Primary,","),table.concat(out.Interrupts,","))
  return out
 end
 describe("Frost Counterspell functional controls",function()
  for _,case in ipairs({
   {name="separate positive",expected="Interrupts",shipped=true},
   {name="inline positive",inline=true,expected="Primary"},
   {name="explicit out of range",distance=35},
   {name="OFF",off=true},
   {name="no cast",nocast=true},
   {name="uninterruptible",uninterruptible=true},
   {name="untrained",untrained=true},
   {name="insufficient Mana",mana=0},
  }) do
   it(case.name,function()
    local a,b=trial("current",case),trial("candidate",case)
    for _,d in ipairs({"Primary","Interrupts"}) do
     assert.is_false(contains(a[d],"counterspell"))
     assert.are.equal(case.expected==d,contains(b[d],"counterspell"),"actual Counterspell opportunity or suppression")
    end
    if case.shipped then
     local shipped=trial("shipped",case)
     assert.is_true(contains(shipped.Interrupts,"counterspell"),"shipped positive")
    end
   end)
  end
 end)
 -- Preserve the strict zero-Mana negative above. These diagnostics compare
 -- the actual released engine with a test-only full refresh, not a workaround.
 describe("Frost first-publish Mana diagnostic",function()
  it("candidate and shipped normal versus full refresh",function()
   for _,profile in ipairs({"candidate","shipped"}) do
    trial(profile,{name="zero Mana normal diagnostic",mana=0,diagnostic=true})
    trial(profile,{name="zero Mana full refresh diagnostic",mana=0,diagnostic=true,fullReset=true})
   end
  end)
 end)
 local function progression(profile,seed,lane)
  local C=setmetatable({SCENARIO="game",WORLD=setmetatable({power=lane.mana,attackers=lane.mobs,distance=lane.distance,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
  local L=loop.new(C);local H=L.us;local hk=H.Hekili;local t=install(H,profile)
  t.interrupts.value=true;t.interrupts.separate=false
  t.mode.value=lane.mobs>=3 and "aoe" or "single"
  local sp=assert(hk.DB.profile.specs[hk.State.spec.id]);if lane.mobs>=3 then sp.aoe=3 end
  hk:SettingsChanged()
  local trace={};local installed=false;local observed=0
  local r=loop.run(L,seed,{duration=45,on=function(w,_,time)
   if time>=loop.PULL and hk.State.active_enemies>=lane.mobs then observed=observed+1 end
   if installed then return end;installed=true
   local press=w.W.press
   w.W.press=function(e,key,p)
    local actual=e.power
    local rec=hk.Engine.Output.Primary.recs[1]
    local delay=rec and rec.delay
    local floor=rec and rec.floors and rec.floors.mana
    local selected=rec and rec.actionName
    local good,why=press(e,key,p)
    if e==w.us and w.W.t>=loop.PULL then
     if good then trace[#trace+1]=key
     else
      print("FROST_AOE_REFUSAL",profile,seed,lane.name,w.W.t,key,tostring(why),actual,p.cost,
       tostring(selected),tostring(delay),tostring(floor),hk.State.mana.actual,hk.State.mana.lo)
     end
    end
    return good,why
   end
  end},{{H=H}})
  assert.are.equal(0,r.errors);assert.are.equal(0,r.raises);assert.is_true(observed>0,"actual target-count observation")
  local raw=0;for _,n in pairs(r.refused or {}) do raw=raw+n end
  local p=r.pressedBy or {};local offensive=(p.frostbolt or 0)+(p.fireball or 0)+(p.ice_lance or 0)+(p.blizzard or 0)+(p.cone_of_cold or 0)
  print("FROST_INTERRUPT_PROGRESS",profile,seed,lane.name,r.presses,offensive,raw,r.us.power)
  assert.are.equal(0,p.counterspell or 0)
  if profile~="shipped" then assert.is_true(offensive>0,"ordinary fallback exercised") end
  return {trace=trace,counts=p,mana=r.us.power,raw=raw}
 end
 describe("Frost no-cast matched ordinary progression",function()
  for _,seed in ipairs({30417,30503,30509}) do
   for _,lane in ipairs({
    {name="ST",mana=6348,mobs=1,distance=25},
    {name="manual AoE",mana=6348,mobs=3,distance=4},
   }) do
    it(seed.." "..lane.name,function()
     local a,b=progression("current",seed,lane),progression("candidate",seed,lane)
     progression("shipped",seed,lane)
     assert.are.same(a,b,"unchanged ordinary priority including raw refusals")
     assert.are.equal(0,a.raw,"protected baseline raw refusal")
     assert.are.equal(0,b.raw,"candidate raw refusal")
    end)
   end
  end
 end)
end
