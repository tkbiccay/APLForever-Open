-- F1 interrupt recommendations and F3 no-cast progression only.
-- The proposed complete text is an in-memory hypothesis, not a published APL.
return function(describe,it,assert)
 local headless=require("Game.harness.headless")
 local loop=require("Game.harness.loop")
 local gate=require("Forever.helpers.protection_gate")
 local warrior=require("Forever.helpers.warrior_world")
 local root=assert(os.getenv("APLFOREVER_ROOT"))
 local function read(path)
  local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
 end
 local profiles={
  current=read("roles/Warrior/Current/APL_Warrior_Protection_Tank_v1.0_PendingInGame.txt"),
  latest=read("roles/Warrior/Candidates/APL_Warrior_Protection_v1.1_Draft.txt"),
 }
 local anchor="actions+=/battle_shout,if=!buff.battle_shout.up&rage.lo>=action.battle_shout.cost&(!buff.revenge_usable.up|rage.lo>=action.battle_shout.cost+action.revenge.cost)"
 local i,j=profiles.latest:find(anchor,1,true);assert.is_number(i)
 -- Preserve existing stance and routine mitigation priorities. Neither
 -- interrupt requires a stance change, and both trigger the ordinary GCD.
 profiles.proposed=profiles.latest:sub(1,i-1)..
 "actions+=/call_action_list,name=interrupts,if=toggle.interrupts&combat>0\n"..profiles.latest:sub(i)..
 "\nactions.interrupts=pummel,if=action.pummel.known&toggle.interrupts&combat>0&target.casting&target.within5&buff.berserker_stance.up&rage.lo>=action.pummel.cost\n"..
 "actions.interrupts+=/shield_bash,if=action.shield_bash.known&toggle.interrupts&combat>0&target.casting&target.within5&(buff.battle_stance.up|buff.defensive_stance.up)&rage.lo>=action.shield_bash.cost\n"
 local function install(H,C,profile)
  local hk=H.Hekili
  assert.are.same({},H.loadErrors);assert.are.same({},hk.Class.loadErrors or {})
  if profile~="shipped" then
   local lists,warnings=hk:ImportSimcAPL("Warrior_Protection","ProtectionInterrupt-"..profile,profiles[profile],C.PACK)
   assert.is_table(lists.default);assert.is_table(lists.survival);assert.is_table(lists.overflow)
   if profile=="proposed" then assert.is_table(lists.interrupts) end
   assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
   assert.is_falsy((warnings or ""):find("Unknown key",1,true))
   hk.DB.profile.packs[C.PACK].lists=lists;hk:LoadScripts();hk:ReviewPacks()
   for k in pairs(lists) do assert.is_true(hk:IsListActive(C.PACK,k),k) end
  end
  assert.are.same({},H.errors)
  local t=hk.DB.profile.toggles
  t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
  t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
  t.defensives.value=false;t.movement.value=false;t.interrupts.value=false
  t.potions.value=false;t.potions.override=false;t.mode.value="single"
  return t
 end
 local function isInterrupt(k) return k=="shield_bash" or k=="pummel" end
 local function trial(profile,case)
  local C=gate.content(60)
  local char=C.character()
  char.form=case.form or 2
  local initial=case.warm and 60 or (case.rage or 60)
  char.power={type=1,token="RAGE",max=100,value=initial}
  if case.noShield then
   local two=warrior.character()
   char.items=two.items;char.speed=two.speed;char.meleeHaste=0
  end
  if case.untrained then
   local ids={[72]=true,[1671]=true,[1672]=true,[6552]=true,[6554]=true}
   for i=#char.known,1,-1 do if ids[char.known[i]] then table.remove(char.known,i) end end
  end
  local H=headless.new({character=char,pack=C.PACK})
  local hk=H.Hekili;local t=install(H,C,profile)
  t.interrupts.value=not case.off;t.interrupts.separate=not case.inline
  H.ctl.exists.target=true;H.ctl.inRange.target=true
  H.ctl.distance.target=case.distance or 4;H.ctl.power[1]=initial
  H.Fire("PLAYER_TARGET_CHANGED");H.Fire("UNIT_POWER_UPDATE","player","RAGE");H.Fire("SPELL_UPDATE_USABLE")
  H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED");H.Fire("UNIT_POWER_UPDATE","player","RAGE")
  local function startCast()
   H.ctl.targetCast={bar=42,channel=false}
   H.Fire("UNIT_SPELLCAST_START","target",nil,nil,42)
   H.Fire(case.uninterruptible and "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" or "UNIT_SPELLCAST_INTERRUPTIBLE","target")
  end
  if not case.nocast and not case.warm then startCast() end
  local phase=0;local rows={}
  for _,display in ipairs({"Primary","Interrupts"}) do
   assert.is_true(hk.Engine.Subscribe(display,function()
    local S=hk.State;local o=hk.Engine.Output[display];local rec=o and o.count>0 and o.recs[1]
    local api,lo=S.UnitPower("player",1)
    local row={phase=phase,display=display,key=rec and rec.actionName or "NO_ACTION",
     api=api,lo=lo or api,cached=S.rage.actual,cachedLo=S.rage.actual_lo,
     delay=rec and rec.delay or -1,cost=rec and rec.cost or -1,
     floor=rec and rec.floors and rec.floors.rage or -1}
    rows[#rows+1]=row
    print("PROT_INTERRUPT_PICK",profile,case.name,phase,display,row.key,row.api,row.lo,row.cached,row.cachedLo,row.delay,row.cost,row.floor)
   end))
  end
  local start=H.ctl.now
  for k=1,(case.warm and 8 or 6) do
   phase=k
   if case.warm and k==3 then H.ctl.power[1]=0;H.Fire("UNIT_POWER_UPDATE","player","RAGE");startCast() end
   local ok,err=headless.cycle(H,start+k*0.4)
   assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
  end
  -- Full reset only AFTER the entire observation sequence, to avoid masking
  -- partial-reset staleness or changing the warm transition.
  hk.State.reset("Primary",true)
  local S=hk.State
  assert.are.equal(100013,S.spec.id,"actual Protection specialization")
  assert.are.equal(char.form==2,S.buff.defensive_stance.up)
  assert.are.equal(char.form==3,S.buff.berserker_stance.up)
  assert.are.equal(char.form==1,S.buff.battle_stance.up)
  assert.are.equal(not case.nocast,S.debuff.casting.up,"actual target-cast observation")
  if case.uninterruptible then assert.are.equal(1,S.debuff.casting.v2) end
  if profile=="proposed" and case.expected then
   assert.is_true(S.action[case.expected].known,"positive trained interrupt")
   assert.is_true(S.target.within5,"positive melee observation")
  end
  if profile~="shipped" then
   if case.untrained then assert.is_false(S.action.shield_bash.known);assert.is_false(S.action.pummel.known) end
   if case.noShield then assert.is_false(S.action.shield_bash.known) end
  end
  if case.rage==0 or case.warm then
   local observed,lo=S.UnitPower("player",1)
   assert.are.equal(0,observed);assert.are.equal(0,lo or observed)
  end
  local found={Primary={},Interrupts={}}
  for _,row in ipairs(rows) do
   if isInterrupt(row.key) and (not case.warm or row.phase>=3) then
    found[row.display][row.key]=true
   end
  end
  return found
 end
 describe("Protection interrupt native functional opportunity and negatives",function()
  for _,case in ipairs({
   {name="defensive separate",expected="shield_bash"},
   {name="defensive inline",inline=true,expected="shield_bash"},
   {name="battle separate",form=1,expected="shield_bash"},
   {name="berserker separate",form=3,expected="pummel"},
   {name="toggle OFF",off=true},
   {name="no cast",nocast=true},
   {name="uninterruptible",uninterruptible=true},
   {name="no shield",noShield=true},
   {name="out of melee",distance=30},
   {name="untrained",untrained=true},
   {name="cold zero Rage",rage=0},
   {name="warm zero Rage",warm=true},
   {name="cold zero Rage inline",rage=0,inline=true},
   {name="warm zero Rage inline",warm=true,inline=true},
  }) do
   it(case.name,function()
    local a=trial("current",case)
    local b=trial("latest",case)
    local c=trial("proposed",case)
    local d=trial("shipped",case)
    assert.are.same({Primary={},Interrupts={}},a)
    assert.are.same(a,b)
    local expected={Primary={},Interrupts={}}
    if case.expected then
     local display=case.inline and "Primary" or "Interrupts"
     expected[display][case.expected]=true
     assert.is_true(d[display][case.expected]==true,"shipped positive opportunity")
    end
    assert.are.same(expected,c,"actual proposed interrupt opportunity or suppression")
   end)
  end
 end)
 -- No incoming casts in the released Protection world: test ordinary
 -- accepted presses, stance and Shield Block continuity, not actual kicks/TPS.
 local function progression(profile,seed,lane)
  local C=gate.content(lane.level)
  C.WORLD=setmetatable({power=lane.rage,attackers=lane.mobs,mobHealth=1e9,
    mobDamage={1,2},mobPeriod=2.0},{__index=C.WORLD})
  local L=loop.new(C);local H=L.us;local hk=H.Hekili
  local t=install(H,C,profile)
  t.interrupts.value=true;t.interrupts.separate=false
  t.mode.value=lane.mobs>=3 and "aoe" or "single"
  if lane.mobs>=3 then assert(hk.DB.profile.specs[hk.State.spec.id]).aoe=3 end
  hk:SettingsChanged()
  local trace={};local installed=false
  local r=loop.run(L,seed,{duration=45,on=function(w)
   if installed then return end;installed=true
   local press=w.W.press
   w.W.press=function(e,key,p)
    local good,why=press(e,key,p)
    if e==w.us and w.W.t>=loop.PULL then
     if good then trace[#trace+1]=key
     else print("PROT_INTERRUPT_REFUSAL",profile,seed,lane.name,w.W.t,key,tostring(why),e.power,p.cost or 0) end
    end
    return good,why
   end
  end},{{H=H}})
  assert.are.equal(0,r.errors);assert.are.equal(0,r.raises)
  local raw=0;for _,count in pairs(r.refused or {}) do raw=raw+count end
  local counts=r.pressedBy or {};local core=0
  for _,key in ipairs({"sunder_armor","rend","revenge","shield_slam","thunder_clap","heroic_strike","cleave","victory_rush","bloodthirst","mortal_strike"}) do core=core+(counts[key] or 0) end
  print("PROT_INTERRUPT_PROGRESS",profile,seed,lane.name,r.presses,core,counts.shield_block or 0,raw,r.us.power,r.us.form)
  assert.are.equal(0,counts.pummel or 0);assert.are.equal(0,counts.shield_bash or 0)
  if profile~="shipped" then assert.is_true(core>0,"ordinary offence continuation missing") end
  return {trace=trace,counts=counts,raw=raw,rage=r.us.power,form=r.us.form}
 end
 describe("Protection interrupt no-cast parity",function()
  for _,seed in ipairs({30417,30503,30509}) do
   for _,lane in ipairs({
    {name="low Rage solo",rage=0,mobs=1,level=60},
    {name="manual pack",rage=60,mobs=3,level=60},
    {name="level 10 solo",rage=25,mobs=1,level=10},
   }) do
    it(seed.." "..lane.name,function()
     local a=progression("current",seed,lane)
     local b=progression("latest",seed,lane)
     local c=progression("proposed",seed,lane)
     progression("shipped",seed,lane)
     assert.are.same(b,c,"unchanged ordinary v1.1 mitigation and offence")
     assert.are.equal(0,c.raw,"proposed raw refusal")
    end)
   end
  end
 end)
end
