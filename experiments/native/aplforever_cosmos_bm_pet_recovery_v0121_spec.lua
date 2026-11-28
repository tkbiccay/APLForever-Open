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
local function check(profile,resource,scenario,major)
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
 H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED")
 H.Fire("PLAYER_TARGET_CHANGED")
 assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end))
 local function setPet(alive,exists,call,revive,noMana)
  H.ctl.exists.pet=exists;H.ctl.dead.pet=exists and not alive
  H.ctl.usable[883]={call,false};H.ctl.usable[982]={revive,noMana}
  H.Fire("UNIT_PET","player");H.Fire("SPELL_UPDATE_USABLE")
 end
 if scenario=="absent" then setPet(false,false,true,false,false)
 elseif scenario=="dead" then setPet(false,true,false,resource~="zero",resource=="zero")
 elseif scenario=="unavailable" then setPet(false,true,false,false,false)
 elseif scenario=="alive-stale" then setPet(true,true,true,true,false)
 else error("unknown scenario") end
 local now=H.ctl.now
 local function sample()
  now=now+0.2
  local ok,err=headless.cycle(H,now)
  assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
  return first(H)
 end
 local before={sample(),sample(),sample()}
 -- Controlled observation transition only: no fabricated successful Call/Revive.
 setPet(true,true,false,false,false)
 local after={sample(),sample(),sample()}
 print("BM_PET_COSMOS",profile,resource,scenario,major,table.concat(before,","),table.concat(after,","),"F1_ONLY")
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
