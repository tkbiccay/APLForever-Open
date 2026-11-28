-- COSMOS-BM-MANA-PROGRESSION-v1: source-native zero/full starting Mana, actual regen, all reachable paid actions.
local loop=require("Game.harness.loop")
local stock=assert(require("Forever.helpers.hunter_world").BeastMasteryTurret)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local current=read("roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt")
local candidate=read("roles/Hunter/Candidates/APL_Hunter_BeastMastery_v1.5_Draft.txt")
local old="actions+=/arcane_shot,if=target.outside8&action.arcane_shot.in_range"
local extra="&(!action.summon_hawk.known|boss|mana.lo>=action.arcane_shot.cost+action.summon_hawk.cost)"
local expected,n=current:gsub("actions%+=/arcane_shot,if=target%.outside8&action%.arcane_shot%.in_range",old..extra)
assert.are.equal(1,n);assert.are.equal(expected,candidate)
local function trial(profile,seed,case)
 local initial=stock.WORLD.max*case.pct
 local C=setmetatable({WORLD=setmetatable({distance=12,power=initial,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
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
 t.cooldowns.value=case.major;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.movement.value=false;t.interrupts.value=false
 local S=H.Hekili.State
 assert.is_true(S:IsKnown("summon_hawk") and S:IsKnown("bestial_wrath"),"positive high-kit control")
 assert.is_true(S:IsKnown("arcane_shot") and S:IsKnown("aimed_shot") and S:IsKnown("serpent_sting"))
 local trace={raw=0,offence=0,post=0,hawk=0,arcane=0,cost=0,low=0,arcaneLow=0,autos=0,seen=false,actual=0,actualHawk=0,actualArcane=0,actualPost=0,actualCost=0,idle=0}
 local installed=false
 local firstPaid,short,positiveWait,readyShort=nil,0,0,0
 local preShort,postSpend,unpaired=0,0,0
 local lastPress
 local rr=loop.run(L,seed,{duration=case.duration,on=function(w,_,time)
  if time>=loop.PULL and w.us.power<400 then trace.low=trace.low+1 end
  if time>=loop.PULL then
   local rec=H.Hekili.Engine.Output.Primary.recs[1]
   if rec and type(rec.cost)=="number" and rec.cost>0 and rec.resource_type=="mana" and w.us.power+1e-6<rec.cost then
    short=short+1
    if type(rec.delay)=="number" and rec.delay>0.05 then positiveWait=positiveWait+1
    elseif type(rec.delay)=="number" then
     readyShort=readyShort+1
     -- The upstream o.on callback runs AFTER this tick's press. Distinguish a spent
     -- resource from a genuinely short pre-press read, never feed truth into APL.
     local paired=lastPress and math.abs(lastPress.t-time)<1e-6 and lastPress.key==rec.actionName
     local spent=paired and lastPress.ok and lastPress.pre+1e-6>=rec.cost and lastPress.post+1e-6<rec.cost
     if spent then postSpend=postSpend+1 else unpaired=unpaired+1 end
     print("BM_POST_POLL_SHORT",profile,seed,case.name,time,rec.actionName,rec.cost,rec.delay,w.us.power,tostring(paired),tostring(spent),paired and lastPress.pre or "none",paired and lastPress.post or "none")
    end
   end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local mana=e.power;local left=math.max(0,(e.castUntil or 0)-w.W.t)
   local pre=w.W.res(e,p.pt)
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    lastPress={t=w.W.t,key=key,pre=pre,post=w.W.res(e,p.pt),ok=ok}
    if (p.cost or 0)>pre+1e-6 then
     preShort=preShort+1
     print("BM_PRE_PRESS_SHORT",profile,seed,case.name,w.W.t,key,pre,p.cost,ok,why or "none")
    end
    if ok and (p.cost or 0)>0 and not firstPaid then
     firstPaid={time=w.W.t,mana=mana,key=key,cost=p.cost}
     print("BM_FIRST_PAID",profile,seed,case.name,w.W.t,key,mana,p.cost)
    end
    if not ok then trace.raw=trace.raw+1;print("BM15_REFUSAL",profile,seed,case.name,w.W.t,key,why,left)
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
 assert.are.equal(raw,trace.raw)
 local keys={}
 for key,ids in pairs(stock.IDS) do for _,id in ipairs(ids) do keys[id]=key end end
 local first=false
 local offence={summon_hawk=true,arcane_shot=true,serpent_sting=true,aimed_shot=true,multi_shot=true,raptor_strike=true,mongoose_bite=true,strider_kick=true}
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL then
   local key=keys[ev.spell]
   if ev.spell==75 then trace.autos=trace.autos+1 end
   if offence[key] then
    trace.actual=trace.actual+1;trace.actualCost=trace.actualCost+(ev.cost or 0)
    if first then trace.actualPost=trace.actualPost+1 end;first=true
    if key=="summon_hawk" then trace.actualHawk=trace.actualHawk+1 end
    if key=="arcane_shot" then trace.actualArcane=trace.actualArcane+1 end
   end
  end
 end
 local major=(c.bestial_wrath or 0)+(c.rapid_fire or 0)+(c.blood_fury or 0)+(c.berserking or 0)+(c.use_items or 0)
 trace.mana=rr.us.power;trace.counts=c
 trace.major=major;trace.initial=initial
 print("BM_MANA_PROGRESSION",profile,seed,case.name,initial,rr.presses,raw,trace.actual,trace.actualPost,trace.actualHawk,trace.actualArcane,trace.autos,trace.actualCost,trace.mana,trace.low,major,c.bestial_wrath or 0,c.rapid_fire or 0,short,positiveWait,readyShort)
 print("BM_ALIGNMENT",profile,seed,case.name,preShort,readyShort,postSpend,unpaired)
 assert.are.equal(readyShort,postSpend+unpaired)
 if profile~="shipped" then
  assert.are.equal(0,preShort,"actual pre-press cost exceeds true Mana")
  if not case.major then assert.are.equal(0,major,"Major OFF") end
  assert.are.equal(0,raw,"custom source-refused press")
  assert.is_not_nil(firstPaid,"no paid cast request after regeneration")
  assert.is_true(trace.actualPost>=3,"failed three actual offensive follow-ons")
  if case.major and case.pct==1 then assert.is_true((c.bestial_wrath or 0)>=1,"healthy full Mana BW control") end
 end
 return trace
end
describe("COSMOS-BM-MANA-PROGRESSION-v1",function()
 for _,seed in ipairs({40111,40123,40127}) do
  for _,pct in ipairs({0,1}) do
   for _,major in ipairs({false,true}) do
    local case={name="mana"..pct.."-major"..tostring(major),pct=pct,major=major,duration=95}
    it("seed "..seed.." "..case.name,function()
     local shipped=trial("shipped",seed,case)
     local base=trial("current",seed,case)
     local next=trial("candidate",seed,case)
     print("BM_MANA_MATCH",seed,pct,major,shipped.actual,base.actual,next.actual,base.actualHawk,next.actualHawk,base.actualArcane,next.actualArcane,base.mana,next.mana,base.major,next.major)
    end)
   end
  end
 end
end)
