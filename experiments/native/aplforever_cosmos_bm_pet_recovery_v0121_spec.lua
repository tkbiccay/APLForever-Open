-- COSMOS-BM-PET-RECOVERY-v15-v1: F1 native recommendations, no successful pet cast or resource progression claimed.
local headless=require("Game.harness.headless")
local C=assert(require("Forever.helpers.hunter_world").BeastMasteryTurret)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local current=read("roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt")
local candidate=read("roles/Hunter/Candidates/APL_Hunter_BeastMastery_v1.5_Draft.txt")
local function first(H)
 local out=assert(H.Hekili.Engine.Output.Primary)
 return out.count>0 and out.recs[1] and out.recs[1].actionName or "NO_ACTION"
end
local function check(profile,resource,scenario,major,postUpkeep,costPins)
 local c=C.character()
 c.known[#c.known+1]=883;c.known[#c.known+1]=982
 assert.are.equal(0,c.power.type)
 -- Explicit isolated client-read arms. Plain observations are test controls, not claimed live visibility.
 if resource=="full" then c.power.value=c.power.max
 elseif resource=="zero" then c.power.value=0
 else c.power.value=nil end
 local H=headless.new({character=c,pack=C.PACK})
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Hunter_BeastMastery","APLForever-BM-Pet-v15-"..profile,profile=="current" and current or candidate,C.PACK)
  for _,k in ipairs({"default","precombat","melee","major_cooldowns"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 assert.is_false(H.Hekili.State.talent.lone_wolf.enabled)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=major;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 H.ctl.inRange.target=true;H.ctl.level.target=60
 if postUpkeep then
  H.ctl.distance.target=12
  assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end))
  -- Exact plain fake-client aura row shape: pinned Game/harness/drive.lua @aura.
  -- Initial observed state, NOT a successful spell press or a write to APL belief.
  local function aura(id,duration)
   return {name="Aura "..id,icon=0,spellId=id,applications=1,duration=duration,
    expirationTime=H.ctl.now+duration,sourceUnit="player",isFromPlayerOrPlayerPet=true}
  end
  H.ctl.auras.player.HELPFUL={aura(13165,3600)}
  H.ctl.auras.target.HARMFUL={aura(1130,120)}
  H.Fire("PLAYER_TARGET_CHANGED");H.Fire("UNIT_AURA","player");H.Fire("UNIT_AURA","target")
  assert.is_true(H.Hekili.State:IsKnown("bestial_wrath"),"positive control must know BW")
  H.ctl.usable[19574]={resource~="zero",resource=="zero"}
  H.ctl.cooldown[19574]={isActive=false,isOnGCD=false,startTime=0,duration=0}
  H.Fire("SPELL_UPDATE_USABLE");H.Fire("SPELL_UPDATE_COOLDOWN")
 end
 H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED")
 H.Fire("PLAYER_TARGET_CHANGED")
 if not postUpkeep then assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end)) end
 local function setPet(alive,exists,call,revive,noMana)
  H.ctl.exists.pet=exists;H.ctl.dead.pet=exists and not alive
  H.ctl.usable[883]={call,false};H.ctl.usable[982]={revive,noMana}
  H.Fire("UNIT_PET","player");H.Fire("SPELL_UPDATE_USABLE")
 end
 if scenario=="absent" then setPet(false,false,true,false,false)
 elseif scenario=="dead" then setPet(false,true,false,resource~="zero",resource=="zero")
 elseif scenario=="unavailable" then setPet(false,true,false,false,false)
 elseif scenario=="alive-stale" then setPet(true,true,true,true,false)
 elseif scenario=="absent-unavailable" then setPet(false,false,false,false,false)
 elseif scenario=="healthy" then setPet(true,true,false,false,false)
 else error("unknown scenario") end
 -- Explicit isolated client affordability arm for every known paid action in the turret kit.
 -- Costs are positive at every rank in pinned hunter_world.lua COST; no invented thresholds.
 local paid={}
 if costPins then
  for _,key in ipairs({"aspect_of_the_hawk","aspect_of_the_beast","hunters_mark","rapid_fire","serpent_sting","arcane_shot","summon_hawk","aimed_shot","multi_shot","raptor_strike","mongoose_bite","strider_kick","wing_clip","immolation_trap","bestial_wrath","sniper_shot"}) do
   paid[key]=true
   for _,id in ipairs(C.IDS[key] or {}) do
    H.ctl.usable[id]={resource=="full",resource~="full"}
   end
  end
  H.Fire("SPELL_UPDATE_USABLE")
 end
 local now=H.ctl.now
 local observations={}
 local function sample()
  now=now+0.2
  local ok,err=headless.cycle(H,now)
  assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
  local name=first(H)
  if costPins then
   local out=H.Hekili.Engine.Output.Primary
   local rec=out.count>0 and out.recs[1]
   local a=H.Hekili.Class.abilities[name]
   local id=a and H.ns.VirtualState.KnownID(a.id)
   local u=id and H.ctl.usable[id]
   local delay=rec and rec.delay
   local floor=rec and rec.floors and rec.floors.mana
   local band=H.ns.VirtualState.Power(0,H.ctl.now)
   print("BM_COST_TRACE",profile,resource,major,now,name,id or "unknown",u and tostring(u[1]) or "unset",u and tostring(u[2]) or "unset",delay or "unknown",floor or "unknown",band and band.lo or "unknown",band and band.hi or "unknown",rec and rec.script or "none")
   observations[#observations+1]={name=name,delay=delay,id=id,short=u and u[2],floor=floor,cost=rec and rec.cost,band=band and band.lo}
  end
  return name
 end
 local before={sample(),sample(),sample()}
 -- Controlled observation transition only: no fabricated successful Call/Revive.
 setPet(true,true,false,false,false)
 local after={sample(),sample(),sample()}
 print(costPins and "BM_COST_PINS" or postUpkeep and "BM_POST_UPKEEP" or "BM_PET_COSMOS",profile,resource,scenario,major,table.concat(before,","),table.concat(after,","),"F1_ONLY")
 if costPins then
  local band=H.ns.VirtualState.Power(0,H.ctl.now)
  print("BM_COST_BELIEF",profile,resource,major,band and band.lo or "unknown",band and band.hi or "unknown")
  -- Record diagnostics for every matched profile. The native queue uses forecast delay;
  -- assert readiness and forecast affordability separately, as in the Feral v1.6 gate.
 end
 if postUpkeep then
  if profile~="shipped" then
   for _,a in ipairs(before) do
    assert.is_true(a~="aspect_of_the_hawk","upkeep masks positive control")
    assert.is_true(a~="call_pet" and a~="revive_pet","recovery unavailable/healthy control")
    if scenario~="healthy" or not major or resource=="zero" then
     assert.is_true(a~="bestial_wrath","invalid BW before healthy pet")
    end
   end
   for _,a in ipairs(after) do
    assert.is_true(a~="aspect_of_the_hawk","upkeep masks post-event test")
    assert.is_true(a~="call_pet" and a~="revive_pet","stale recovery")
    if not major or resource=="zero" then assert.is_true(a~="bestial_wrath","BW disabled or noMana") end
   end
   if resource=="full" and major then
    assert.are.equal("bestial_wrath",after[1],"positive healthy-pet BW after observation")
    if scenario=="healthy" then assert.are.equal("bestial_wrath",before[1],"positive healthy-pet BW") end
   end
  end
  if costPins then
   local violations={}
   if resource~="full" then
    for _,o in ipairs(observations) do
     if paid[o.name] then
      local valid=type(o.delay)=="number" and o.delay>0.05 and o.short==true
       and type(o.floor)=="number" and type(o.cost)=="number" and o.cost>0
       and o.floor+1e-6>=o.cost
       and type(o.band)=="number" and o.band<o.cost
      print("BM_WAIT_CLASS",profile,resource,major,o.name,o.delay or "unknown",o.floor or "unknown",o.cost or "unknown",tostring(valid))
      if not valid then
       violations[#violations+1]=o.name..":delay="..tostring(o.delay)..":noMana="..tostring(o.short)..":floor="..tostring(o.floor)..":cost="..tostring(o.cost)
      end
     end
    end
   end
   return violations
  end
  return
 end
 if profile~="shipped" then
  for _,a in ipairs(before) do
   if scenario~="alive-stale" or not major then assert.is_true(a~="bestial_wrath","inappropriate Bestial Wrath") end
   if scenario=="unavailable" or scenario=="alive-stale" then assert.is_true(a~="call_pet" and a~="revive_pet","invalid recovery") end
   if scenario=="dead" and resource=="zero" then assert.is_true(a~="revive_pet","unaffordable Revive recommendation") end
  end
  if resource=="full" and scenario=="absent" then assert.are.equal("call_pet",before[1]) end
  if resource=="full" and scenario=="dead" then assert.are.equal("revive_pet",before[1]) end
  for _,a in ipairs(after) do
   assert.is_true(a~="call_pet" and a~="revive_pet","recovery persisted after healthy observation")
   if not major then assert.is_true(a~="bestial_wrath","Major OFF") end
  end
 end
end
describe("COSMOS-BM-PET-RECOVERY-v15-v1",function()
 for _,resource in ipairs({"full","zero","secret"}) do
  for _,scenario in ipairs({"absent","dead","unavailable","alive-stale"}) do
   for _,major in ipairs({false,true}) do
    it(resource.." "..scenario.." Major="..tostring(major),function()
     for _,profile in ipairs({"shipped","current","candidate"}) do check(profile,resource,scenario,major) end
    end)
   end
  end
 end
end)

-- Independent already-active upkeep arm; recovery unavailable so the pet cooldown lane is reachable.
-- Secret usable answers are controlled observations, not proof of real hidden Mana affordability.
describe("COSMOS-BM-POST-UPKEEP-BW-v1",function()
 for _,resource in ipairs({"full","zero","secret"}) do
  for _,scenario in ipairs({"absent-unavailable","unavailable","healthy"}) do
   for _,major in ipairs({false,true}) do
    it(resource.." "..scenario.." Major="..tostring(major),function()
     for _,profile in ipairs({"shipped","current","candidate"}) do check(profile,resource,scenario,major,true) end
    end)
   end
  end
 end
end)

-- Causal observation counterfactual: only paid-action usability pins change from the previous arm.
-- Secret+noMana is an explicit short-of-cost read, not a claim of exact hidden Mana.
describe("COSMOS-BM-PAID-FALLBACK-v1",function()
 for _,resource in ipairs({"full","zero","secret"}) do
  for _,major in ipairs({false,true}) do
   it(resource.." explicit cost pins Major="..tostring(major),function()
    local violations={}
    for _,profile in ipairs({"shipped","current","candidate"}) do
     local v=check(profile,resource,"healthy",major,true,true)
     if profile~="shipped" then
      for _,a in ipairs(v) do violations[#violations+1]=profile..":"..a end
     end
    end
    assert.are.same({},violations,"ready-while-short or unaffordable forecast; explicit noMana requires a legal future wait")
   end)
  end
 end
end)
