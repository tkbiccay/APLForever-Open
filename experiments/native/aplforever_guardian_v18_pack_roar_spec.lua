-- Product-first early pack Roar; unmodified released source, project-owned controls.
local loop=require("Game.harness.loop")
local fake=require("Game.State.helpers.fake_api")
local stock=require("Forever.helpers.druid_loop_world").Guardian
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local apl={working=read("roles/Druid/Archive/APL_Druid_Guardian_Tank_v1.0_ReportedWorking.txt"),v17=read("roles/Druid/Archive/APL_Druid_Guardian_v1.7_Draft.txt"),v18=read("roles/Druid/Current/APL_Druid_Guardian_v1.8_ReportedWorking.txt")}
local start,stop=assert(apl.v17:find("(group&time>=5)",1,true))
assert.are.equal(apl.v17:sub(1,start-1).."(group&(time>=5|(active_enemies>=3&action.swipe_bear.known&rage.lo>=action.demoralizing_roar.cost+action.swipe_bear.cost)))"..apl.v17:sub(stop+1),apl.v18)
local function trial(profile,seed,lane)
 local C=setmetatable({SCENARIO="game",WORLD=setmetatable({power=lane.rage,attackers=lane.mobs,distance=4,targetLevel=60,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
 local original=fake.new
 fake.new=function(...)
  local api,ctl=original(...)
  ctl.role="DAMAGER"
  api.UnitThreatSituation=function(u) if u=="player" then return lane.threat and 3 or 0 end end
  return api,ctl
 end
 local ok,L=pcall(loop.new,C);fake.new=original;assert.is_true(ok,tostring(L))
 local H=L.us;assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Druid_Guardian","APLForever-Roar-"..profile,apl[profile],C.PACK)
  for _,k in ipairs({"precombat","default","mitigation","damage","keep_up","rage_dump"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true));assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 H.ctl.inGroup=lane.group;H.ctl.groupMembers=lane.group and 3 or 0
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 t.mode.value=lane.mode
 -- Released State.reset clamps the Primary AoE display to spec.aoe (not
 -- the number of attacking mobs in the world). Explicit test-profile
 -- threshold, not an APL setting requirement or a direct Belief write.
 local sid=H.Hekili.State.spec.id
 local sp=assert(H.Hekili.DB.profile.specs[sid])
 print("GUARDIAN_PACK_PROFILE",profile,seed,lane.name,sid,sp.aoe,H.Hekili.Engine.settings.specs[sid].aoe)
 if lane.mode=="aoe" then sp.aoe=3 end
 local samples=0
 local v={raw=0,short=0,early=0,observed=0,core=0,first=math.huge,auras=0,uptime=0,cancel=0,strike=0}
 local installed=false
 local r=loop.run(L,seed,{duration=65,arm="bands",on=function(w,_,time)
  if time>=loop.PULL then
   local S=H.Hekili.State
   if samples<3 then
    samples=samples+1
    print("GUARDIAN_PACK_OBS",profile,seed,lane.name,time,tostring(S.group),tostring(S.aggro),S.active_enemies,S.true_active_enemies,S.min_targets,S.max_targets,H.Hekili.Engine.settings.toggles.mode.value,H.Hekili.Engine.settings.specs[sid].aoe)
   end
   if S.group==lane.group and S.aggro==lane.threat and (lane.mode~="aoe" or S.active_enemies>=3) then v.observed=v.observed+1 end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local actual=e.power;local good,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if not good then v.raw=v.raw+1;if v.raw<=5 then print("GUARDIAN_PACK_REFUSAL",profile,seed,lane.name,w.W.t,key,why,actual,p.cost) end end
    if p.pt==1 and (p.cost or 0)>actual+1e-6 then v.short=v.short+1 end
    if good and key=="demoralizing_roar" and w.W.t<loop.PULL+5 then
     v.early=v.early+1
     print("GUARDIAN_PACK_EARLY",profile,seed,lane.name,w.W.t,actual,p.cost,H.Hekili.State.rage.lo,H.Hekili.State.action.swipe_bear.cost)
    end
   end
   return good,why
  end
 end},{{H=H}})
 assert.are.equal(0,r.errors);assert.are.equal(0,r.raises);assert.is_true(v.observed>0,"group/threat/enemy count not exercised")
 assert.is_true(math.abs(r.us.power0-lane.rage)<1e-6)
 local ids={}
 for _,key in ipairs({"primal_bite","lacerate","swipe_bear","faerie_fire","maul"}) do
  local a=H.Hekili.Class.abilities[key];ids[H.ns.VirtualState.KnownID(a.id)]=key
 end
 local aura=H.Hekili.Class.auras.demoralizing_roar.id
 local last=nil
 for _,e in ipairs(r.W.truth) do
  if e.kind=="aura" and e.aura==aura then
   if (e.stacks or 0)>0 then
    if last then v.uptime=v.uptime+math.max(0,math.min(e.t,loop.PULL+15)-math.max(last,loop.PULL)) end
    last=e.t;v.auras=v.auras+1;v.first=math.min(v.first,e.t-loop.PULL)
   elseif last then
    v.uptime=v.uptime+math.max(0,math.min(e.t,loop.PULL+15)-math.max(last,loop.PULL));last=nil
   end
  end
  if e.src==r.us and e.t>=loop.PULL then
   if e.kind=="cast" and ids[e.spell] then v.core=v.core+1 end
   if ids[e.spell]=="maul" and e.kind=="strike" then v.strike=v.strike+1 end
   if ids[e.spell]=="maul" and e.kind=="unqueue" then v.cancel=v.cancel+1 end
  end
 end
 if last then v.uptime=v.uptime+math.max(0,loop.PULL+15-math.max(last,loop.PULL)) end
 local raw=0;for _,n in pairs(r.refused or {}) do raw=raw+n end
 v.rawTotal=raw;v.counts=r.pressedBy or {};v.rage=r.us.power
 print("GUARDIAN_PACK_WORLD",profile,seed,lane.name,v.first,v.auras,v.uptime,v.core,v.strike,v.cancel,v.rawTotal,v.raw,v.short,v.early,v.rage,v.observed)
 if profile=="v18" then
  assert.are.equal(0,v.rawTotal);assert.are.equal(0,v.short)
  assert.is_true(v.core>=3,"actual core continuation")
  assert.are.equal(0,(v.counts.barkskin or 0)+(v.counts.elunes_light or 0)+(v.counts.berserk or 0),"deliberate toggles OFF")
 end
 return v
end
local lanes={
 {name="pack-full",rage=50,mobs=3,group=true,threat=true,mode="aoe"},
 {name="pack-empty",rage=0,mobs=3,group=true,threat=true,mode="aoe"},
 {name="single",rage=50,mobs=1,group=true,threat=true,mode="single"},
 {name="no-threat",rage=50,mobs=3,group=true,threat=false,mode="aoe"},
 {name="solo",rage=50,mobs=3,group=false,threat=true,mode="aoe"},
}
describe("Guardian v1.8 early pack Roar, exact profiles",function()
 local earlyWins=0
 for _,seed in ipairs({96611,96621,96633}) do
  for _,lane in ipairs(lanes) do
   it(seed.." "..lane.name,function()
    local g={}
    for _,profile in ipairs({"shipped","working","v17","v18"}) do g[profile]=trial(profile,seed,lane) end
    local a,b=g.v17,g.v18
    print("GUARDIAN_PACK_MATCH",seed,lane.name,a.first,b.first,a.uptime,b.uptime,a.core,b.core,a.strike,b.strike,a.cancel,b.cancel,a.rawTotal,b.rawTotal)
    if lane.name=="pack-full" or lane.name=="pack-empty" then
     assert.is_true(b.core>=a.core-1,"no more than one displaced core cast per matched world")
     assert.is_true(b.cancel<=a.cancel,"no new Maul cancellation")
     if b.first<a.first and b.uptime>a.uptime then earlyWins=earlyWins+1 end
    else
     assert.are.same(a.counts,b.counts);assert.are.equal(a.rage,b.rage)
     assert.are.equal(a.first,b.first);assert.are.equal(a.uptime,b.uptime)
    end
   end)
  end
 end
 it("at least two independently matched actual early coverage gains",function() assert.is_true(earlyWins>=2,"no consistent opportunity") end)
end)
