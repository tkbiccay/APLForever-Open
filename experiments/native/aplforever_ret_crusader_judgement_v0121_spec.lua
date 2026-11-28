-- #48: actual Crusader Judgement target aura, separate from the engine's prediction.
local loop=require("Game.harness.loop")
local stock=assert(require("Forever.helpers.paladin_world").Retribution)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(p)
 local f=assert(io.open(root.."/"..p,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local files={
 current=read("roles/Paladin/Current/APL_Paladin_Retribution_DPS_v1.0_Draft.txt"),
 v12=read("roles/Paladin/Candidates/APL_Paladin_Retribution_v1.2_Draft.txt"),
 v13=read("roles/Paladin/Candidates/APL_Paladin_Retribution_v1.3_Draft.txt")
}
local offence={judgement=true,holy_strike=true,exorcism=true,hammer_of_wrath=true,consecration=true,holy_shock=true}
local function trial(profile,seed,lane,adapter)
 local initial=stock.WORLD.max*lane.pct
 local id,sealId,duration
 local v={crusaderCast=0,crusaderJudged=0,applied=0,refresh=0,expired=0,landed=0,offence=0,follow=0,
  post=0,raw=0,samples=0,falseUp=0,falseDown=0,importWarning=0}
 local C=setmetatable({WORLD=setmetatable({power=initial,distance=4,targetLevel=lane.boss and -1 or 60,
  mobHealth=1e9,attackers=1,script=function(W,us)
   stock.WORLD.script(W,us);W.moveTo(us,4)
   local landed=assert(us.landed)
   us.landed=function(world,act,hand)
    landed(world,act,hand)
    if act=="WOUND" and hand==1 then
     v.landed=v.landed+1
     local dst=us.target
     local a=dst and dst.auras[id]
     if adapter and a and a.expires>world.t then
      world.applyAura(dst,id,duration,1,1)
      v.refresh=v.refresh+1
     end
    end
   end
  end},{__index=stock.WORLD})},{__index=stock})
 local original=stock.resolve
 C.resolve=function(key,H,e)
  local p=original(key,H,e)
  if key=="judgement" then
   local effect=assert(p.effect)
   p.effect=function(W,actor)
    local a=actor.auras[sealId]
    local crusader=a~=nil and a.expires>W.t
    local dst=actor.target
    effect(W,actor)
    if crusader then
     assert.are.equal(a,actor.auras[sealId],"Judgement must not consume the seal")
     v.crusaderJudged=v.crusaderJudged+1
     assert.is_truthy(dst)
     if adapter then
      -- Stock effect preserved; add only independently source-backed target aura.
      W.applyAura(dst,id,duration,1,1);v.applied=v.applied+1
     end
    end
   end
  end
  return p
 end
 local L=loop.new(C);local H=L.us
 local A=H.Hekili.Class.auras
 id=assert(A.judgement_of_the_crusader.id)
 sealId=assert(A.seal_of_the_crusader.id)
 duration=assert(A.judgement_of_the_crusader.duration)
 assert.are.same({20188,40,1},{id,duration,A.judgement_of_the_crusader.max_stack})
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 assert.is_true(H.Hekili.State:IsKnown("seal_of_the_crusader"))
 assert.is_true(H.Hekili.State:IsKnown("judgement"))
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Paladin_Retribution","APLForever-Ret-Judgement-"..profile,files[profile],C.PACK)
  for _,k in ipairs({"precombat","default","crusader_open","seals","major_cooldowns","aoe","final_fallback"}) do assert.is_table(lists[k]) end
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
 local installed,first=false,false
 local rr=loop.run(L,seed,{duration=95,on=function(w,_,time)
  if time>loop.PULL+1 and not w.us.stopped then
   assert.are.equal(lane.boss and -1 or 60,H.ctl.level.target)
   assert.are.equal(4,H.ctl.distance.target)
   local a=w.us.target and w.us.target.auras[id]
   local truth=a~=nil and a.expires>w.W.t
   local belief=H.ns.VirtualState.Aura("target",id,H.ctl.now)~=nil
   v.samples=v.samples+1
   if truth and not belief then v.falseDown=v.falseDown+1 end
   if belief and not truth then v.falseUp=v.falseUp+1 end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local alreadyJudged=v.crusaderJudged>0
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if not ok then
     v.raw=v.raw+1;print("R48_REFUSAL",profile,seed,lane.name,adapter,w.W.t,key,why,(e.castUntil or 0)-w.W.t)
    elseif not e.stopped then
     if key=="seal_of_the_crusader" then v.crusaderCast=v.crusaderCast+1 end
     if offence[key] then
      v.offence=v.offence+1
      if first then v.follow=v.follow+1 end
      first=true
      if alreadyJudged then v.post=v.post+1 end
     end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(initial-rr.us.power0)<1e-6)
 assert.is_true(v.samples>3);assert.is_true(v.landed>3)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 assert.are.equal(raw,v.raw)
 local positive=0
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="aura" and ev.aura==id and ev.dst and ev.dst.kind=="mob" then
   if ev.stacks>0 then
    positive=positive+1
    assert.is_true(math.abs(ev.expires-ev.t-duration)<1e-6,"wrong aura lifetime")
   else v.expired=v.expired+1 end
  end
 end
 assert.are.equal(v.applied+v.refresh,positive,"unaccounted target aura events")
 if not adapter then assert.are.equal(0,positive,"released world already models Crusader; reassess") end
 if adapter then assert.are.equal(v.crusaderJudged,v.applied) end
 local c=rr.pressedBy or {}
 local major=(c.use_items or 0)+(c.blood_fury or 0)+(c.berserking or 0)+(c.elunes_light or 0)+(c.eureka or 0)
 print("R48_RESULT",profile,seed,lane.name,adapter,v.importWarning,v.crusaderCast,v.crusaderJudged,
  v.applied,v.refresh,v.expired,v.landed,v.samples,v.falseUp,v.falseDown,v.offence,v.follow,v.post,
  rr.us.power,v.raw,major)
 if profile~="shipped" then
  assert.are.equal(0,v.raw,"raw refused action; diagnose before classification")
  assert.are.equal(0,major);assert.is_true(v.follow>=3)
  if not lane.boss then assert.are.equal(0,v.crusaderJudged,"unexpected solo nonboss Crusader") end
  if lane.boss and lane.pct==1 then assert.is_true(v.crusaderJudged>0,"no boss judgement opportunity") end
 end
 return v
end
describe("Ret exact protected v1.0 importer limitation",function()
 it("reports the known unsupported action AND exact compiler failure, without running invalid combat",function()
  local L=loop.new(stock);local H=L.us
  assert.are.same({},H.loadErrors);assert.are.same({},H.errors)
  local lists,warnings=H.Hekili:ImportSimcAPL("Paladin_Retribution","APLForever-Ret-v10-exact-negative",files.current,stock.PACK)
  assert.is_table(lists)
  assert.is_truthy((warnings or ""):find("Line 1: Unsupported action 'blessing_of_might'.",1,true),"known warning changed; reassess")
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[stock.PACK].lists=lists
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  assert.are.equal(2,#H.errors,"unexpected compiler error set; reassess")
  assert.is_truthy(H.errors[1]:find("Unable to compile 'action.blessing_of_might.known'",1,true))
  assert.is_truthy(H.errors[2]:find("precombat:1 conditions",1,true))
  for _,err in ipairs(H.errors) do assert.is_truthy(err:find("attempt to index field 'blessing_of_might' (a nil value)",1,true)) end
  print("R48_PROTECTED_IMPORT_BLOCKED",warnings,H.errors[1],H.errors[2])
 end)
end)
describe("Ret actual boss Crusader application and landed white refresh vs stock",function()
 local applied,refresh,missing=0,0,0
 for _,seed in ipairs({30417,30437,30461}) do
  for _,lane in ipairs({{name="boss-full",boss=true,pct=1},{name="boss-quarter",boss=true,pct=0.25},
   {name="normal-full",boss=false,pct=1}}) do
   it(("seed %d %s"):format(seed,lane.name),function()
    for _,profile in ipairs({"shipped","v12","v13"}) do
     local a=trial(profile,seed,lane,false)
     local b=trial(profile,seed,lane,true)
     if lane.boss and profile~="shipped" then
      applied=applied+b.applied;refresh=refresh+b.refresh;missing=missing+a.crusaderJudged
     end
    end
   end)
  end
 end
 it("actual boss application and natural landed refresh coverage",function()
  print("R48_COVERAGE",applied,refresh,missing)
  assert.is_true(applied>0 and refresh>0 and missing>0,"no positive boss lifecycle opportunity; blocked")
 end)
end)
