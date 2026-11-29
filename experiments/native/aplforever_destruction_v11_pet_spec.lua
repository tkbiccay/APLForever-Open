-- Independent Destruction pet-intent test; released dependencies read-only.
local loop=require("Game.harness.loop")
local headless=require("Game.harness.headless")
local stock=require("Forever.helpers.warlock_world").Destruction
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path) local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s end
local apl={current=read("roles/Warlock/Current/APL_Warlock_Destruction_DPS_v1.0_Draft.txt"),candidate=read("roles/Warlock/Candidates/APL_Warlock_Destruction_v1.1_Draft.txt")}
local oldLine="actions.precombat=summon_succubus,if=action.summon_succubus.known&!pet.up&!buff.demonic_sacrifice.up\nactions.precombat+=/summon_imp,if=action.summon_imp.known&!pet.up&!buff.demonic_sacrifice.up"
local newLine="actions.precombat=summon_succubus,if=action.summon_succubus.known&!pet.alive&!buff.demonic_sacrifice.up&!action.summon_succubus.executing&!action.summon_imp.executing&mana.lo>=action.summon_succubus.cost+action.immolate.cost+action.bane_of_agony.cost+action.corruption.cost+action.shadow_bolt.cost\nactions.precombat+=/summon_imp,if=action.summon_imp.known&!pet.alive&!buff.demonic_sacrifice.up&!action.summon_succubus.executing&!action.summon_imp.executing&mana.lo>=action.summon_imp.cost+action.immolate.cost+action.bane_of_agony.cost+action.corruption.cost+action.shadow_bolt.cost"
assert.are.equal(oldLine,apl.current:sub(1,#oldLine))
assert.are.equal(newLine..apl.current:sub(#oldLine+1),apl.candidate)
local function install(H,profile,C)
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Warlock_Destruction","APLForever-Destro-Pet-"..profile,apl[profile],C.PACK)
  for _,k in ipairs({"precombat","default","boss_curse","major_cooldowns","minor_cooldowns","aoe","upkeep","instant_burst","final_fallback"}) do assert.is_table(lists[k]) end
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

local function isSummon(k) return k=="summon_imp" or k=="summon_succubus" end
local function observe(profile,clock,pet,sacrifice,mana,level,shards)
 local C=stock
 if level then
  local ws=require("Forever.helpers.wowsims")
  local learn=ws.learn("WARLOCK")
  assert.are.equal(1,learn[688]);assert.are.equal(20,learn[712])
  C=ws.content(stock,{pack=stock.PACK,level=level,learn=learn,talents=ws.header("warlock_destruction").talents,race=ws.race("warlock_destruction")})
 end
 local ch=C.character();ch.power.value=mana
 local H=headless.new({character=ch,pack=C.PACK,now=clock})
 if shards~=nil then H.ctl.itemCount[6265]=shards end
 install(H,profile,C)
 H.ctl.distance.target=25;H.ctl.inRange.target=true
 H.ctl.exists.pet=pet;H.ctl.dead.pet=false
 if sacrifice then H.ctl.auras.player.HELPFUL={{name="Aura "..sacrifice,icon=0,spellId=sacrifice,applications=1,duration=7200,expirationTime=clock+7200,sourceUnit="player",isFromPlayerOrPlayerPet=true}} end
 H.Fire("PLAYER_TARGET_CHANGED");H.Fire("UNIT_AURA","player");H.Fire("UNIT_PET","player")
 H.Fire("UNIT_POWER_FREQUENT","player","MANA");H.Fire("SPELL_UPDATE_USABLE");H.Fire("SPELL_UPDATE_COOLDOWN")
 if level then
  H.Hekili.State.reset("Primary",true)
  local S=H.Hekili.State
  assert.is_true(S.action.summon_imp.known)
  assert.are.equal(level>=20,not not S.action.summon_succubus.known)
  assert.are.equal(shards,S.soul_shards)
  print("DEST_LEVEL_KIT",profile,level,clock,shards,S.mana.lo,tostring(S.action.summon_imp.known),tostring(S.action.summon_succubus.known),S.action.summon_imp.cost,S.action.summon_succubus.cost)
 end
 assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end))
 local out={};local now=H.ctl.now
 for i=1,3 do
  now=now+0.2;local ok,err=headless.cycle(H,now);assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
  local o=H.Hekili.Engine.Output.Primary;local rec=o.count>0 and o.recs[1];out[i]=rec and rec.actionName or "NO_ACTION"
  local n=0;for j=1,o.count do if isSummon(o.recs[j].actionName) then n=n+1 end end
  if profile=="candidate" then assert.is_true(n<=1,"duplicate forecast summon") end
  print("DEST_PET_F1",profile,clock,tostring(pet),sacrifice or 0,mana,i,out[i],n,tostring(H.Hekili.State.buff.demonic_sacrifice.up))
 end
 return out
end
describe("Destruction native current-client pet and sacrifice observations",function()
 for _,clock in ipairs({1000,7200}) do
  for _,id in ipairs({18789,18790,18791,18792}) do
   it("preserves sacrifice "..id.." at "..clock,function()
    for _,profile in ipairs({"shipped","current","candidate"}) do
     local x=observe(profile,clock,false,id,5323)
     if profile~="shipped" then for i=1,3 do assert.is_false(isSummon(x[i]),"alias must preserve actual sacrifice") end end
    end
   end)
  end
  it("healthy pet and no resource at "..clock,function()
   for _,profile in ipairs({"shipped","current","candidate"}) do
    local healthy=observe(profile,clock,true,nil,5323)
    local empty=observe(profile,clock,false,nil,0)
    if profile=="candidate" then for i=1,3 do assert.is_false(isSummon(healthy[i]));assert.is_false(isSummon(empty[i])) end end
   end
  end)
 end
end)
-- F1 rank/unlock isolation: retain source fixture's synthetic 5323 Mana pool,
-- not a claim about real low-level Mana/gear. Repeated icons, not casts.
describe("Destruction lower-level pet unlock and reagent boundary",function()
 for _,level in ipairs({1,19,20}) do
  for _,clock in ipairs({1000,7200}) do
   it("level "..level.." clock "..clock,function()
    for _,lane in ipairs({{false,0},{false,1},{true,1}}) do
     local living,shards=lane[1],lane[2]
     for _,profile in ipairs({"shipped","current","candidate"}) do
      local rec=observe(profile,clock,living,nil,5323,level,shards)
      for i=1,3 do
       if level<20 then assert.are_not.equal("summon_succubus",rec[i],"unlearned summon") end
       if profile=="candidate" then
        if living then assert.is_false(isSummon(rec[i]),"do not replace a living demon")
        else
         local want=(level>=20 and shards==1) and "summon_succubus" or "summon_imp"
         assert.are.equal(want,rec[i],"actual first recommendation with sufficient fixture Mana")
        end
       end
      end
     end
    end
   end)
  end
 end
end)
local offense={shadow_bolt=true,searing_pain=true,immolate=true,corruption=true,bane_of_agony=true,bane_of_doom=true,incinerate=true,conflagrate=true,shadowburn=true,rain_of_fire=true,soul_fire=true}
local function trial(profile,seed,lane,rawLogin)
 local sacrifice=tonumber(lane)
 local initial=stock.WORLD.max*(lane=="low" and 0.25 or 1)
 local shards=lane=="no_shard" and 0 or 32
 local pet={};for k,v in pairs(stock.WORLD.pet) do pet[k]=v end
 pet.up=lane=="healthy"
 local C=setmetatable({WORLD=setmetatable({power=initial,distance=25,mobHealth=1e9,pet=pet,bags={[6265]=shards},buffs=sacrifice and {{sacrifice,7200}} or {},
 script=function(W,e)
  e.health,e.healthMax=1e9,1e9;e.demon=lane=="healthy" and "succubus" or nil
  W.moveTo(e,25)
 end},{__index=stock.WORLD}),OBSERVE=setmetatable({plainPower={[0]="ooc"},powerMax=true},{__index=stock.OBSERVE})},{__index=stock})
 local L=loop.new(C);local H=L.us;install(H,profile,C)
 local first=true;local login={};local observed={}
 function C.resolve(key,oracle,e)
  local S=oracle.Hekili.State
  local function reserve(I,k)
   local T=I.Hekili.State
   return T.action[k].cost+T.action.immolate.cost+T.action.bane_of_agony.cost+T.action.corruption.cost+T.action.shadow_bolt.cost
  end
  observed={key=key,raw=oracle.ctl.power[0],mana=S.mana.lo,truth=e.power,
   reserve=reserve(oracle,"summon_succubus"),impReserve=reserve(oracle,"summon_imp"),
   driverMana=H.Hekili.State.mana.lo,driverReserve=reserve(H,isSummon(key) and key or "summon_succubus"),
   shard=S.soul_shards,alive=S.pet.alive,sacrificed=S.buff.demonic_sacrifice.up}
  if first then
   first=false
   login={key=key,mana=S.mana.lo,raw=oracle.ctl.power[0],truth=e.power,reserve=observed.reserve,impReserve=observed.impReserve}
   print("DEST_PET_LOGIN",profile,seed,lane,tostring(rawLogin==true),key,login.raw,login.mana,login.truth,S.soul_shards,tostring(S.pet.alive),tostring(S.buff.demonic_sacrifice.up))
   if not rawLogin then
    assert.is_true(math.abs((login.raw or -1)-login.truth)<1e-6)
    assert.is_true(math.abs(login.mana-login.truth)<1e-6)
    assert.are.equal(shards,S.soul_shards)
   end
  end
  return stock.resolve(key,oracle,e)
 end
 local v={raw=0,ties=0,otherRefusals=0,short=0,summon=0,succubus=0,imp=0,afterPull=0,petUp=0,actual=0,tap=0,follow=0,summonPresses={},prepull={}}
 local installed=false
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
    print("DEST_PET_LOGIN_SNAPSHOT",profile,seed,lane,snapshot.t,snapshot.rage,snapshot.power)
   end
   return originalNew(W,k)
  end
 end

 local okRun,rr=pcall(loop.run,L,seed,{duration=60,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local castLeft=(e.castUntil or 0)-w.W.t
   local settled=not e.hardSpell and not e.channel
   local hardSpell,channel=e.hardSpell,e.channel
   local ok,why=press(e,key,p)
   if e==w.us then
    if not ok and w.W.t>=loop.PULL then
     local tied=why=="casting" and settled and castLeft>0 and castLeft<=loop.TIE
     if tied then v.ties=v.ties+1 else v.otherRefusals=v.otherRefusals+1 end
     print("DEST_PET_CAST_CLOCK",profile,seed,lane,w.W.t,key,why,string.format("%.17g",castLeft),tostring(hardSpell),tostring(channel~=nil),tostring(settled),tostring(tied))
    end
    if rawLogin and (w.W.t<loop.PULL or isSummon(key)) then
     local t={t=w.W.t,key=key,ok=ok,why=why,raw=observed.raw,mana=observed.mana,truth=observed.truth,
       reserve=key=="summon_imp" and observed.impReserve or observed.reserve,driverMana=observed.driverMana,driverReserve=observed.driverReserve,
       cost=p.cost,pre=pre,alive=observed.alive,sacrificed=observed.sacrificed,shard=observed.shard}
     v.prepull[#v.prepull+1]=t
     if isSummon(key) and ok then v.summonPresses[#v.summonPresses+1]=t end
     print("DEST_RAW_PRESS",profile,seed,lane,t.t,t.key,tostring(t.ok),tostring(t.why),t.raw,t.mana,t.truth,t.reserve,t.driverMana,t.driverReserve,t.cost,t.pre,tostring(t.alive),tostring(t.sacrificed),t.shard)
    end
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1 end
    if not ok then print("DEST_PET_REFUSAL",profile,seed,lane,key,why,pre,p.cost) end
    if isSummon(key) and w.W.t>=loop.PULL then v.afterPull=v.afterPull+1 end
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
 assert.are.equal(v.raw,v.ties+v.otherRefusals,"complete refused-cast classification")
 local keys={};for k,ids in pairs(C.IDS) do for _,id in ipairs(ids) do keys[id]=k end end
 local arrived=false
 for _,ev in ipairs(rr.W.truth) do
  if ev.src==rr.us then
   local k=keys[ev.spell]
   if ev.kind=="cast" and isSummon(k) then
    v.summon=v.summon+1
    if k=="summon_succubus" then v.succubus=v.succubus+1 else v.imp=v.imp+1 end
   end
   if ev.kind=="pet" and ev.up then v.petUp=v.petUp+1;arrived=true end
   if ev.kind=="cast" and k=="life_tap" then v.tap=v.tap+1 end
   if ev.kind=="cast" and offense[k] and ev.t>=loop.PULL then v.actual=v.actual+1;if arrived then v.follow=v.follow+1 end end
  end
 end
 v.mana=rr.us.power;v.counts=rr.pressedBy;v.endPet=rr.us.pet.up;v.demon=rr.us.demon;v.login=login
 v.sacrifice=sacrifice and rr.us.auras[sacrifice]~=nil or false
 print("DEST_PET_F3",profile,seed,lane,v.summon,v.succubus,v.imp,v.petUp,v.afterPull,v.actual,v.follow,v.raw,v.short,v.tap,v.mana,tostring(v.endPet),tostring(v.demon),tostring(v.sacrifice))
 return v
end
describe("Destruction matched complete standalone APL comparisons",function()
 for _,seed in ipairs({94711,94721,94733}) do
  for _,lane in ipairs({"healthy","absent","no_shard","low","18789","18790","18791","18792"}) do
   it(seed.." "..lane,function()
    trial("shipped",seed,lane);local b=trial("current",seed,lane);local c=trial("candidate",seed,lane)
    assert.are.equal(0,c.tap);assert.are.equal(0,c.afterPull);assert.are.equal(0,c.short)
    assert.is_true(c.raw<=b.raw,"no added refusals");assert.is_true(c.actual>=3,"post-upkeep legal progression")
    assert.are.equal(0,b.otherRefusals,"historical custom refusal must be independently proven settled")
    assert.are.equal(0,c.otherRefusals,"candidate refusal must be independently proven settled")
    assert.are.equal(b.ties,c.ties,"exact settled-clock parity")
    if lane=="healthy" or tonumber(lane) then assert.are.equal(1,c.ties,"reproduce original positive clock-tie control") end
    if lane=="absent" or lane=="no_shard" then
     assert.are.equal(1,c.summon);assert.is_true(c.endPet);assert.is_true(c.petUp>=1);assert.is_true(c.follow>=3)
     if lane=="absent" then assert.are.equal(1,c.succubus);assert.are.equal("succubus",c.demon)
     else assert.are.equal(1,c.imp);assert.are.equal("imp",c.demon) end
    else
     assert.are.equal(0,c.summon)
     if tonumber(lane) then assert.is_true(c.sacrifice);assert.are.same(b.counts,c.counts);assert.are.equal(b.mana,c.mana) end
     if lane=="healthy" then assert.are.same(b.counts,c.counts);assert.are.equal(b.mana,c.mana) end
     if lane=="low" then assert.is_true(c.actual>=b.actual) end
    end
   end)
  end
 end
 -- The initial read omission is a time-varying observation, not a permanently
 -- empty pool. Preserve failed-first evidence; require exact first-press
 -- reserve rejection and permit a later summon ONLY after a genuine
 -- readable observation recovers and covers summon + opener.
 for _,seed in ipairs({94711,94721,94733}) do
  it("raw initial read then genuine observation recovery "..seed,function()
   local b=trial("current",seed,"absent",true);local c=trial("candidate",seed,"absent",true)
   assert.are.equal(0,c.login.raw);assert.are.equal(5323,c.login.truth)
   assert.is_true(c.login.mana<c.login.reserve);assert.is_true(c.login.mana<c.login.impReserve)
   assert.is_false(isSummon(c.login.key),"must not summon on initial inadequate lower bound")
   assert.are.equal(0,c.short);assert.is_true(c.raw<=b.raw);assert.is_true(c.actual>=3)
   assert.are.equal(0,c.afterPull);assert.are.equal(0,c.tap)
   assert.is_true(c.summon<=1);assert.is_true(#c.summonPresses<=1)
   for _,t in ipairs(c.summonPresses) do
    assert.is_true(t.t>0 and t.t<loop.PULL)
    assert.is_true(math.abs(t.raw-t.truth)<1e-6,"must have actual readable pool, not hidden truth")
    assert.is_true(t.mana>=t.reserve,"reset observation covers full reserve")
    assert.is_true(t.pre>=t.cost)
    assert.is_false(t.alive);assert.is_false(t.sacrificed)
    if t.key=="summon_succubus" then assert.is_true(t.shard>=1) end
   end
   if c.summon>0 then
    assert.are.equal(1,#c.summonPresses);assert.is_true(c.endPet)
    assert.is_true(c.petUp>=1);assert.is_true(c.follow>=3)
   end
  end)
 end
end)
