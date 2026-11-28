-- Test-only target aura adapter; released hit rolls, original effect, no added damage.
-- WoWSims ab0f00e4fc83 Stormstrike: own landed hit applies 12s one charge;
-- only own landed Bolt/Chain/Earth consumes. Stock world omits target aura.
-- The stock world resolves Bolt at cast completion, NOT real travel time.
local loop=require("Game.harness.loop")
local stock=assert(require("Forever.helpers.shaman_world").Enhancement)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local current=read("roles/Shaman/Current/APL_Shaman_Enhancement_v1.0_Draft.txt")
local candidate=read("roles/Shaman/Candidates/APL_Shaman_Enhancement_v1.1_Draft.txt")
local relevant={stormstrike=true,earth_shock=true,lightning_bolt=true,chain_lightning=true}
local function trial(profile,seed,pct,adapter)
 local initial=stock.WORLD.max*pct
 local v={apply=0,overwrite=0,spent=0,shock=0,bolt=0,chain=0,miss=0,keptOnMiss=0,unboosted=0,
 samples=0,falseUp=0,falseDown=0,raw=0,post=0,offence=0,seen=false,expired=0}
 local auraId
 local C=setmetatable({WORLD=setmetatable({distance=5,power=initial,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
 function C.resolve(key,H,e)
  local p=stock.resolve(key,H,e)
  if not relevant[key] then return p end
  local effect=assert(p.effect)
  p.effect=function(W,actor,...)
   local target=assert(actor.target)
   local before=target.auras[auraId]
   local hit,original=W.hit,W.hit
   hit=nil
   W.hit=function(src,dst,...)
    local result=original(src,dst,...)
    if not hit and src==actor and dst==target then hit=result end
    return result
   end
   effect(W,actor,...)
   W.hit=original
   assert.is_table(hit,"no released first hit for "..key)
   local landed=hit.act=="WOUND"
   if key=="stormstrike" then
    if landed and adapter then
     if before then v.overwrite=v.overwrite+1 end
     W.applyAura(target,auraId,12,1,1);v.apply=v.apply+1
     assert.are.equal(1,target.auras[auraId].stacks)
     assert.are.equal(W.t+12,target.auras[auraId].expires)
    elseif not landed then
     v.miss=v.miss+1
     assert.are.equal(before,target.auras[auraId],"miss changed target aura")
    end
   elseif landed then
    if before and adapter then
     target.auras[auraId]=nil
     W.emit({kind="aura",dst=target,aura=auraId,stacks=0,expires=0,duration=0})
     v.spent=v.spent+1
     if key=="earth_shock" then v.shock=v.shock+1 elseif key=="lightning_bolt" then v.bolt=v.bolt+1 else v.chain=v.chain+1 end
    elseif key=="earth_shock" then v.unboosted=v.unboosted+1 end
   else
    v.miss=v.miss+1
    if before then v.keptOnMiss=v.keptOnMiss+1 end
    assert.are.equal(before,target.auras[auraId],"avoided Nature spell consumed charge")
   end
  end
  return p
 end
 local L=loop.new(C);local H=L.us
 local a=assert(H.Hekili.Class.auras.stormstrike)
 assert.are.same({17364,12,1},{a.id,a.duration,a.max_stack});auraId=a.id
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Shaman_Enhancement","APLForever-Stormstrike-"..profile,profile=="current" and current or candidate,C.PACK)
  assert.is_table(lists.precombat);assert.is_table(lists.default);assert.is_table(lists.final_fallback)
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for name in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,name),name) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.interrupts.value=false
 local installed=false
 local rr=loop.run(L,seed,{duration=90,on=function(w,_,time)
  if time>loop.PULL+1 and not w.us.stopped then
   local target=w.us.target;local a=target and target.auras[auraId]
   local truth=a~=nil and a.expires>w.W.t
   local believed=H.ns.VirtualState.Aura("target",auraId,H.ctl.now)~=nil
   v.samples=v.samples+1
   if believed and not truth then v.falseUp=v.falseUp+1 end
   if truth and not believed then v.falseDown=v.falseDown+1 end
  end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(actor,key,p)
   local at=w.W.t;local left=math.max(0,(actor.castUntil or 0)-at)
   local ok,why=press(actor,key,p)
   if actor==w.us and at>=loop.PULL then
    if not ok then
     v.raw=v.raw+1;print("ENH_SS_REFUSAL",profile,seed,pct,adapter,at,key,why,left)
    elseif relevant[key] or key=="flame_shock" or key=="fire_nova" then
     v.offence=v.offence+1
     if v.seen then v.post=v.post+1 end
     if key=="stormstrike" then v.seen=true end
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(initial-rr.us.power0)<1e-6);assert.is_true(v.samples>3)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 assert.are.equal(raw,v.raw,"raw refusal accounting")
 local applied,removed=0,0
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="aura" and ev.aura==auraId then
   if ev.stacks==1 then applied=applied+1 elseif ev.stacks==0 then removed=removed+1 end
  end
 end
 assert.are.equal(v.apply,applied);assert.is_true(removed>=v.spent)
 v.expired=removed-v.spent
 assert.is_true(v.apply>=v.overwrite+removed,"charge conservation")
 if not adapter then assert.are.equal(0,v.apply+removed) end
 local c=rr.pressedBy or {}
 v.major=(c.rage_of_the_farseer or 0)+(c.blood_fury or 0)+(c.berserking or 0)+(c.use_items or 0)
 v.mana=rr.us.power
 print("ENH_SS_RESULT",profile,seed,pct,tostring(adapter),v.apply,v.overwrite,v.spent,v.shock,v.bolt,v.chain,
  v.expired,v.miss,v.keptOnMiss,v.unboosted,v.samples,v.falseUp,v.falseDown,v.offence,v.post,v.raw,v.mana,v.major)
 if profile~="shipped" then
  assert.are.equal(0,v.raw);assert.are.equal(0,v.major)
  assert.is_true(v.offence>=4,"no first plus three legal offensive actions")
  assert.is_true(v.post>=3,"no subsequent rotation after Stormstrike")
 end
 return v
end
describe("Enhancement actual landed Stormstrike charge adapter versus released world",function()
 local applied,spent,shock,miss=0,0,0,0
 for _,seed in ipairs({30417,30437,30461}) do
  for _,pct in ipairs({1,0.25}) do
   it(("seed %d Mana %.2f"):format(seed,pct),function()
    for _,profile in ipairs({"shipped","current","candidate"}) do
     local a=trial(profile,seed,pct,false);local b=trial(profile,seed,pct,true)
     applied=applied+b.apply;spent=spent+b.spent;shock=shock+b.shock;miss=miss+b.miss
     print("ENH_SS_MATCH",profile,seed,pct,a.offence,b.offence,a.unboosted,b.unboosted,a.mana,b.mana,a.falseUp,b.falseUp)
    end
   end)
  end
 end
 it("positive actual charge application and spend",function()
  assert.is_true(applied>0 and spent>0 and shock>0,"no actual eligible Earth Shock consumption")
  print("ENH_SS_COVERAGE",applied,spent,shock,miss)
 end)
end)
