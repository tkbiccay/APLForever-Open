-- #49: compare actual accepted summon chronology with generic remains and slot expiry.
local loop=require("Game.harness.loop")
-- v1.2.2/v1.3.0 released harness excludes the terminal poll from rr.refused.
-- Keep the independent all-post-pull trace (and its custom safety checks).
local sourceRelease=os.getenv("APLFOREVER_SOURCE_RELEASE")
local excludesTerminal=sourceRelease=="v1.2.2" or sourceRelease=="v1.3.0"

local stock=assert(require("Forever.helpers.hunter_world").BeastMasteryTurret)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local current=read("roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt")
local candidate=read("roles/Hunter/Archive/APL_Hunter_BeastMastery_v1.5_Draft.txt")
local offence={summon_hawk=true,arcane_shot=true,serpent_sting=true,aimed_shot=true,multi_shot=true}
local function trial(profile,seed,lane)
 local initial=stock.WORLD.max*lane.pct
 local C=setmetatable({WORLD=setmetatable({distance=lane.yd,power=initial,mobHealth=1e9,
  targetLevel=lane.boss and -1 or 60},{__index=stock.WORLD})},{__index=stock})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Hunter_BeastMastery","APLForever-BM49-"..profile,
   profile=="current" and current or candidate,C.PACK)
  for _,k in ipairs({"precombat","default","melee","major_cooldowns"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false
 t.interrupts.value=false;t.movement.value=false
 local model=assert(H.Hekili.Class.pets.hawk)
 assert.are.same({2,18},{model.cap,model.duration})
 local slot=assert(model.slot)
 local id=H.ns.VirtualState.KnownID(H.Hekili.Class.abilities.summon_hawk.id)
 local v={sample=0,two=0,unsafe=0,earliestMatch=0,latestMatch=0,neither=0,slotMismatch=0,chronMismatch=0,
  raw=0,off=0,hawk=0,arcane=0,earlyReplacement=0,arcaneExposure=0,arcaneAtCap=0,arcaneNoHawk=0,follow=0,delay=0}
 local installed,first=false,false
 -- Independent chronological reconstruction from actual cast truth, not facade slots.
 local events,seenTruth={},0
 local function sync(w)
  for i=seenTruth+1,#w.W.truth do
   local ev=w.W.truth[i]
   if ev.kind=="cast" and ev.src==w.us and ev.spell==id then events[#events+1]=ev.t end
  end
  seenTruth=#w.W.truth
 end
 local function life(at)
  local live={}
  for _,start in ipairs(events) do
   if start<=at+1e-8 then
    while #live>0 and live[1]<=start+1e-8 do table.remove(live,1) end
    if #live==2 then table.remove(live,1) end
    live[#live+1]=start+18
   end
  end
  while #live>0 and live[1]<=at+1e-8 do table.remove(live,1) end
  return live
 end
 local terminalRaw=0
 local rr=loop.run(L,seed,{duration=lane.duration,on=function(w,steps,time)
  sync(w)
  if time>loop.PULL+1 and not w.us.stopped then
   assert.are.equal(lane.boss and -1 or 60,H.ctl.level.target)
   local S=H.Hekili.State
   local q=S.query_time or H.ctl.now
   local base=steps[1].base
   local count=S.pet.hawk.count
   local remains=S.pet.hawk.remains
   assert.is_true(type(remains)=="number" and remains>=0)
   assert.is_true(type(count)=="number" and count>=0 and count<=2)
   local alive={}
   for index=slot,slot+1 do
    local key,start,dur,expiry=H.ns.VirtualState.Guardian(index)
    assert.are.equal("hawk",key)
    if dur>0 then assert.are.equal(18,dur) end
    if dur>0 and expiry>q then alive[#alive+1]=expiry-q end
   end
   table.sort(alive)
   v.sample=v.sample+1
   if #alive~=count then v.slotMismatch=v.slotMismatch+1 end
   local chronology=life(q-base)
   if #chronology~=#alive then v.chronMismatch=v.chronMismatch+1 end
   if #alive==2 then
    v.two=v.two+1
    local lo,hi=alive[1],alive[2]
    if math.abs(remains-lo)<0.25 then v.earliestMatch=v.earliestMatch+1
    elseif math.abs(remains-hi)<0.25 then v.latestMatch=v.latestMatch+1
    else v.neither=v.neither+1 end
    if lo<=6 and remains>6 then
     v.unsafe=v.unsafe+1
     if v.unsafe<=2 then print("BM49_REMAINS_EXAMPLE",profile,seed,lane.name,time,q-base,count,lo,hi,remains) end
    end
   end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   if e~=w.us or w.W.t<loop.PULL then return press(e,key,p) end
   sync(w);local at=w.W.t;local live=life(at)
   local ok,why=press(e,key,p)
   if not ok then
    if w.W.t>=w.W.stopAt then terminalRaw=terminalRaw+1 end
    v.raw=v.raw+1;print("BM49_REFUSAL",profile,seed,lane.name,at,key,why)
   elseif not e.stopped and offence[key] then
    v.off=v.off+1;if first then v.follow=v.follow+1 end;first=true
    if key=="summon_hawk" then
     v.hawk=v.hawk+1
     if #live==2 then v.earlyReplacement=v.earlyReplacement+1 end
    elseif key=="arcane_shot" then
     v.arcane=v.arcane+1
     if #live==0 then v.arcaneNoHawk=v.arcaneNoHawk+1 end
     if #live==2 then
      v.arcaneAtCap=v.arcaneAtCap+1
      local recovery=assert(p.cooldown)
      local gap=at+recovery-live[1]
      if gap>1e-6 then v.arcaneExposure=v.arcaneExposure+1;v.delay=v.delay+gap
       print("BM49_EXPOSURE",profile,seed,lane.name,at,live[1]-at,recovery,gap)
      end
     end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(initial-rr.us.power0)<1e-6);assert.is_true(v.sample>3)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 if terminalRaw>0 then print("TERMINAL_REFUSALS",profile,seed,terminalRaw) end
 assert.are.equal(raw+(excludesTerminal and terminalRaw or 0),v.raw,"independent refusal trace vs released combat counter")
 local c=rr.pressedBy or {}
 local major=(c.bestial_wrath or 0)+(c.rapid_fire or 0)+(c.blood_fury or 0)+(c.berserking or 0)+(c.use_items or 0)
 print("BM49_RESULT",profile,seed,lane.name,v.sample,v.two,v.unsafe,v.earliestMatch,v.latestMatch,v.neither,
  v.slotMismatch,v.chronMismatch,v.hawk,v.arcane,v.earlyReplacement,v.arcaneAtCap,v.arcaneExposure,v.arcaneNoHawk,
  v.delay,v.off,v.follow,rr.us.power,v.raw,major)
 if profile~="shipped" then
  assert.are.equal(0,v.raw);assert.are.equal(0,major)
  assert.is_true(v.hawk>=1)
  if lane.duration>=60 then assert.is_true(v.follow>=3) end
  if lane.yd==6 then assert.are.equal(0,(c.arcane_shot or 0)+(c.aimed_shot or 0)+(c.multi_shot or 0)+(c.serpent_sting or 0)) end
 end
 return v
end
describe("BM earliest expiry vs generic guardian remains and Arcane shared recovery",function()
 local two,unsafe,exposures=0,0,0
 for _,seed in ipairs({30417,30437,30461}) do
  for _,lane in ipairs({{name="short",yd=12,pct=1,duration=20},{name="long",yd=12,pct=1,duration=90},
   {name="quarter",yd=12,pct=0.25,duration=90},{name="deadzone",yd=6,pct=1,duration=60},
   {name="boss-quarter",yd=12,pct=0.25,duration=90,boss=true}}) do
   it(("seed %d %s"):format(seed,lane.name),function()
    trial("shipped",seed,lane)
    local a=trial("current",seed,lane)
    local b=trial("candidate",seed,lane)
    two=two+a.two+b.two;unsafe=unsafe+a.unsafe+b.unsafe
    exposures=exposures+a.arcaneExposure+b.arcaneExposure
    if lane.yd==6 or lane.boss then
     assert.are.same({a.hawk,a.arcane,a.off,a.raw},{b.hawk,b.arcane,b.off,b.raw},"guard should bypass this lane")
    end
   end)
  end
 end
 it("positive two-guardian sampling required; report outcome rather than force ambiguity",function()
  print("BM49_COVERAGE",two,unsafe,exposures)
  assert.is_true(two>0,"no natural two-guardian opportunity; blocked")
 end)
end)
