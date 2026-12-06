-- Optional bleed-immune intent, exact v1.8, source-native synthetic combat.
local loop=require("Game.harness.loop")
local fake=require("Game.State.helpers.fake_api")
local stock=require("Forever.helpers.druid_loop_world").Guardian
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local path="roles/Druid/Current/APL_Druid_Guardian_v1.8_ReportedWorking.txt"
local apl={current=read(path)}
-- Independent optional user-intent hypothesis, not a Maul reserve/order change.
local count
apl.guarded,count=apl.current:gsub("(actions%.keep_up=lacerate,focus=2,if=)","%1!settings.bleed_immune&")
assert.are.equal(1,count)
apl.guarded,count=apl.guarded:gsub("(actions%.damage%+=/lacerate,focus=2,if=)","%1!settings.bleed_immune&")
assert.are.equal(1,count)
apl.guarded,count=apl.guarded:gsub("actions%.damage%+=/lacerate\n","actions.damage+=/lacerate,if=!settings.bleed_immune\nactions.damage+=/swipe_bear,if=settings.bleed_immune&action.swipe_bear.known&target.within5&rage.lo>=30&rage.lo>=action.swipe_bear.cost+10\n")
assert.are.equal(1,count)
-- Preserve the original red arm as a one-world causal control. The new
-- variant only gates the new immune fallback; all existing lines unchanged.
apl.original=apl.guarded
apl.guarded,count=apl.original:gsub("if=settings%.bleed_immune&action%.swipe_bear%.known","if=settings.bleed_immune&!buff.maul.up&action.swipe_bear.known")
assert.are.equal(1,count)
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
  local lists,warnings=H.Hekili:ImportSimcAPL("Druid_Guardian","APLForever-Immune-"..profile,apl[profile],C.PACK)
  for _,k in ipairs({"precombat","default","mitigation","damage","keep_up","rage_dump"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true));assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 H.ctl.inGroup=lane.group;H.ctl.groupMembers=lane.group and 3 or 0
 local sid=H.Hekili.State.spec.id
 if lane.immune~=nil then assert.is_true(H.ns.SetSpecSetting(sid,"bleed_immune",lane.immune),"registered common spec setting") end
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 t.mode.value=lane.mode
 -- Released State.reset clamps the Primary AoE display to spec.aoe (not
 -- the number of attacking mobs in the world). Explicit test-profile
 -- threshold, not an APL setting requirement or a direct Belief write.
 local sp=assert(H.Hekili.DB.profile.specs[sid])
 print("GUARDIAN_PACK_PROFILE",profile,seed,lane.name,sid,sp.aoe,H.Hekili.Engine.settings.specs[sid].aoe)
 if lane.mode=="aoe" then sp.aoe=3 end
 local samples=0
 local intended=lane.immune==true
 local settingSamples=0
 local v={raw=0,short=0,early=0,observed=0,core=0,first=math.huge,auras=0,uptime=0,cancel=0,strike=0}
 local installed=false
 local casts={}
 local trace={}
 local r=loop.run(L,seed,{duration=65,arm="bands",on=function(w,_,time)
  if time>=loop.PULL then
   local S=H.Hekili.State
   assert.are.equal(intended,S.settings.bleed_immune,"actual resolver setting, not privileged truth")
   settingSamples=settingSamples+1
   if samples<3 then
    samples=samples+1
    print("GUARDIAN_PACK_OBS",profile,seed,lane.name,time,tostring(S.group),tostring(S.aggro),S.active_enemies,S.true_active_enemies,S.min_targets,S.max_targets,H.Hekili.Engine.settings.toggles.mode.value,H.Hekili.Engine.settings.specs[sid].aoe)
   end
   if S.group==lane.group and S.aggro==lane.threat and (lane.mode~="aoe" or S.active_enemies>=3) then v.observed=v.observed+1 end
  end
  if installed then return end;installed=true
  -- Reuse the #158 queue-window ledger, scoped to the failed matched case.
  -- Truth is observed only after selection; never supplied to the APL.
  if seed==97111 and lane.name=="on-empty" then
   local maul=H.ns.VirtualState.KnownID(H.Hekili.Class.abilities.maul.id)
   local emit=w.W.emit
   local pending
   w.W.emit=function(ev)
    local before=w.us.power
    local queued=w.us.queued
    local cost=queued and queued.cost
    local isMaul=ev.src==w.us and ev.spell==maul and (ev.kind=="queue" or ev.kind=="strike" or ev.kind=="unqueue")
    local result=emit(ev)
    local after=w.us.power
    if isMaul and ev.kind=="queue" then
     assert.is_nil(pending,"overlapping Maul queue")
     pending={t=ev.t,start=before,up=0,down=0}
     print("GUARDIAN_IMMUNE_QUEUE",profile,seed,lane.name,ev.t,before,cost or "unknown")
    elseif pending then
     if isMaul and (ev.kind=="strike" or ev.kind=="unqueue") then
      assert.is_true(math.abs(pending.start+pending.up-pending.down-before)<1e-6,"queue-window Rage conservation")
      local due=ev.kind=="strike" and ev.cost or cost
      if ev.kind=="unqueue" then
       assert.is_number(due,"swing-time cost missing")
       assert.is_true(before<due,"cancellation not explained by actual swing-time cost")
      end
      print("GUARDIAN_IMMUNE_QUEUE_CLOSE",profile,seed,lane.name,pending.t,ev.t,ev.kind,pending.start,pending.up,pending.down,before,due or "unknown",after)
      pending=nil
     else
      local delta=after-before
      if math.abs(delta)>1e-9 then
       if delta>0 then pending.up=pending.up+delta else pending.down=pending.down-delta end
       print("GUARDIAN_IMMUNE_QUEUE_DELTA",profile,seed,lane.name,pending.t,ev.t,ev.kind,ev.spell or 0,before,after,delta)
      end
     end
    end
    return result
   end
  end
  local press=w.W.press
  w.W.press=function(e,key,p)
   local actual=e.power
   if e==w.us and seed==97111 and lane.name=="on-empty" and (key=="maul" or e.queued) then
    local rec=H.Hekili.Engine.Output.Primary.recs[1]
    print("GUARDIAN_IMMUNE_QUEUE_PRESS",profile,w.W.t,key,actual,p.cost,rec and rec.script or "none",rec and rec.floors and rec.floors.rage or "unknown",rec and rec.delay or "unknown")
   end
   if e==w.us and w.W.t>=loop.PULL and key=="swipe_bear" then
    local rec=H.Hekili.Engine.Output.Primary.recs[1]
    local S=H.Hekili.State
    local floor=rec and rec.floors and rec.floors.rage
    print("GUARDIAN_IMMUNE_SWIPE",profile,seed,lane.name,w.W.t,actual,floor or "unknown",type(floor)=="number" and floor-actual or "unknown",rec and rec.delay or "unknown",rec and rec.script or "none",tostring(S.buff.maul.up),S.swing.mh.remains,tostring(e.queued~=nil),S.query_time or "unknown")
   end
   local good,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if good then casts[key]=(casts[key] or 0)+1;trace[#trace+1]=key end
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
 assert.is_true(settingSamples>0)
 v.lacerate=casts.lacerate or 0;v.swipe=casts.swipe_bear or 0;v.trace=trace
 print("GUARDIAN_IMMUNE",profile,seed,lane.name,tostring(intended),v.lacerate,v.swipe,v.core,v.strike,v.cancel,v.rawTotal,v.short,v.first,v.uptime,v.rage)
 if profile~="shipped" then
  assert.are.equal(0,v.rawTotal);assert.are.equal(0,v.short)
  assert.is_true(v.core>=3,"actual core continuation")
  assert.are.equal(0,(v.counts.barkskin or 0)+(v.counts.elunes_light or 0)+(v.counts.berserk or 0),"deliberate toggles OFF")
  if profile=="guarded" and intended then assert.are.equal(0,v.lacerate,"no accepted Lacerate with explicit immune intent") end
 end
 return v
end
local lanes={
 {name="default-solo",rage=50,mobs=1,group=false,threat=true,mode="single"},
 {name="off-pack",immune=false,rage=50,mobs=3,group=true,threat=true,mode="aoe"},
 {name="on-solo",immune=true,rage=50,mobs=1,group=false,threat=true,mode="single"},
 {name="on-pack",immune=true,rage=50,mobs=3,group=true,threat=true,mode="aoe"},
 {name="on-empty",immune=true,rage=0,mobs=1,group=false,threat=true,mode="single"},
}
describe("Guardian optional bleed-immune fallback v1.0.0",function()
 local positive=0
 for _,seed in ipairs({97111,97121,97133}) do
  for _,lane in ipairs(lanes) do
   it(seed.." "..lane.name,function()
    local g={}
    for _,profile in ipairs({"shipped","current","guarded"}) do g[profile]=trial(profile,seed,lane) end
    local a,b=g.current,g.guarded
    print("GUARDIAN_IMMUNE_MATCH",seed,lane.name,a.lacerate,b.lacerate,a.swipe,b.swipe,a.core,b.core,a.uptime,b.uptime,a.cancel,b.cancel)
    if lane.immune~=true then
     assert.are.same(a.counts,b.counts);assert.are.same(a.trace,b.trace);assert.are.equal(a.rage,b.rage)
     assert.are.equal(a.first,b.first);assert.are.equal(a.uptime,b.uptime);assert.are.equal(a.cancel,b.cancel)
    else
     assert.are.equal(0,b.lacerate)
     if a.lacerate>0 and b.swipe>0 then positive=positive+1 end
     assert.is_true(b.cancel<=a.cancel,"no additional cancelled Maul")
     assert.is_true(b.uptime+1e-6>=a.uptime,"no reduced early Roar coverage")
     -- Actual core counts are not mitigation/damage; report any reduced
     -- throughput or Roar coverage rather than declaring a performance win.
    end
   end)
  end
 end
 it("reproduces actual requested bleed and legal replacement",function() assert.is_true(positive>=3,"no repeatable replacement opportunity") end)
 it("original red arm still reproduces the specific cancellation",function()
  local original=trial("original",97111,lanes[5])
  assert.are.equal(1,original.cancel,"causal control must reproduce original negative outcome")
 end)
end)
