-- COSMOS-HUNTER-UNKNOWN-MELEE-v1. Independent missing range bracket fault; no production edit.
local loop=require("Game.harness.loop")
local hunter=require("Forever.helpers.hunter_world")
local ws=require("Forever.helpers.wowsims")
local learn=ws.learn("HUNTER")
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local specs={
 {id="Hunter_BeastMastery",name="BM",stock=hunter.BeastMasteryTurret,hawkKnown=true,
 current="roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt",candidate="roles/Hunter/Candidates/APL_Hunter_BeastMastery_v1.5_Draft.txt"},
 {id="Hunter_Marksmanship",name="MM",stock=hunter.MarksmanshipTurret,hawkKnown=false,
 current="roles/Hunter/Current/APL_Hunter_Marksmanship_DPS_v1.0_Draft.txt",candidate="roles/Hunter/Candidates/APL_Hunter_Marksmanship_v1.1_Draft.txt"},
 {id="Hunter_Survival",name="SV",stock=hunter.SurvivalMelee,hawkKnown=true,
 current="roles/Hunter/Current/APL_Hunter_Survival_DPS_v1.0_Draft.txt",candidate="roles/Hunter/Candidates/APL_Hunter_Survival_v1.2_Draft.txt"}
}
for _,sp in ipairs(specs) do
 sp.apl={current=read(sp.current),candidate=read(sp.candidate)}
 local n
 sp.apl.hawk,n=sp.apl.candidate:gsub("actions%+=/call_action_list,name=melee,if=target%.within5","actions+=/call_action_list,name=melee,if=target.within5&!target.outside5")
 assert.are.equal(1,n,"single melee branch confirmation guard")
 if sp.name=="SV" then
  sp.apl.proxy,n=sp.apl.candidate:gsub("actions%+=/call_action_list,name=melee,if=target%.within5","actions+=/call_action_list,name=melee,if=target.within5&(!target.outside5|(action.strider_kick.known&action.strider_kick.in_range))")
  assert.are.equal(1,n,"single independently ranged melee proxy")
 end
end
local function trial(sp,profile,seed,yd,pct,missing)
 local stock=sp.stock
 local initial=stock.WORLD.max*pct/100
 local C=setmetatable({WORLD=setmetatable({power=initial,distance=yd,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL(sp.id,"APLForever-MMSV-Gap-"..profile,sp.apl[profile],C.PACK)
  for _,k in ipairs({"precombat","default","melee","major_cooldowns"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local known=sp.hawkKnown
 if profile=="proxy" then assert.is_true(H.Hekili.State:IsKnown("strider_kick"),"source melee proxy learned control") end
 assert.are.equal(known,H.Hekili.State:IsKnown("summon_hawk"),"source kit known/unlearned control")
 if missing then H.ctl.rangeLib="none" end
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local v={raw=0,short=0,hawk=0,illegal=0,accepted=0,actual=0,raptor=0,cancel=0,auto=0}
 local ranged={sniper_shot=true,aimed_shot=true,multi_shot=true,serpent_sting=true,arcane_shot=true}
 local melee={raptor_strike=true,mongoose_bite=true,strider_kick=true}
 local installed=false
 local observed=0
 local rr=loop.run(L,seed,{duration=65,on=function(w,_,time)
  if time>=loop.PULL and missing then
   local target=H.Hekili.State.target
   if target.within5 and target.outside5 then observed=observed+1 end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1 end
    if (yd>5 and melee[key]) or (yd<8 and ranged[key]) then v.illegal=v.illegal+1 end
    if ok then v.accepted=v.accepted+1
    else
     v.raw=v.raw+1
     if v.raw<=5 then print("MMSV_GAP_REFUSAL",sp.name,profile,seed,yd,pct,w.W.t,key,why,pre,p.cost) end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-initial)<1e-6)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 assert.are.equal(raw,v.raw)
 local keys={}
 for key,ids in pairs(C.IDS) do for _,id in ipairs(ids) do keys[id]=key end end
 for _,ev in ipairs(rr.W.truth) do
  if ev.src==rr.us and ev.t>=loop.PULL then
   local key=keys[ev.spell]
   if ev.kind=="cast" then
    if ev.spell==75 then v.auto=v.auto+1 end
    if ranged[key] or (melee[key] and key~="raptor_strike") or key=="immolation_trap" or key=="summon_hawk" then v.actual=v.actual+1 end
    if key=="summon_hawk" then v.hawk=v.hawk+1 end
   elseif key=="raptor_strike" and ev.kind=="strike" then v.raptor=v.raptor+1
   elseif key=="raptor_strike" and ev.kind=="unqueue" then v.cancel=v.cancel+1 end
  end
 end
 local by=rr.pressedBy or {}
 v.counts=by;v.mana=rr.us.power
 v.observed=observed
 if missing then assert.is_true(observed>0,"missing bracket contradiction was not observed") end
 print("HUNTER_UNKNOWN_WORLD",sp.name,profile,seed,yd,pct,missing,v.accepted,v.actual,v.hawk,v.raptor,v.cancel,v.auto,v.raw,v.short,v.illegal,v.mana,observed)
 if profile~="shipped" then
  assert.are.equal(0,(by.rapid_fire or 0)+(by.blood_fury or 0)+(by.berserking or 0)+(by.use_items or 0)+(by.elunes_light or 0),"Major OFF")
 end
 return v
end
describe("COSMOS-HUNTER-UNKNOWN-MELEE-v1",function()
 for _,sp in ipairs(specs) do
  for _,seed in ipairs({70411,70421,70433}) do
   for _,lane in ipairs({{5,false},{12,false},{5,true},{6,true},{12,true}}) do
    local yd,missing=unpack(lane)
    it(sp.name.." seed "..seed.." distance "..yd.." missing "..tostring(missing),function()
     local g={}
     for _,profile in ipairs({"shipped","current","candidate","hawk"}) do
      g[profile]=trial(sp,profile,seed,yd,100,missing)
     end
     local b,c=g.candidate,g.hawk
     print("HUNTER_UNKNOWN_MATCH",sp.name,seed,yd,missing,b.actual,c.actual,b.hawk,c.hawk,b.raptor,c.raptor,b.raw,c.raw,b.short,c.short,b.illegal,c.illegal,b.mana,c.mana)
     assert.are.equal(0,c.raw,"strict experimental raw safety")
     assert.are.equal(0,c.short)
     assert.are.equal(0,c.illegal)
     if not missing then
      assert.are.same(b.counts,c.counts,"known melee control changed")
      assert.are.equal(b.mana,c.mana)
      if sp.name=="MM" and yd==5 then
       assert.is_false(g.hawk.counts.raptor_strike~=nil,"turret negative melee control")
       assert.are.equal(0,c.actual+c.raptor)
      else assert.is_true(c.actual+c.raptor>=4) end
     elseif yd==12 then
      assert.is_true(c.actual>=4,"ranged progression lost")
     end
     -- Actual in-melee with missing bracket is a risk/control, not a presumed improvement.
     -- Require no unsafe press; preserve loss of actual melee swings if any.
    end)
   end
  end
 end
end)

-- The first guard blocks valid unknown-bracket melee, so only test a source kit
-- with a separately learned ordinary melee spell that has a modeled range answer.
-- This does not prove a secret or nil spell-specific range is safe.
describe("COSMOS-SV-MELEE-PROXY-v1",function()
 local sp=specs[3]
 for _,seed in ipairs({80411,80421,80433}) do
  for _,lane in ipairs({{5,false},{5,true},{6,true},{12,true}}) do
   local yd,missing=unpack(lane)
   it("SV proxy "..seed.." distance "..yd.." missing "..tostring(missing),function()
    local b=trial(sp,"candidate",seed,yd,100,missing)
    local c=trial(sp,"hawk",seed,yd,100,missing)
    local d=trial(sp,"proxy",seed,yd,100,missing)
    print("SV_MELEE_PROXY",seed,yd,missing,b.actual,c.actual,d.actual,b.raptor,c.raptor,d.raptor,b.raw,c.raw,d.raw,b.illegal,c.illegal,d.illegal,b.mana,c.mana,d.mana)
    assert.are.equal(0,d.raw);assert.are.equal(0,d.short);assert.are.equal(0,d.illegal)
    if yd==5 then
     assert.are.same(b.counts,d.counts,"must retain valid melee action counts")
     assert.are.equal(b.mana,d.mana)
     assert.is_true(d.raptor>=1,"actual melee strike positive control")
    else
     assert.is_true(d.actual>=4,"legal follow-on progression")
     assert.are.equal(0,d.raptor)
    end
   end)
  end
 end
end)
