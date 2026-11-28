-- Breadth 47: natural Shadow Trance effect consumption, not another proc count.
local loop=require("Game.harness.loop")
local stock=assert(require("Forever.helpers.warlock_world").Affliction)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local current=read("roles/Warlock/Current/APL_Warlock_Affliction_DPS_v1.0_Draft.txt")
local candidate=read("roles/Warlock/Candidates/APL_Warlock_Affliction_v1.1_Draft.txt")
local offence={shadow_bolt=true,searing_pain=true,wrack=true,corruption=true,bane_of_agony=true,siphon_life=true,immolate=true,rain_of_fire=true}
local function trial(profile,seed,pct)
 local initial=stock.WORLD.max*pct
 local C=setmetatable({WORLD=setmetatable({power=initial,mobHealth=1e9,distance=25,attackers=1,
  script=function(W,us) stock.WORLD.script(W,us);W.moveTo(us,25) end},{__index=stock.WORLD})},{__index=stock})
 local v={instant=0,hard=0,spent=0,hardProc=0,instantNoProc=0,raw=0,epsilon=0,offence=0,follow=0,
  gains=0,refresh=0,expired=0,unknown=0,samples=0,falseUp=0,falseDown=0,postSpend=0,cost=0}
 local spendAt={}
 local original=C.resolve
 local id=17941
 C.resolve=function(key,H,e)
  local p=original(key,H,e)
  if key=="shadow_bolt" then
   local effect=assert(p.effect)
   p.effect=function(W,actor)
    local a=actor.auras[id]
    local up=a~=nil and a.expires>W.t
    effect(W,actor)
    if (p.cast or 0)==0 then
     v.instant=v.instant+1
     if up then
      assert.is_nil(actor.auras[id],"instant Bolt did not remove actual Shadow Trance")
      v.spent=v.spent+1;spendAt[W.t]=(spendAt[W.t] or 0)+1
     else v.instantNoProc=v.instantNoProc+1 end
    else
     v.hard=v.hard+1
     if up then
      assert.are.equal(a,actor.auras[id],"hard Bolt removed proc acquired during cast")
      v.hardProc=v.hardProc+1
     end
    end
   end
  end
  return p
 end
 local L=loop.new(C);local H=L.us
 local aura=assert(H.Hekili.Class.auras.shadow_trance)
 assert.are.same({17941,10,1,686},{aura.id,aura.duration,aura.max_stack,aura.overlay})
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Warlock_Affliction","APLForever-Nightfall-"..profile,
   profile=="current" and current or candidate,C.PACK)
  for _,k in ipairs({"precombat","default","boss_curse","major_cooldowns","aoe","minor_cooldowns","upkeep","final_fallback"}) do assert.is_table(lists[k]) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local installed,firstDot=false,false
 local rr=loop.run(L,seed,{duration=115,on=function(w,_,time)
  if time>loop.PULL+1 and not w.us.stopped then
   assert.are.equal(25,H.ctl.distance.target)
   local a=w.us.auras[id]
   local truth=a~=nil and a.expires>w.W.t
   local belief=H.ns.VirtualState.Aura("player",id,H.ctl.now)~=nil
   v.samples=v.samples+1
   if belief and not truth then v.falseUp=v.falseUp+1 end
   if truth and not belief then v.falseDown=v.falseDown+1 end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local left=(e.castUntil or 0)-w.W.t
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if not ok then
     v.raw=v.raw+1
     -- Only previously reproduced exact custom/shipped cast-end collisions.
     if why=="casting" and left>0 and left<=1e-8 and pct==1 and
      ((profile~="shipped" and seed==30417 and key=="shadow_bolt" and math.abs(w.W.t-69.8)<1e-6) or
       (profile=="shipped" and seed==30437 and key=="wrack" and math.abs(w.W.t-36.4)<1e-6)) then
      v.epsilon=v.epsilon+1
     end
     print("W47_REFUSAL",profile,seed,pct,w.W.t,key,why,left)
    elseif not e.stopped and offence[key] then
     v.offence=v.offence+1;v.cost=v.cost+(p.cost or 0)
     if firstDot then v.follow=v.follow+1 end
     if key=="corruption" or key=="bane_of_agony" then firstDot=true end
     if v.spent>0 then v.postSpend=v.postSpend+1 end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(initial-rr.us.power0)<1e-6);assert.is_true(v.samples>3)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 assert.are.equal(raw,v.raw)
 local expiry
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="aura" and ev.dst==rr.us and ev.aura==id then
   if ev.stacks>0 then
    v.gains=v.gains+1
    if expiry and expiry>ev.t then v.refresh=v.refresh+1 end
    expiry=ev.expires
   elseif (spendAt[ev.t] or 0)>0 then
    spendAt[ev.t]=spendAt[ev.t]-1;expiry=nil
   elseif expiry and math.abs(expiry-ev.t)<1e-6 then
    v.expired=v.expired+1;expiry=nil
   else v.unknown=v.unknown+1;expiry=nil end
  end
 end
 for _,n in pairs(spendAt) do assert.are.equal(0,n,"missing real aura removal at instant effect") end
 local c=rr.pressedBy or {}
 v.tap=c.life_tap or 0
 local major=(c.blood_fury or 0)+(c.berserking or 0)+(c.eureka or 0)+(c.use_items or 0)
 print("W47_RESULT",profile,seed,pct,v.gains,v.refresh,v.spent,v.expired,v.unknown,v.instant,v.hard,
  v.hardProc,v.instantNoProc,v.samples,v.falseUp,v.falseDown,v.offence,v.follow,v.postSpend,v.cost,
  rr.us.power,v.raw,v.epsilon,v.tap,major)
 if profile~="shipped" then
  assert.are.equal(0,v.tap);assert.are.equal(0,major)
  assert.are.equal(0,v.raw-v.epsilon,"substantive refusal")
  assert.is_true(v.epsilon<=1);assert.is_true(v.offence>=3)
  if pct>=0.25 then assert.is_true(v.follow>=3) end
 end
 return v
end
describe("Affliction natural Nightfall consumption and full APL progression",function()
 local gains,spent,follow=0,0,0
 for _,seed in ipairs({30417,30437,30461}) do
  for _,pct in ipairs({1,0.25,0.05}) do
   it(("seed %d Mana %.2f"):format(seed,pct),function()
    trial("shipped",seed,pct)
    local a=trial("current",seed,pct)
    local b=trial("candidate",seed,pct)
    gains=gains+a.gains+b.gains;spent=spent+a.spent+b.spent
    follow=follow+a.postSpend+b.postSpend
   end)
  end
 end
 it("positive actual natural proc consumption and subsequent progression",function()
  print("W47_COVERAGE",gains,spent,follow)
  assert.is_true(gains>0 and spent>0 and follow>=3,"positive consumption not exercised; blocked")
 end)
end)
