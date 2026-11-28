-- COSMOS-MMSV-HAWK-DEADZONE-v1. Two independent kit/range policies; no production edit.
local loop=require("Game.harness.loop")
local hunter=require("Forever.helpers.hunter_world")
local ws=require("Forever.helpers.wowsims")
local learn=ws.learn("HUNTER")
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local specs={
 {id="Hunter_Marksmanship",name="MM",stock=hunter.MarksmanshipTurret,normal=12,hawkKnown=false,
  current="roles/Hunter/Current/APL_Hunter_Marksmanship_DPS_v1.0_Draft.txt",candidate="roles/Hunter/Candidates/APL_Hunter_Marksmanship_v1.1_Draft.txt"},
 {id="Hunter_Survival",name="SV",stock=hunter.SurvivalMelee,normal=5,hawkKnown=true,
  current="roles/Hunter/Current/APL_Hunter_Survival_DPS_v1.0_Draft.txt",candidate="roles/Hunter/Candidates/APL_Hunter_Survival_v1.1_Draft.txt"}
}
for _,sp in ipairs(specs) do
 sp.apl={current=read(sp.current),candidate=read(sp.candidate)}
 local anchor="actions+=/call_action_list,name=ranged,if=target.outside8"
 local n
 sp.apl.hawk,n=sp.apl.candidate:gsub("actions%+=/call_action_list,name=ranged,if=target%.outside8",anchor.."\nactions+=/summon_hawk,if=action.summon_hawk.known&action.summon_hawk.in_range&!target.within5&!target.outside8&pet.hawk.count<2")
 assert.are.equal(1,n,"single independent range fallback")
 if sp.name=="SV" then
  local stored=read("roles/Hunter/Candidates/APL_Hunter_Survival_v1.2_Draft.txt")
  assert.are.equal(sp.apl.hawk,stored,"full stored v1.2 exact tested variant")
  sp.apl.hawk=stored
 end
end
local function trial(sp,profile,seed,yd,pct,level)
 local stock=sp.stock
 if level then
  assert.are.equal("SV",sp.name)
  stock=ws.content(stock,{pack=stock.PACK,level=level,learn=learn,talents=ws.header("hunter_survival_melee").talents,race=ws.race("hunter_survival_melee")})
 end
 local initial=stock.WORLD.max*pct/100
 local C=setmetatable({WORLD=setmetatable({power=initial,distance=yd,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL(sp.id,"APLForever-MMSV-Gap-"..profile,sp.apl[profile],C.PACK)
  for _,k in ipairs({"precombat","default","melee","ranged","major_cooldowns"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local known=sp.hawkKnown and (not level or level>=25)
 assert.are.equal(known,H.Hekili.State:IsKnown("summon_hawk"),"source kit known/unlearned control")
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local v={raw=0,short=0,hawk=0,illegal=0,accepted=0,actual=0,raptor=0,cancel=0,auto=0}
 local ranged={sniper_shot=true,aimed_shot=true,multi_shot=true,serpent_sting=true,arcane_shot=true}
 local melee={raptor_strike=true,mongoose_bite=true,strider_kick=true}
 local installed=false
 local rr=loop.run(L,seed,{duration=95,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1 end
    if yd==6 and (ranged[key] or melee[key]) then v.illegal=v.illegal+1 end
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
 print("MMSV_GAP_WORLD",sp.name,profile,seed,yd,pct,v.accepted,v.actual,v.hawk,v.raptor,v.cancel,v.auto,v.raw,v.short,v.illegal,v.mana,level or 60)
 if profile~="shipped" then
  assert.are.equal(0,(by.rapid_fire or 0)+(by.blood_fury or 0)+(by.berserking or 0)+(by.use_items or 0)+(by.elunes_light or 0),"Major OFF")
 end
 return v
end
describe("COSMOS-MMSV-HAWK-DEADZONE-v1",function()
 for _,sp in ipairs(specs) do
  for _,seed in ipairs({50311,50321,50333}) do
   for _,lane in ipairs({{sp.normal,100},{sp.normal,0},{6,25}}) do
    local yd,pct=lane[1],lane[2]
    it(sp.name.." seed "..seed.." distance "..yd.." Mana "..pct,function()
     local got={}
     for _,p in ipairs({"shipped","current","candidate","hawk"}) do got[p]=trial(sp,p,seed,yd,pct) end
     local a,b,c=got.current,got.candidate,got.hawk
     print("MMSV_GAP_MATCH",sp.name,seed,yd,pct,a.actual,b.actual,c.actual,b.hawk,c.hawk,b.raptor,c.raptor,b.raw,c.raw,b.short,c.short)
     for _,v in ipairs({b,c}) do assert.are.equal(0,v.raw);assert.are.equal(0,v.short) end
     if yd==6 then
      assert.are.equal(0,b.illegal);assert.are.equal(0,c.illegal)
      if sp.hawkKnown then
       assert.is_true(c.hawk>=1,"legal dead-zone Hawk opportunity not reached")
      else
       assert.are.equal(0,c.hawk,"unlearned Hawk cast")
       assert.are.same(b.counts,c.counts,"unlearned Hawk fallback changed requests")
       assert.are.equal(b.mana,c.mana)
      end
     else
      assert.are.same(b.counts,c.counts,"normal-range policy changed")
      assert.are.equal(b.mana,c.mana)
      assert.is_true(c.actual+c.raptor>=4,"normal-range actual offensive follow-ons")
     end
    end)
   end
  end
 end
end)

-- Holdout: no assumed rank or artificial Mana replenishment. Source levelling
-- helper inherits synthetic pool size and truncates talent build, not a player guide.
describe("COSMOS-SV-HAWK-BOUNDARY-v1",function()
 local sp=specs[2]
 for _,seed in ipairs({60411,60421,60433}) do
  for _,lane in ipairs({{24,6,25},{25,6,25},{25,6,0},{60,6,0},{60,5,25},{60,8,25}}) do
   local level,yd,pct=unpack(lane)
   it("SV holdout "..seed.." level "..level.." distance "..yd.." Mana "..pct,function()
    local g={}
    for _,profile in ipairs({"shipped","current","candidate","hawk"}) do
     g[profile]=trial(sp,profile,seed,yd,pct,level<60 and level or nil)
    end
    local b,c=g.candidate,g.hawk
    for _,v in ipairs({b,c}) do assert.are.equal(0,v.raw);assert.are.equal(0,v.short) end
    if yd==6 then
     assert.are.equal(0,b.illegal);assert.are.equal(0,c.illegal)
     if level>=25 then
      assert.is_true(c.hawk>=1,"learned Hawk did not progress at six yards")
      assert.are.equal(0,b.hawk,"existing dead-zone baseline changed")
     else
      assert.are.equal(0,c.hawk,"unlearned Hawk used")
      assert.are.same(b.counts,c.counts)
      assert.are.equal(b.mana,c.mana)
     end
    elseif yd==5 then
     assert.are.same(b.counts,c.counts,"melee boundary changed")
     assert.are.equal(b.mana,c.mana)
    end
    -- Exact 8yd is measured separately; do not assume range predicate inclusivity.
    print("SV_HAWK_HOLDOUT",seed,level,yd,pct,b.actual,c.actual,b.hawk,c.hawk,b.raptor,c.raptor,b.raw,c.raw,b.mana,c.mana)
   end)
  end
 end
end)
