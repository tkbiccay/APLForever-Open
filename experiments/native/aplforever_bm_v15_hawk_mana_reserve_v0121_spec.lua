-- BM v1.5 weekend experimental one-Hawk reserve, no new production engine code.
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
local old="actions+=/arcane_shot,if=target.outside8&action.arcane_shot.in_range"
local extra="&(!action.summon_hawk.known|boss|mana.lo>=action.arcane_shot.cost+action.summon_hawk.cost)"
local expected,n=current:gsub("actions%+=/arcane_shot,if=target%.outside8&action%.arcane_shot%.in_range",old..extra)
assert.are.equal(1,n);assert.are.equal(expected,candidate)
local function trial(profile,seed,case)
 local initial=stock.WORLD.max*case.pct
 local C=setmetatable({WORLD=setmetatable({distance=case.yd,power=initial,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Hunter_BeastMastery","APLForever-BM15-"..profile,profile=="current" and current or candidate,C.PACK)
  for _,k in ipairs({"precombat","default","melee","major_cooldowns"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.movement.value=false
 local trace={raw=0,offence=0,post=0,hawk=0,arcane=0,cost=0,low=0,arcaneLow=0,autos=0,seen=false}
 local installed=false
 local terminalRaw=0
 local rr=loop.run(L,seed,{duration=case.duration,on=function(w,_,time)
  if time>=loop.PULL and w.us.power<400 then trace.low=trace.low+1 end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local mana=e.power;local left=math.max(0,(e.castUntil or 0)-w.W.t)
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if not ok then
     if w.W.t>=w.W.stopAt then terminalRaw=terminalRaw+1 end
     trace.raw=trace.raw+1;print("BM15_REFUSAL",profile,seed,case.name,w.W.t,key,why,left)
    elseif key=="summon_hawk" or key=="arcane_shot" or key=="serpent_sting" or key=="aimed_shot" or key=="multi_shot" then
     trace.offence=trace.offence+1;trace.cost=trace.cost+(p.cost or 0)
     if trace.seen and key~="summon_hawk" then trace.post=trace.post+1 end
     if key=="summon_hawk" then trace.hawk=trace.hawk+1;trace.seen=true end
     if key=="arcane_shot" then
      trace.arcane=trace.arcane+1
      if mana<2*(p.cost or 0) then trace.arcaneLow=trace.arcaneLow+1 end
      print("BM15_ARCANE",profile,seed,case.name,w.W.t,mana,p.cost)
     end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-initial)<1e-6)
 local c=rr.pressedBy or {};local raw=0
 for _,n in pairs(rr.refused or {}) do raw=raw+n end
 if terminalRaw>0 then print("TERMINAL_REFUSALS",profile,seed,terminalRaw) end
 assert.are.equal(raw+(excludesTerminal and terminalRaw or 0),trace.raw,"independent refusal trace vs released combat counter")
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us and ev.spell==75 then trace.autos=trace.autos+1 end
 end
 local major=(c.bestial_wrath or 0)+(c.rapid_fire or 0)+(c.blood_fury or 0)+(c.berserking or 0)+(c.use_items or 0)
 trace.mana=rr.us.power;trace.counts=c
 print("BM15_RESULT",profile,seed,case.name,rr.presses,trace.raw,trace.offence,trace.hawk,trace.arcane,trace.arcaneLow,trace.post,trace.autos,trace.cost,trace.mana,trace.low,major)
 if profile~="shipped" then
  assert.are.equal(0,trace.raw,"actual refused press");assert.are.equal(0,major,"Major OFF violated")
  assert.is_true((c.summon_hawk or 0)>=1,"no legal Hawk")
  assert.is_true(trace.offence>=4,"no first plus three accepted offensive actions")
  if case.yd==6 then
   assert.are.equal(0,(c.arcane_shot or 0)+(c.aimed_shot or 0)+(c.multi_shot or 0)+(c.serpent_sting or 0))
  elseif case.pct==1 then assert.is_true(trace.post>=3,"no subsequent non-Hawk offensive casts") end
 end
 return trace
end
describe("BM exact v1.4 vs weekend v1.5 resource reserve",function()
 for _,seed in ipairs({30417,30437,30461}) do
  for _,case in ipairs({{name="ranged-full",yd=12,pct=1,duration=90},{name="ranged-quarter",yd=12,pct=0.25,duration=90},{name="deadzone",yd=6,pct=1,duration=60}}) do
   it(case.name.." seed "..seed,function()
    local shipped=trial("shipped",seed,case)
    local base=trial("current",seed,case)
    local next=trial("candidate",seed,case)
    print("BM15_MATCH",case.name,seed,base.hawk,next.hawk,base.arcane,next.arcane,base.arcaneLow,next.arcaneLow,base.mana,next.mana,base.offence,next.offence,base.autos,next.autos)
    if case.yd==6 then assert.are.same(base.counts,next.counts,"out-of-range Arcane guard changed six-yard behaviour") end
   end)
  end
 end
end)
