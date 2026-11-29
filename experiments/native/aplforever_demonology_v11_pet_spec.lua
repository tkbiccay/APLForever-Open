-- Complete stored Demonology v1.1: targeted precombat recovery, exact DEMO-006 rollback preserved.
local loop=require("Game.harness.loop")
local M=require("Forever.helpers.warlock_world")
local stock=assert(M.Demonology)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path) local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s end
local old=read("roles/Warlock/Current/APL_Warlock_Demonology_DPS_v1.0_ReportedWorking.txt")
local new=read("roles/Warlock/Candidates/APL_Warlock_Demonology_v1.1_Draft.txt")
local expected="actions.precombat=summon_imp,if=action.summon_imp.known&!pet.alive&!buff.burning_shadow.up&!buff.fel_stamina.up&!buff.touch_of_fire.up&!buff.fel_energy.up&!action.summon_imp.executing&mana.lo>=action.summon_imp.cost+action.shadow_bolt.cost+action.immolate.cost+action.corruption.cost+action.bane_of_agony.cost\n"..old:gsub("^actions%.precombat=immolate","actions.precombat+=/immolate")
expected=expected:gsub("active_enemies<3&%(target%.is_boss|settings%.assigned_curse='weakness'%)","active_enemies<3&target.is_boss")
expected=expected:gsub("actions%.curses=curse_of_the_elements[^\n]*\nactions%.curses%+=/curse_of_recklessness[^\n]*\nactions%.curses%+=/curse_of_weakness[^\n]*","actions.curses=curse_of_the_elements,focus=2,if=action.curse_of_the_elements.known&!debuff.curse_of_the_elements.up&!debuff.curse_of_recklessness.up&!debuff.curse_of_weakness.up&!debuff.curse_of_tongues.up&!debuff.curse_of_exhaustion.up")
assert.are.equal(expected,new)
assert.is_nil(new:find("settings.",1,true))
assert.is_nil(new:find("life_tap",1,true))
local offense={shadow_bolt=true,searing_pain=true,immolate=true,corruption=true,bane_of_agony=true,bane_of_doom=true,soul_fire=true,rain_of_fire=true}
local function trial(profile,seed,lane)
 local initial=stock.WORLD.max*(lane=="absent-low" and 0.25 or 1)
 local absent=lane=="absent" or lane=="absent-low"
 local pet={}
 for k,v in pairs(stock.WORLD.pet) do pet[k]=v end
 pet.up=lane=="healthy"
 local C=setmetatable({WORLD=setmetatable({power=initial,distance=25,mobHealth=1e9,pet=pet,
 -- Pre-existing sacrifice must be present BEFORE the first recommendation.
 buffs=not absent and {{18791,7200}} or {},
 script=function(W,e)
  if absent then
   -- No sacrificed aura and no demon at initialisation. Source summon
   -- completion/effect and pet events are unchanged; no pet damage model.
   e.health,e.healthMax=1e9,1e9;e.demon=nil
  else
   stock.WORLD.script(W,e)
   if lane=="sacrificed" then e.demon=nil end
  end
  W.moveTo(e,25)
 end},{__index=stock.WORLD}),OBSERVE=setmetatable({plainPower={[0]="ooc"},powerMax=true},{__index=stock.OBSERVE})},{__index=stock})
 -- Trace the very first press via the resolver, before the post-press hook.
 function C.resolve(key,H,e)
  local p=stock.resolve(key,H,e)
  if key=="summon_imp" then
   local S=H.Hekili.State
   print("DEMO_PET_FIRST_RESOLVE",profile,seed,lane,tostring(e and e.auras[18791]~=nil),e and e.power or -1,S.mana.lo,p.cost,tostring(S.buff.touch_of_fire.up),tostring(S.buff.demonic_sacrifice.up),S.action.shadow_bolt.cost,S.action.immolate.cost,S.action.corruption.cost,S.action.bane_of_agony.cost)
  end
  return p
 end
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Warlock_Demonology","APLForever-DEMO-Pet-"..profile,profile=="working" and old or new,C.PACK)
  for _,k in ipairs({"precombat","default","banes","curses","brand","aoe","cooldowns"}) do assert.is_table(lists[k]) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 assert.is_true(H.Hekili.State:IsKnown("summon_imp"))
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local v={raw=0,short=0,summon=0,afterPull=0,petUp=0,actual=0,tap=0,follow=0}
 local installed=false
 local rr=loop.run(L,seed,{duration=60,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local left=(e.castUntil or 0)-w.W.t
   local settled=not e.hardSpell and not e.channel
   if e==w.us and key=="summon_imp" then
    local S=H.Hekili.State
    print("DEMO_PET_SUMMON_OBS",profile,seed,lane,w.W.t,pre,p.cost,S.mana.lo,tostring(S.buff.touch_of_fire.up),tostring(S.buff.demonic_sacrifice.up),tostring(e.auras[18791]~=nil))
   end
   local ok,why=press(e,key,p)
   if e==w.us then
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1 end
    if not ok then v.raw=v.raw+1;print("DEMO_PET_REFUSAL",profile,seed,lane,w.W.t,key,why,pre,p.cost,string.format("%.17g",left),tostring(settled)) end
    if key=="summon_imp" and w.W.t>=loop.PULL then v.afterPull=v.afterPull+1 end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-initial)<1e-6)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 local keys={};for k,ids in pairs(C.IDS) do for _,id in ipairs(ids) do keys[id]=k end end
 local arrived=false
 for _,ev in ipairs(rr.W.truth) do
  if ev.src==rr.us then
   local k=keys[ev.spell]
   if ev.kind=="cast" and k=="summon_imp" then v.summon=v.summon+1 end
   if ev.kind=="pet" and ev.up then v.petUp=v.petUp+1;arrived=true end
   if ev.kind=="cast" and k=="life_tap" then v.tap=v.tap+1 end
   if ev.kind=="cast" and offense[k] and ev.t>=loop.PULL then v.actual=v.actual+1;if arrived then v.follow=v.follow+1 end end
  end
 end
 v.raw=raw;v.mana=rr.us.power;v.counts=rr.pressedBy
 v.endPet=rr.us.pet.up
 print("DEMO_PET_WORLD",profile,seed,lane,v.summon,v.petUp,v.afterPull,v.actual,v.follow,v.raw,v.short,v.tap,v.mana,tostring(v.endPet))
 if profile=="candidate" then
  assert.are.equal(0,v.tap);assert.are.equal(0,v.afterPull);assert.are.equal(0,v.short)
  assert.is_true(v.actual>=3,"post-upkeep progression")
 end
 return v
end
describe("Demonology v1.1 stored full APL pet restoration",function()
 for _,seed in ipairs({94511,94521,94533}) do
  for _,lane in ipairs({"healthy","sacrificed","absent","absent-low"}) do
   it(seed.." "..lane,function()
    local a=trial("shipped",seed,lane)
    local b=trial("working",seed,lane)
    local c=trial("candidate",seed,lane)
    print("DEMO_PET_MATCH",seed,lane,b.summon,c.summon,b.actual,c.actual,b.raw,c.raw,b.mana,c.mana)
    assert.is_true(c.raw<=b.raw,"no new raw refusals")
    if lane=="absent" then
     assert.are.equal(0,b.summon);assert.are.equal(1,c.summon)
     assert.is_true(c.endPet);assert.is_true(c.petUp>=1);assert.is_true(c.follow>=3)
    else
     assert.are.equal(0,c.summon,"no unwanted summon")
     assert.are.same(b.counts,c.counts);assert.are.equal(b.mana,c.mana)
    end
   end)
  end
 end
end)

-- F1 source-native client observations, not completed casts. Use actual
-- known-rank fixture at low levels; no synthetic level-60 damage claim.
describe("Demonology v1.1 low-kit and intentional sacrifice controls",function()
 local headless=require("Game.harness.headless")
 local ws=require("Forever.helpers.wowsims")
 local learn=ws.learn("WARLOCK")
 assert.are.equal(1,learn[688]);assert.are.equal(20,learn[440892])
 local function client(level,pet,sacrifice,mana,boss,curse,profile,clock)
  local C=stock
  if level<60 then
   C=ws.content(C,{pack=C.PACK,level=level,learn=learn,talents=ws.header("warlock_demonology").talents,race=ws.race("warlock_demonology")})
  end
  local ch=C.character()
  -- Explicit synthetic pool in F1; the cost model, not real levelling gear.
  ch.power.value=mana
  local H=headless.new({character=ch,pack=C.PACK,now=clock or 1000})
  assert.are.same({},H.loadErrors)
  local lists,warnings=H.Hekili:ImportSimcAPL("Warlock_Demonology","APLForever-DEMO-Boundary",profile=="working" and old or new,C.PACK)
  assert.is_table(lists.default)
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  local t=H.Hekili.DB.profile.toggles
  t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
  t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
  t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
  H.ctl.distance.target=25;H.ctl.inRange.target=true
  H.ctl.level.target=boss and -1 or level
  H.ctl.exists.pet=pet;H.ctl.dead.pet=false
  local function aura(id)
   return {name="Aura "..id,icon=0,spellId=id,applications=1,duration=120,expirationTime=H.ctl.now+120,sourceUnit="player",isFromPlayerOrPlayerPet=true}
  end
  if sacrifice then H.ctl.auras.player.HELPFUL={aura(sacrifice)} end
  if boss then
   -- Existing Brand and Bane remove earlier-priority maintenance from
   -- this decision. They are explicit input auras, not fabricated outcomes.
   H.ctl.auras.target.HARMFUL={aura(1293696),aura(980)}
   if curse then table.insert(H.ctl.auras.target.HARMFUL,aura(curse)) end
  end
  H.Fire("PLAYER_TARGET_CHANGED");H.Fire("UNIT_AURA","player");H.Fire("UNIT_AURA","target");H.Fire("UNIT_PET","player")
  if boss then H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED") end
  H.Fire("UNIT_POWER_FREQUENT","player","MANA");H.Fire("SPELL_UPDATE_USABLE");H.Fire("SPELL_UPDATE_COOLDOWN")
  assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end))
  local S=H.Hekili.State
  local seen={}
  local now=H.ctl.now
  for i=1,3 do
   now=now+0.2
   local ok,err=headless.cycle(H,now);assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
   local entry=rawget(S.pet,"imp")
   print("DEMO_PET_CLOCK",level,clock or 1000,i,now,tostring(H.ctl.exists.pet),tostring(entry and rawget(entry,"expires")),tostring(entry and rawget(entry,"spell")),tostring(S.action.summon_imp.lastCast),tostring(S.action.summon_imp.executing),tostring(S.pet.up))
   local o=H.Hekili.Engine.Output.Primary
   local rec=o.count>0 and o.recs[1]
   seen[i]=rec and rec.actionName or "NO_ACTION"
   local n=0;for j=1,o.count do if o.recs[j].actionName=="summon_imp" then n=n+1 end end
   assert.is_true(n<=1,"no duplicate predicted summon")
   print("DEMO_V11_F1",level,tostring(pet),sacrifice or 0,mana,tostring(boss),curse or 0,profile,i,seen[i],S.mana.lo,tostring(S:IsKnown("curse_of_the_elements")))
  end
  return seen
 end
 for _,level in ipairs({1,4,8}) do
  it("L"..level.." low kit absent/healthy",function()
   local a=client(level,false,nil,6121,false,nil,"candidate")
   local b=client(level,true,nil,6121,false,nil,"candidate")
   for i=1,3 do assert.are.equal("summon_imp",a[i]);assert.is_true(b[i]~="summon_imp") end
  end)
 end
 for _,level in ipairs({1,4,8,60}) do
  it("independent late clock absent pet L"..level,function()
   local a=client(level,false,nil,6121,false,nil,"candidate",7200)
   for i=1,3 do assert.are.equal("summon_imp",a[i],"clock origin must not change recovery") end
  end)
 end
 for _,id in ipairs({18789,18790,18791,18792}) do
  it("explicit sacrifice "..id,function()
   local a=client(60,false,id,6121,false,nil,"candidate")
   for i=1,3 do assert.is_true(a[i]~="summon_imp") end
  end)
 end
 it("zero Mana does not recommend a summon",function()
  local a=client(60,false,nil,0,false,nil,"candidate")
  for i=1,3 do assert.is_true(a[i]~="summon_imp") end
 end)
 for _,id in ipairs({0,440892,704,702,1714,18223}) do
  it("boss curse policy existing "..id,function()
   local a=client(60,true,nil,6121,true,id~=0 and id or nil,"candidate")
   for i=1,3 do
    if id==0 then assert.are.equal("curse_of_the_elements",a[i])
    else assert.is_true(a[i]~="curse_of_the_elements","must preserve observed curse") end
   end
  end)
 end
end)
