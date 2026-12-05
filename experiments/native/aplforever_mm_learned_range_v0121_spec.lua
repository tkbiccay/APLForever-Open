-- MM learned melee-kit range recovery: independent same-class reproduction, no stored revision.
local loop=require("Game.harness.loop")
local hunter=require("Forever.helpers.hunter_world")
local ws=require("Forever.helpers.wowsims")
local learn=ws.learn("HUNTER")
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
-- Independent MM reproduction; candidate v1.1 pet intent preserved in test-only variant.
local sp={id="Hunter_Marksmanship",name="MM",stock=hunter.MarksmanshipTurret,hawkKnown=false,
 apl={current=read("roles/Hunter/Current/APL_Hunter_Marksmanship_DPS_v1.0_Draft.txt"),candidate=read("roles/Hunter/Archive/APL_Hunter_Marksmanship_v1.1_Draft.txt")}}
local n
sp.apl.guarded,n=sp.apl.candidate:gsub("actions%+=/call_action_list,name=melee,if=target%.within5","actions+=/call_action_list,name=melee,if=target.within5&(!target.outside5|!action.wing_clip.known|action.wing_clip.in_range)")
assert.are.equal(1,n,"one in-memory change only")
local stored=read("roles/Hunter/Candidates/APL_Hunter_Marksmanship_v1.2_Draft.txt")
assert.are.equal(sp.apl.guarded,stored,"exact full stored v1.2 differs from measured guard")
sp.apl.guarded=stored
local function trial(sp,profile,seed,yd,pct,missing)
 local stock=ws.content(sp.stock,{level=60,learn=learn,kit={"raptor_strike","wing_clip"}})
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
 assert.is_true(H.Hekili.State:IsKnown("wing_clip"),"source learned range proxy control")
 assert.are.equal(known,H.Hekili.State:IsKnown("summon_hawk"),"source kit known/unlearned control")
 assert.is_true(H.Hekili.State:IsKnown("raptor_strike"))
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
 local r=H.Hekili.Class.abilities.raptor_strike;keys[r.id]="raptor_strike";for _,id in ipairs(type(r.copy)=="table" and r.copy or {r.copy}) do keys[id]="raptor_strike" end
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

describe("MM learned-kit partial bracket safety",function()
 for _,seed in ipairs({96211,96221,96233}) do
  for _,lane in ipairs({{5,false},{12,false},{5,true},{6,true},{12,true}}) do
   local yd,missing=unpack(lane)
   it("seed "..seed.." distance "..yd.." missing "..tostring(missing),function()
    local g={}
    for _,profile in ipairs({"shipped","current","candidate","guarded"}) do g[profile]=trial(sp,profile,seed,yd,100,missing) end
    local a,b=g.candidate,g.guarded
    print("MM_RANGE_MATCH",seed,yd,missing,a.actual,b.actual,a.raptor,b.raptor,a.raw,b.raw,a.short,b.short,a.illegal,b.illegal,a.mana,b.mana)
    assert.are.equal(0,b.raw);assert.are.equal(0,b.short);assert.are.equal(0,b.illegal)
    if not missing or yd==5 then
     assert.are.same(a.counts,b.counts);assert.are.equal(a.mana,b.mana)
     assert.are.equal(a.raw,b.raw);assert.are.equal(a.raptor,b.raptor)
     assert.is_true(b.actual+b.raptor>=4)
     if yd==5 then assert.is_true(b.raptor>0,"actual legal melee strike parity") end
    else
     assert.is_true(a.raw>0 and a.illegal>0,"reproduce actual candidate defect")
     assert.are.equal(0,b.raptor)
     if yd==6 then
      -- MM turret fixture does not know Hawk; do not manufacture a filler.
      assert.are.equal(0,b.actual,"unlearned Hawk + genuine 5-8 yd deadzone")
     else
      assert.is_true(b.actual>=4,"actual legal ranged follow-on")
     end
    end
   end)
  end
 end
end)

describe("MM learned Wing Clip range boundary",function()
 local headless=require("Game.harness.headless")
 assert.are.equal(12,learn[2974])
 local function client(profile,level,yd,missingSpell)
  local C=ws.content(sp.stock,{pack=sp.stock.PACK,level=level,learn=learn,kit={"raptor_strike","wing_clip"},talents=ws.header("hunter_marksmanship_turret").talents,race=ws.race("hunter_marksmanship_turret")})
  local H=headless.new({character=C.character(),pack=C.PACK})
  assert.are.same({},H.loadErrors)
  local lists,warnings=H.Hekili:ImportSimcAPL(sp.id,"APLForever-MM-Range-"..profile,sp.apl[profile],C.PACK)
  assert.is_table(lists.default)
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  local t=H.Hekili.DB.profile.toggles
  t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
  t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
  t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
  H.ctl.distance.target=yd;H.ctl.rangeLib="none"
  H.ctl.level.target=level;H.ctl.inRange.target=true
  H.ctl.exists.pet=true;H.ctl.dead.pet=false
  H.ctl.auras.target.HARMFUL={{name="Aura 1130",icon=0,spellId=1130,applications=1,duration=120,expirationTime=H.ctl.now+120,sourceUnit="player",isFromPlayerOrPlayerPet=true}}
  H.ctl.auras.player.HELPFUL={{name="Aura 13165",icon=0,spellId=13165,applications=1,duration=120,expirationTime=H.ctl.now+120,sourceUnit="player",isFromPlayerOrPlayerPet=true}}
  H.Fire("PLAYER_TARGET_CHANGED");H.Fire("UNIT_AURA","player");H.Fire("UNIT_AURA","target");H.Fire("UNIT_PET","player")
  local state=H.Hekili.State
  assert.are.equal(level>=12,state:IsKnown("wing_clip"))
  assert.is_true(state:IsKnown("raptor_strike"))
  assert.is_false(state:IsKnown("summon_hawk"),"MM turret Hawk not in learned kit")
  if missingSpell then
   local a=H.Hekili.Class.abilities.wing_clip
   for _,id in ipairs({a.id,unpack(type(a.copy)=="table" and a.copy or {a.copy})}) do H.ctl.ranges[id]={0,0} end
  end
  H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED")
  H.Fire("SPELL_UPDATE_USABLE");H.Fire("SPELL_UPDATE_COOLDOWN")
  assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end))
  local seen={};local now=H.ctl.now
  for i=1,3 do
   now=now+0.2
   local ok,err=headless.cycle(H,now);assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
   local o=H.Hekili.Engine.Output.Primary
   local rec=o.count>0 and o.recs[1]
   local v={name=rec and rec.actionName or "NO_ACTION",delay=rec and rec.delay or -1,wing=state.action.wing_clip.in_range}
   assert.is_true(state.target.within5);assert.is_true(state.target.outside5)
   print("MM_RANGE_F1",profile,level,yd,missingSpell,i,v.name,v.delay,tostring(v.wing))
   seen[i]=v
  end
  return seen
 end
 for _,case in ipairs({{11,6,false},{12,5,false},{12,6,false},{60,5,false},{60,6,false},{60,6,true}}) do
  local level,yd,missingSpell=unpack(case)
  it("L"..level.." "..yd.." missing spell "..tostring(missingSpell),function()
   local a,b=client("candidate",level,yd,missingSpell),client("guarded",level,yd,missingSpell)
   for i,v in ipairs(b) do
    if level<12 or missingSpell or yd==5 then
     assert.are.equal(a[i].name,v.name);assert.are.equal(a[i].delay,v.delay)
    else
     assert.is_false(v.wing);assert.is_true(v.name~="raptor_strike")
     assert.are.equal("NO_ACTION",v.name,"unlearned Hawk / no legal manual attack at6yd")
    end
   end
  end)
 end
end)
