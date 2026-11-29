-- Independent Affliction pet intent test, unmodified released dependencies.
local loop=require("Game.harness.loop")
local headless=require("Game.harness.headless")
local stock=require("Forever.helpers.warlock_world").Affliction
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path) local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s end
local apl={current=read("roles/Warlock/Current/APL_Warlock_Affliction_DPS_v1.0_Draft.txt"),latest=read("roles/Warlock/Candidates/APL_Warlock_Affliction_v1.1_Draft.txt"),candidate=read("roles/Warlock/Candidates/APL_Warlock_Affliction_v1.2_Draft.txt")}
local oldLine="actions.precombat=summon_imp,if=action.summon_imp.known&!pet.up"
local newLine="actions.precombat=summon_imp,if=action.summon_imp.known&!pet.alive&!buff.burning_shadow.up&!buff.fel_stamina.up&!buff.touch_of_fire.up&!buff.fel_energy.up&!action.summon_imp.executing&mana.lo>=action.summon_imp.cost+action.shadow_bolt.cost+action.corruption.cost+action.bane_of_agony.cost"
assert.are.equal(oldLine,apl.current:sub(1,#oldLine))
assert.are.equal(newLine..apl.current:sub(#oldLine+1),apl.candidate)
-- Test-only full-string ablations; never alter stored APL or upstream.
local reserve="&mana.lo>=action.summon_imp.cost+action.shadow_bolt.cost+action.corruption.cost+action.bane_of_agony.cost"
assert.are.equal(reserve,newLine:sub(-#reserve))
apl.no_reserve=newLine:sub(1,-#reserve-1)..apl.current:sub(#oldLine+1)
apl.old_presence=newLine:gsub("!pet%.alive","!pet.up")..apl.current:sub(#oldLine+1)
apl.sacrifice_only=oldLine.."&!buff.burning_shadow.up&!buff.fel_stamina.up&!buff.touch_of_fire.up&!buff.fel_energy.up"..apl.current:sub(#oldLine+1)
local function install(H,profile,C)
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Warlock_Affliction","APLForever-Aff-Pet-"..profile,apl[profile],C.PACK)
  for _,k in ipairs({"precombat","default","boss_curse","major_cooldowns","minor_cooldowns","aoe","upkeep","final_fallback"}) do assert.is_table(lists[k]) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  local pack=H.Hekili.DB.profile.packs[C.PACK];pack.lists=lists;pack.builtIn=false
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
end
local function observe(profile,level,clock,pet,sacrifice,mana)
 local C=stock
 if level<60 then
  local ws=require("Forever.helpers.wowsims")
  local learn=ws.learn("WARLOCK");assert.are.equal(1,learn[688])
  C=ws.content(C,{pack=C.PACK,level=level,learn=learn,talents=ws.header("warlock_affliction").talents,race=ws.race("warlock_affliction")})
 end
 local ch=C.character();ch.power.value=mana
 local H=headless.new({character=ch,pack=C.PACK,now=clock})
 install(H,profile,C)
 H.ctl.distance.target=25;H.ctl.inRange.target=true
 H.ctl.exists.pet=pet;H.ctl.dead.pet=false
 if sacrifice then H.ctl.auras.player.HELPFUL={{name="Aura "..sacrifice,icon=0,spellId=sacrifice,applications=1,duration=7200,expirationTime=clock+7200,sourceUnit="player",isFromPlayerOrPlayerPet=true}} end
 H.Fire("PLAYER_TARGET_CHANGED");H.Fire("UNIT_AURA","player");H.Fire("UNIT_PET","player")
 H.Fire("UNIT_POWER_FREQUENT","player","MANA");H.Fire("SPELL_UPDATE_USABLE");H.Fire("SPELL_UPDATE_COOLDOWN")
 assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end))
 local out={};local now=H.ctl.now
 for i=1,3 do
  now=now+0.2;local ok,err=headless.cycle(H,now);assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
  local o=H.Hekili.Engine.Output.Primary;local rec=o.count>0 and o.recs[1];out[i]=rec and rec.actionName or "NO_ACTION"
  local n=0;for j=1,o.count do if o.recs[j].actionName=="summon_imp" then n=n+1 end end
  if profile=="candidate" then assert.is_true(n<=1,"duplicate forecast summon") end
  print("AFF_PET_F1",profile,level,clock,tostring(pet),sacrifice or 0,mana,i,out[i],n,H.Hekili.State.mana.lo)
 end
 return out
end
describe("Affliction pet intent, actual released custom priority",function()
 for _,clock in ipairs({1000,7200}) do
  for _,level in ipairs({1,8,60}) do
   it("absent and living at "..clock.." L"..level,function()
    for _,pet in ipairs({false,true}) do
     for _,profile in ipairs({"shipped","current","latest"}) do observe(profile,level,clock,pet,nil,6311) end
     local c=observe("candidate",level,clock,pet,nil,6311)
     for i=1,3 do if pet then assert.is_true(c[i]~="summon_imp") else assert.are.equal("summon_imp",c[i]) end end
    end
   end)
  end
  for _,id in ipairs({18789,18790,18791,18792}) do
   it("intentional sacrifice "..id.." at "..clock,function()
    local old=observe("current",60,clock,false,id,6311)
    observe("latest",60,clock,false,id,6311);observe("shipped",60,clock,false,id,6311)
    local c=observe("candidate",60,clock,false,id,6311)
    for i=1,3 do assert.is_true(c[i]~="summon_imp") end
    if clock==7200 then assert.are.equal("summon_imp",old[1],"must reproduce unwanted old summon") end
   end)
  end
  it("low mana "..clock,function()
   for _,profile in ipairs({"shipped","current","latest"}) do observe(profile,60,clock,false,nil,0) end
   local c=observe("candidate",60,clock,false,nil,0);for i=1,3 do assert.is_true(c[i]~="summon_imp") end
  end)
 end
end)
-- Native closed-loop comparisons: actual pet arrival/aura events, not first icons.
local offense={shadow_bolt=true,searing_pain=true,immolate=true,corruption=true,bane_of_agony=true,bane_of_doom=true,siphon_life=true,wrack=true,rain_of_fire=true}
local function trial(profile,seed,lane,rawLogin)
 local initial=stock.WORLD.max*(lane=="low" and 0.25 or 1)
 local pet={};for k,v in pairs(stock.WORLD.pet) do pet[k]=v end
 pet.up=lane=="healthy"
 local C=setmetatable({WORLD=setmetatable({power=initial,distance=25,mobHealth=1e9,pet=pet,buffs=lane=="sacrificed" and {{18789,7200}} or {},
 script=function(W,e)
  if lane=="sacrificed" then stock.WORLD.script(W,e)
  else e.health,e.healthMax=1e9,1e9;e.demon=lane=="healthy" and "imp" or nil end
  W.moveTo(e,25)
 end},{__index=stock.WORLD}),OBSERVE=setmetatable({plainPower={[0]="ooc"},powerMax=true},{__index=stock.OBSERVE})},{__index=stock})
 local L=loop.new(C);local H=L.us;install(H,profile,C)
 -- Source loop resets oracle state before resolve; driver may still hold a
 -- forecast, so record both distinctly and never use either to drive truth.
 local first=true
 local loginTrace={}
 function C.resolve(key,oracle,e)
  if first then
   first=false
   local function show(label,I)
    local S=I.Hekili.State
    print("AFF_PET_FIRST",profile,seed,lane,label,key,tostring(I.ctl.exists.pet),tostring(S.pet.up),tostring(S.pet.alive),tostring(S.buff.burning_shadow.up),tostring(S.buff.fel_stamina.up),tostring(S.buff.touch_of_fire.up),tostring(S.buff.fel_energy.up),tostring(S.action.summon_imp.executing),S.mana.lo,S.action.summon_imp.cost,S.action.shadow_bolt.cost,S.action.corruption.cost,S.action.bane_of_agony.cost,tostring(e.auras[18789]~=nil),e.power)
   end
   show("oracle-reset",oracle);show("driver-forecast",H)
   loginTrace={mana=oracle.Hekili.State.mana.lo,raw=oracle.ctl.power[0],truth=e.power}
   print("AFF_PET_LOGIN",profile,seed,lane,tostring(rawLogin==true),loginTrace.raw,loginTrace.mana,loginTrace.truth,oracle.ctl.powerMax[0])
   if not rawLogin then
    assert.is_true(math.abs((loginTrace.raw or -1)-loginTrace.truth)<1e-6,"plain precombat API must match truth before first press")
    assert.is_true(math.abs(loginTrace.mana-loginTrace.truth)<1e-6,"precombat lower bound must reflect actual readable Mana")
   end
  end
  return stock.resolve(key,oracle,e)
 end
 local v={raw=0,short=0,summon=0,afterPull=0,petUp=0,actual=0,tap=0,follow=0}
 local installed=false
 -- The released observer initialises cur from res0 (secondary resources),
 -- not power0 (primary), so a full primary pool with no regen event can
 -- emit a zero login read. Give the independent scenario a real zero-delta
 -- login snapshot through the public world event/observer path, for EVERY
 -- comparator. Not a resource gain or direct Belief override. Raw control
 -- deliberately omits this snapshot. No upstream source files changed.
 local observer=require("Game.harness.observer")
 local originalNew=observer.new
 local snapshot
 if not rawLogin then
  observer.new=function(W,k)
   if not snapshot then
    local e=W.ents[1]
    assert.are.equal(0,W.t);assert.are.equal(initial,e.power)
    snapshot=W.emit({kind="gain",src=e,pt=0,rage=0})
    assert.are.equal(initial,snapshot.power);assert.are.equal(initial,e.power)
    print("AFF_PET_LOGIN_SNAPSHOT",profile,seed,lane,snapshot.t,snapshot.rage,snapshot.power)
   end
   return originalNew(W,k)
  end
 end
 local okRun,rr=pcall(loop.run,L,seed,{duration=60,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt);local ok,why=press(e,key,p)
   if e==w.us then
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1 end
    if not ok then print("AFF_PET_REFUSAL",profile,seed,lane,key,why,pre,p.cost) end
    if key=="summon_imp" and w.W.t>=loop.PULL then v.afterPull=v.afterPull+1 end
   end
   return ok,why
  end
 end},{{H=H}})
 observer.new=originalNew
 assert.is_true(okRun,tostring(rr))
 if not rawLogin then assert.is_table(snapshot) end
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-initial)<1e-6)
 for _,n in pairs(rr.refused or {}) do v.raw=v.raw+n end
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
 v.mana=rr.us.power;v.counts=rr.pressedBy;v.endPet=rr.us.pet.up;v.login=loginTrace
 v.sacrifice=rr.us.auras[18789]~=nil
 print("AFF_PET_F3",profile,seed,lane,v.summon,v.petUp,v.afterPull,v.actual,v.follow,v.raw,v.short,v.tap,v.mana,tostring(v.endPet),tostring(v.sacrifice))
 return v
end
describe("Affliction complete native pet-intent comparisons",function()
 for _,seed in ipairs({94711,94721,94733}) do
  for _,lane in ipairs({"healthy","sacrificed","absent","low"}) do
   it(seed.." "..lane,function()
    trial("shipped",seed,lane);local b=trial("current",seed,lane);trial("latest",seed,lane);local c=trial("candidate",seed,lane)
    assert.are.equal(0,c.tap);assert.are.equal(0,c.afterPull);assert.are.equal(0,c.short)
    assert.is_true(c.raw<=b.raw,"no additional refusals")
    assert.is_true(c.actual>=3,"post-upkeep progression")
    if lane=="absent" then assert.are.equal(1,c.summon);assert.is_true(c.endPet);assert.is_true(c.petUp>=1);assert.is_true(c.follow>=3)
    else
     assert.are.equal(0,c.summon,"no unwanted summon")
     if lane=="sacrificed" then assert.is_true(c.sacrifice,"intentional sacrifice retained") end
     if lane=="healthy" then assert.are.same(b.counts,c.counts);assert.are.equal(b.mana,c.mana) end
    end
   end)
  end
 end
end)

-- Keep all original strict gates. Ablation outcomes are diagnostic, not a
-- waiver, and do not alter production selection. Three distinct axes:
-- reserve alone, permanent presence alone, both absent (sacrifice only).
describe("Affliction failed-first causal ablation",function()
 for _,lane in ipairs({"absent","sacrificed","healthy","low"}) do
  it("compare guard variants "..lane,function()
   for _,profile in ipairs({"no_reserve","old_presence","sacrifice_only"}) do
    local v=trial(profile,94711,lane,true)
    print("AFF_PET_ABLATION",profile,lane,v.summon,v.petUp,v.actual,v.follow,v.raw,v.short,v.mana,tostring(v.sacrifice))
   end
  end)
 end
end)

-- Independent counterfactual: same candidate and world without the valid
-- login snapshot must still reproduce the conservative reserve miss.
describe("Affliction raw released observer limitation",function()
 it("full Mana with missing initial plain read",function()
  local a=trial("current",94711,"absent",true)
  local b=trial("candidate",94711,"absent",true)
  assert.are.equal(1,a.summon);assert.are.equal(0,b.summon)
  assert.are.equal(6311,b.login.truth);assert.are.equal(1373,b.login.mana)
  assert.are.equal(0,b.raw);assert.are.equal(0,b.short)
  assert.is_true(b.actual>=3)
 end)
end)
