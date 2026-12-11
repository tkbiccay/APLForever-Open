-- Compare only a shipped-derived Maul reserve hypothesis against exact v1.8/v1.9.
-- In-memory experiment, not a published v1.10. Truth never feeds selection.
return function(describe,it,assert)
 local loop=require("Game.harness.loop")
 local fake=require("Game.State.helpers.fake_api")
 local stock=require("Forever.helpers.druid_loop_world").Guardian
 local root=assert(os.getenv("APLFOREVER_ROOT"))
 local function read(path)
  local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
 end
 local apl={
  working=read("roles/Druid/Current/APL_Druid_Guardian_v1.8_ReportedWorking.txt"),
  baseline=read("roles/Druid/Candidates/APL_Druid_Guardian_v1.9_Draft.txt"),
 }
 -- Keep early Maul, late 35/50, Lacerate/Swipe reserves and Clearcasting.
 -- Test only the released shipped 1.5 s Bite cooldown alternative, with Roar
 -- reserve if it is missing. Retain the existing extra 10 for the ready Bite.
 local from="(!action.primal_bite.known|rage.lo>=action.maul.cost+action.primal_bite.cost+10)"
 local to="(!action.primal_bite.known|cooldown.primal_bite.remains>1.5|rage.lo>=action.maul.cost+action.primal_bite.cost+10)&(!action.demoralizing_roar.known|debuff.demoralizing_roar.up|rage.lo>=action.maul.cost+action.demoralizing_roar.cost)"
 local i,j=apl.baseline:find(from,1,true);assert.is_number(i)
 assert.is_nil(apl.baseline:find(from,j+1,true),"one late Maul guard only")
 apl.proposed=apl.baseline:sub(1,i-1)..to..apl.baseline:sub(j+1)
 local function trial(profile,seed,lane)
  local C=setmetatable({
   SCENARIO="game",
   WORLD=setmetatable({power=lane.rage,attackers=lane.mobs,distance=4,targetLevel=60,mobHealth=1e9},{__index=stock.WORLD}),
   character=function()
    local c=stock.character()
    -- Spellbook variants isolate missing Lacerate without inventing a level or
    -- granting an impossible low-level talent. This is a talent-availability probe.
    if lane.noLacerate then
     local exclude={}
     for _,id in ipairs(stock.IDS.lacerate or {}) do exclude[id]=true end
     for n=#c.known,1,-1 do if exclude[c.known[n]] then table.remove(c.known,n) end end
    end
    if lane.noFerocity then c.talents[16934]=nil end
    return c
   end,
  },{__index=stock})
  local original=fake.new
  fake.new=function(...)
   local api,ctl=original(...)
   ctl.role="DAMAGER"
   api.UnitThreatSituation=function(u) if u=="player" then return 3 end end
   return api,ctl
  end
  local ok,L=pcall(loop.new,C);fake.new=original;assert.is_true(ok,tostring(L))
  local H=L.us;assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
  if profile~="shipped" then
   local lists,warnings=H.Hekili:ImportSimcAPL("Druid_Guardian","APLForever-Maul-"..profile,apl[profile],C.PACK)
   for _,k in ipairs({"precombat","default","mitigation","damage","keep_up","rage_dump"}) do assert.is_table(lists[k],k) end
   assert.is_falsy((warnings or ""):find("Unsupported action",1,true));assert.is_falsy((warnings or ""):find("Unknown key",1,true))
   H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
   for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
  end
  H.ctl.inGroup=lane.group;H.ctl.groupMembers=lane.group and 3 or 0
  local hk=H.Hekili
  local t=hk.DB.profile.toggles
  t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
  t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
  t.mode.value=lane.mobs>1 and "aoe" or "single"
  local sp=assert(hk.DB.profile.specs[hk.State.spec.id]);sp.aoe=lane.mobs
  hk:SettingsChanged()
  assert.are.equal(not lane.noLacerate,hk.State.action.lacerate.known,"actual Lacerate availability")
  assert.is_true(hk.State.action.primal_bite.known,"Bite availability")
  local v={raw=0,short=0,observed=0,core=0,first=math.huge,uptime=0,cancel=0,strike=0,queue=0,trace={}}
  local installed=false
  local rr=loop.run(L,seed,{duration=75,arm="bands",on=function(w,_,time)
   if time>=loop.PULL then
    local S=hk.State
    if S.group==lane.group and S.aggro and S.active_enemies>=lane.mobs then v.observed=v.observed+1 end
   end
   if installed then return end;installed=true
   local press=w.W.press
   w.W.press=function(e,key,p)
    local actual=e.power
    local good,why=press(e,key,p)
    if e==w.us and w.W.t>=loop.PULL then
     if good then v.trace[#v.trace+1]=key end
     if not good then v.raw=v.raw+1;print("GUARDIAN_MAUL_REFUSAL",profile,seed,lane.name,key,w.W.t,why,actual,p.cost) end
     if p.pt==1 and (p.cost or 0)>actual+1e-6 then v.short=v.short+1 end
    end
    return good,why
   end
  end},{{H=H}})
  assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
  assert.is_true(v.observed>0,"actual group/threat/manual target observation absent")
  assert.are.equal(lane.rage,rr.us.power0)
  local ids={}
  for _,key in ipairs({"primal_bite","lacerate","swipe_bear","faerie_fire","maul"}) do
   local a=hk.Class.abilities[key];ids[H.ns.VirtualState.KnownID(a.id)]=key
  end
  local aura=hk.Class.auras.demoralizing_roar.id
  local last
  for _,e in ipairs(rr.W.truth) do
   if e.kind=="aura" and e.aura==aura then
    if (e.stacks or 0)>0 then
     if last then v.uptime=v.uptime+math.max(0,math.min(e.t,loop.PULL+15)-math.max(last,loop.PULL)) end
     last=e.t;v.first=math.min(v.first,e.t-loop.PULL)
    elseif last then
     v.uptime=v.uptime+math.max(0,math.min(e.t,loop.PULL+15)-math.max(last,loop.PULL));last=nil
    end
   end
   if e.src==rr.us and e.t>=loop.PULL then
    if e.kind=="cast" and ids[e.spell] then v.core=v.core+1 end
    if ids[e.spell]=="maul" then
     if e.kind=="queue" then v.queue=v.queue+1
     elseif e.kind=="strike" then v.strike=v.strike+1
     elseif e.kind=="unqueue" then v.cancel=v.cancel+1 end
    end
   end
  end
  if last then v.uptime=v.uptime+math.max(0,loop.PULL+15-math.max(last,loop.PULL)) end
  v.rawTotal=0;for _,n in pairs(rr.refused or {}) do v.rawTotal=v.rawTotal+n end
  v.counts=rr.pressedBy or {};v.rage=rr.us.power
  print("GUARDIAN_MAUL_RESERVE",profile,seed,lane.name,v.queue,v.strike,v.cancel,v.core,v.counts.primal_bite or 0,v.counts.lacerate or 0,v.counts.swipe_bear or 0,v.first,v.uptime,v.rawTotal,v.short,v.rage)
  if profile~="shipped" then
   assert.are.equal(0,v.rawTotal);assert.are.equal(0,v.short)
   assert.is_true(v.core>=3,"actual core fallback missing")
  end
  return v
 end
 local lanes={
  {name="solo-empty",rage=0,mobs=1,group=false},
  {name="solo-full",rage=90,mobs=1,group=false},
  {name="group-2",rage=35,mobs=2,group=true},
  {name="group-3",rage=50,mobs=3,group=true},
  {name="Bite-only-no-Ferocity",rage=60,mobs=1,group=false,noLacerate=true,noFerocity=true},
 }
 describe("Guardian shipped-derived Maul reserve, no new stored revision",function()
  for _,seed in ipairs({97111,97121,97133}) do
   for _,lane in ipairs(lanes) do
    it(seed.." "..lane.name,function()
     local g={}
     for _,p in ipairs({"shipped","working","baseline","proposed"}) do g[p]=trial(p,seed,lane) end
     local a,b=g.baseline,g.proposed
     assert.are.same(g.working.trace,a.trace,"v1.8/v1.9 no-cast parity")
     assert.are.equal(g.working.rage,a.rage)
     assert.is_true(b.cancel<=a.cancel,"no additional cancelled Maul")
     assert.is_true(b.uptime+1e-6>=a.uptime,"no reduced early Roar coverage")
     print("GUARDIAN_MAUL_MATCH",seed,lane.name,a.strike,b.strike,a.cancel,b.cancel,a.core,b.core,a.uptime,b.uptime,a.rage,b.rage)
    end)
   end
  end
 end)
end
