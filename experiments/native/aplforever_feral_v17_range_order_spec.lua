-- Feral v1.7: range ambiguity, independent local truth range adapter.
local loop=require("Game.harness.loop")
local headless=require("Game.harness.headless")
local F=require("Forever.helpers.druid_loop_world").Feral
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local apl={v16=read("roles/Druid/Current/APL_Druid_Feral_v1.6_Draft.txt"),v17=read("roles/Druid/Candidates/APL_Druid_Feral_v1.7_Draft.txt")}
local ff="actions.cat+=/faerie_fire,focus=2,if=action.faerie_fire.known&target.outside5&!buff.prowl.up&!debuff.faerie_fire.up"
local melee="actions.cat+=/call_action_list,name=cat_melee,if=target.within5&!buff.prowl.up"
local from=ff.."\n"..melee
local i,j=assert(apl.v16:find(from,1,true))
assert.are.equal(apl.v16:sub(1,i-1)..melee.."\n"..ff..apl.v16:sub(j+1),apl.v17)
local function install(H,profile)
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Druid_Feral","APLForever-Feral-Range-"..profile,apl[profile],F.PACK)
  for _,k in ipairs({"default","precombat","cat","cat_melee","finish","procs","builders","stealth","bear","defensives","caster"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true));assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[F.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(F.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
end
local attacks={claw=true,shred=true,rake=true,rip=true,ferocious_bite=true}
local function trial(profile,seed,lane)
 local C=setmetatable({SCENARIO="game",WORLD=setmetatable({power=lane.energy,distance=lane.yd,mobHealth=1e9},{__index=F.WORLD})},{__index=F})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 install(H,profile)
 if lane.missing then H.ctl.rangeLib="none" end
 local v={raw=0,short=0,illegal=0,core=0,firstRake=math.huge,firstFF=math.huge,uptime=0,observed=0,ff=0,first="none"}
 local installed=false
 local rr=loop.run(L,seed,{duration=45,on=function(w,_,time)
  if time>=loop.PULL and lane.missing then
   local S=H.Hekili.State
   if S.target.within5 and S.target.outside5 then v.observed=v.observed+1 end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   -- Stock Feral resolver does not enforce truth range. Independent test-only
   -- 0–5 melee/0–30 Faerie Fire envelope per released helper FERAL_RANGE.
   if e==w.us then
    if attacks[key] then p.range={0,5} elseif key=="faerie_fire" then p.range={0,30} end
   end
   local pre=p.pt and w.W.res(e,p.pt) or math.huge
   local ok,why=press(e,key,p)
   if e==w.us then
    if not ok then v.raw=v.raw+1;if v.raw<=5 then print("FERAL_V17_REFUSAL",profile,seed,lane.name,w.W.t,key,why,pre,p.cost) end end
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1 end
    if attacks[key] and lane.yd>5 then v.illegal=v.illegal+1 end
    if ok and (attacks[key] or key=="faerie_fire") and v.first=="none" then v.first=key end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-lane.energy)<1e-6)
 if lane.missing then assert.is_true(v.observed>0,"contradictory bracket not observed") end
 local ids={}
 for key,spells in pairs(C.IDS) do for _,id in ipairs(spells) do ids[id]=key end end
 local rake=H.Hekili.Class.auras.rake.id
 local endAt=loop.PULL+10
 local untilAt=loop.PULL
 for _,e in ipairs(rr.W.truth) do
  if e.src==rr.us and e.kind=="cast" then
   local key=ids[e.spell]
   if attacks[key] and e.t>=loop.PULL then v.core=v.core+1 end
   if key=="faerie_fire" then v.ff=v.ff+1;v.firstFF=math.min(v.firstFF,e.t) end
  end
  if e.kind=="aura" and e.dst and e.dst.kind=="mob" and e.aura==rake and (e.stacks or 0)>0 then
   v.firstRake=math.min(v.firstRake,e.t)
   if e.expires then
    v.uptime=v.uptime+math.max(0,math.min(e.expires,endAt)-math.max(e.t,untilAt))
    untilAt=math.max(untilAt,e.expires)
   end
  end
 end
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 v.driver=raw;v.counts=rr.pressedBy or {};v.energy=rr.us.power
 print("FERAL_V17_WORLD",profile,seed,lane.name,v.first,v.firstRake,v.firstFF,v.uptime,v.core,v.ff,v.raw,v.driver,v.short,v.illegal,v.energy,v.observed)
 if profile=="v17" then
  assert.are.equal(0,v.raw+v.driver+v.short+v.illegal)
  assert.are.equal(0,(v.counts.shifting_power or 0)+(v.counts.elunes_light or 0)+(v.counts.berserk or 0)+(v.counts.barkskin or 0))
  if lane.yd<=5 then assert.is_true(v.core>=3) else assert.is_true(v.ff>=1,"ranged FF fallback lost") end
 end
 return v
end
local lanes={
 {name="close-known",yd=4,missing=false,energy=100},
 {name="close-missing",yd=4,missing=true,energy=100},
 {name="close-empty",yd=4,missing=true,energy=0},
 {name="far-known",yd=12,missing=false,energy=100},
 {name="far-missing",yd=12,missing=true,energy=100},
}
describe("Feral v1.7 exact range-order comparison",function()
 local gains=0
 for _,seed in ipairs({97611,97621,97633}) do
  for _,lane in ipairs(lanes) do
   it(seed.." "..lane.name,function()
    trial("shipped",seed,lane)
    local a=trial("v16",seed,lane);local b=trial("v17",seed,lane)
    print("FERAL_V17_MATCH",seed,lane.name,a.first,b.first,a.firstRake,b.firstRake,a.uptime,b.uptime,a.core,b.core,a.ff,b.ff,a.raw,b.raw,a.energy,b.energy)
    if lane.name=="close-missing" then
     if b.firstRake<a.firstRake and b.uptime>a.uptime then gains=gains+1 end
     assert.is_true(b.core>=a.core-1,"no more than one displaced core cast")
    elseif lane.name=="close-empty" then
     assert.is_true(b.core>=a.core-1,"low-energy progression regression")
     assert.is_true(b.uptime>=a.uptime-0.2,"early Rake coverage regression")
    else
     assert.are.same(a.counts,b.counts);assert.are.equal(a.energy,b.energy)
     assert.are.equal(a.first,b.first);assert.are.equal(a.uptime,b.uptime)
    end
   end)
  end
 end
 it("independent early landed Rake gain",function() assert.is_true(gains>=2,"no consistent product benefit") end)
end)
describe("Feral v1.7 repeated first recommendations under partial range",function()
 local function client(profile,yd,missing,energy)
  local H=headless.new({character=F.character(),pack=F.PACK,scenario="game"})
  assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
  install(H,profile)
  H.ctl.combat=true;H.ctl.exists.target=true;H.ctl.inRange.target=true
  H.ctl.distance.target=yd;H.ctl.level.target=60
  H.ctl.exists.targettarget=true;H.ctl.unitIs.targettarget="player"
  H.ctl.power[3]=energy
  if missing then H.ctl.rangeLib="none" end
  H.Fire("PLAYER_TARGET_CHANGED");H.Fire("UPDATE_SHAPESHIFT_FORM");H.Fire("PLAYER_REGEN_DISABLED");H.Fire("UNIT_POWER_UPDATE","player","ENERGY");H.Fire("SPELL_UPDATE_USABLE")
  assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end))
  local out={};local now=H.ctl.now
  for i=1,3 do
   local ok,err=headless.cycle(H,now+i*0.2);assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
   local o=H.Hekili.Engine.Output.Primary;local rec=o.count>0 and o.recs[1]
   local pick=rec and rec.actionName or "NO_ACTION";local wait=rec and rec.time or 0
   H.Hekili.State.reset("Primary",true)
   local S=H.Hekili.State
   assert.is_true(S.buff.cat_form.up);assert.is_true(S.action.rake.known)
   if missing then assert.is_true(S.target.within5);assert.is_true(S.target.outside5) end
   assert.are.equal(yd<=5,S.action.rake.in_range)
   print("FERAL_V17_F1",profile,yd,missing,energy,i,pick,wait,S.energy.lo,tostring(S.action.rake.in_range))
   out[i]=pick
  end
  return out
 end
 for _,lane in ipairs(lanes) do
  it(lane.name,function()
   client("shipped",lane.yd,lane.missing,lane.energy)
   local a=client("v16",lane.yd,lane.missing,lane.energy)
   local b=client("v17",lane.yd,lane.missing,lane.energy)
   if lane.name=="close-missing" then
    for i=1,3 do assert.are.equal("faerie_fire",a[i]);assert.are.equal("rake",b[i]) end
   elseif lane.yd>5 then
    for i=1,3 do assert.are.equal("faerie_fire",b[i]) end
   elseif lane.name=="close-known" then assert.are.same(a,b) end
  end)
 end
end)
