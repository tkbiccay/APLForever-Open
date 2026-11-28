-- COSMOS-GUARDIAN-RAGE-OBSERVATION-v1. Existing source observation arms only.
-- No injected resource, fake cast, guard changes, or required library/settings.
local loop=require("Game.harness.loop")
local stock=assert(require("Forever.helpers.druid_loop_world").Guardian)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local current=read("roles/Druid/Current/APL_Druid_Guardian_Tank_v1.0_ReportedWorking.txt")
local candidate=read("roles/Druid/Candidates/APL_Druid_Guardian_v1.7_Draft.txt")
local function run(profile,seed,start,arm)
 local C=setmetatable({WORLD=setmetatable({power=start,attackers=3,distance=4,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Druid_Guardian","APLForever-Guardian-Rage-"..profile,profile=="current" and current or candidate,C.PACK)
  for _,k in ipairs({"precombat","default","damage","mitigation","rage_dump","keep_up"}) do assert.is_table(lists[k],k) end
  if profile=="candidate" then assert.is_table(lists.stealth);assert.is_table(lists.defensive_cooldowns) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true));assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local v={poll=0,missing=0,maxTrue=0,maxLo=0,truth35=0,truth50=0,lo35=0,lo50=0,highLow=0,loOverTruth=0,raw=0}
 local installed=false
 local r=loop.run(L,seed,{duration=85,arm=arm,on=function(w,_,time)
  if time>=loop.PULL and not w.us.stopped and w.us.form==1 then
   local actual=w.us.power
   local p=H.ns.VirtualState.Power(L.power.type,H.ctl.now)
   local lo=p and p.lo
   v.poll=v.poll+1;v.maxTrue=math.max(v.maxTrue,actual)
   if actual>=35 then v.truth35=v.truth35+1 end
   if actual>=50 then v.truth50=v.truth50+1 end
   if lo==nil then v.missing=v.missing+1 else
    v.maxLo=math.max(v.maxLo,lo)
    if lo>=35 then v.lo35=v.lo35+1 end
    if lo>=50 then v.lo50=v.lo50+1 end
    if actual>=35 and lo<35 then v.highLow=v.highLow+1 end
    if lo>actual+1e-6 then v.loOverTruth=v.loOverTruth+1 end
   end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local actual=e.power
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL and not ok then
    v.raw=v.raw+1
    if v.raw<=5 then print("GUARDIAN_RAGE_REFUSAL",profile,seed,start,arm,w.W.t,key,why,actual,p.cost) end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,r.errors);assert.are.equal(0,r.raises)
 assert.is_true(math.abs(r.us.power0-start)<1e-6,"world starting Rage changed")
 assert.is_true(v.poll>0,"no post-pull Bear samples")
 local maul=H.ns.VirtualState.KnownID(H.Hekili.Class.abilities.maul.id)
 local ids={}
 for _,key in ipairs({"primal_bite","lacerate","swipe_bear","faerie_fire"}) do
  local a=H.Hekili.Class.abilities[key]
  if a then ids[H.ns.VirtualState.KnownID(a.id)]=key end
 end
 local q,strike,cancel,paid,core,mob,after=0,0,0,0,0,0,0
 local first=false
 for _,e in ipairs(r.W.truth) do
  if e.kind=="swing" and e.src and e.src.kind=="mob" and e.dst==r.us then mob=mob+1 end
  if e.src==r.us and e.spell==maul then
   if e.kind=="queue" then q=q+1
   elseif e.kind=="strike" then strike=strike+1;paid=paid+(e.cost or 0)
   elseif e.kind=="unqueue" then cancel=cancel+1 end
  end
  if e.kind=="cast" and e.src==r.us and e.t>=loop.PULL and ids[e.spell] then
   core=core+1;if first then after=after+1 end;first=true
  end
 end
 local driver=0;for _,n in pairs(r.refused or {}) do driver=driver+n end
 local by=r.pressedBy or {}
 local major=(by.elunes_light or 0)+(by.berserk or 0)+(by.use_items or 0)
 print("GUARDIAN_RAGE_COSMOS",profile,seed,start,arm,v.poll,v.missing,v.maxTrue,v.maxLo,v.truth35,v.truth50,v.lo35,v.lo50,v.highLow,v.loOverTruth,driver,v.raw,q,strike,cancel,paid,core,after,mob,r.us.power,major)
 assert.is_true(q>=strike,"more actual Maul strikes than queues")
 assert.is_true(mob>=3,"no natural incoming swings")
 if profile=="candidate" then
  assert.are.equal(0,driver+v.raw,"candidate raw refusal; diagnose")
  assert.are.equal(0,major,"candidate Major OFF violation")
  assert.is_true(after>=3,"candidate lost three actual core follow-ons")
 end
 -- No positive Maul requirement until natural source reserve opportunity exists.
 -- Zero queues/strikes is a measured limitation, not a positive Maul PASS.
end
describe("COSMOS-GUARDIAN-RAGE-OBSERVATION-v1",function()
 for _,seed in ipairs({30417,30437,30461}) do
  for _,start in ipairs({0,50}) do
   for _,arm in ipairs({"default","bands-health","bands"}) do
    it("seed "..seed.." Rage "..start.." observation "..arm,function()
     for _,profile in ipairs({"shipped","current","candidate"}) do run(profile,seed,start,arm) end
    end)
   end
  end
 end
end)
