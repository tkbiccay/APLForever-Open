-- COSMOS-BALANCE-MANA-RESERVE-v1. Complete source-native rotations; no production APL change.
local loop=require("Game.harness.loop")
local stock=assert(require("Forever.helpers.druid_loop_world").Balance)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local f=assert(io.open(root.."/roles/Druid/Current/APL_Druid_Balance_DPS_v1.0_Draft.txt","rb"))
local current=assert(f:read("*a"));f:close()
-- A single dynamic next-filler reserve, not an arbitrary percent or fixed Mana amount.
-- Preserve free Insect Swarm opportunities and ordinary fallback if Wrath is unlearned.
local variant,n=current:gsub("actions%.upkeep=insect_swarm,focus=2,if=",
 "actions.upkeep=insect_swarm,focus=2,if=(!action.wrath.known|action.insect_swarm.cost=0|mana.lo>=action.insect_swarm.cost+action.wrath.cost)&")
assert.are.equal(1,n)
local offence={wrath=true,starfire=true,moonfire=true,insect_swarm=true,hurricane=true}
local function trial(profile,seed,pct,major)
 local initial=stock.WORLD.power*pct
 local C=setmetatable({WORLD=setmetatable({power=initial,distance=20,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Druid_Balance","APLForever-Balance-Reserve-"..profile,profile=="current" and current or variant,C.PACK)
  for _,k in ipairs({"precombat","default","mana_recovery","major_cooldowns","aoe","upkeep","eclipse_spenders","final_fallback"}) do assert.is_table(lists[k]) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=major;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local v={raw=0,short=0,accepted=0,actual=0,wrath=0,starfire=0,moonfire=0,insect=0,free=0,paid=0,innervate=0,ticks=0,follow=0,reserveLow=0}
 local installed=false
 local rr=loop.run(L,seed,{duration=105,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local d=(e.castUntil or 0)-w.W.t
   local settled=not e.hardSpell and not e.channel
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1 end
    if ok then
     if offence[key] then v.accepted=v.accepted+1 end
     if key=="insect_swarm" then
      print("BALANCE_RESERVE_INSECT",profile,seed,pct,major,w.W.t,pre,p.cost or 0)
     end
    else
     v.raw=v.raw+1
     print("BALANCE_RESERVE_REFUSAL",profile,seed,pct,major,w.W.t,key,why,pre,p.cost or 0,string.format("%.17g",d),tostring(settled))
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(initial-rr.us.power0)<1e-6)
 local raw=0;for _,x in pairs(rr.refused or {}) do raw=raw+x end;assert.are.equal(raw,v.raw)
 local keys={};for key,ids in pairs(C.IDS) do for _,id in ipairs(ids) do keys[id]=key end end
 local dot=false
 for _,ev in ipairs(rr.W.truth) do
  if ev.src==rr.us and ev.t>=loop.PULL then
   local key=keys[ev.spell]
   if ev.kind=="cast" and offence[key] then
    v.actual=v.actual+1
    if key=="insect_swarm" then v.insect=v.insect+1
    else v[key]=(v[key] or 0)+1 end
    if (ev.cost or 0)==0 then v.free=v.free+1 end
    v.paid=v.paid+(ev.cost or 0)
    if dot then v.follow=v.follow+1 end
    if key=="insect_swarm" or key=="moonfire" then dot=true end
   elseif ev.kind=="cast" and key=="innervate" then v.innervate=v.innervate+1
   elseif ev.kind=="tick" and (ev.school==8 or ev.school==64) then v.ticks=v.ticks+1 end
  end
 end
 v.mana=rr.us.power
 print("BALANCE_RESERVE_WORLD",profile,seed,pct,major,v.actual,v.accepted,v.wrath,v.starfire,v.moonfire,v.insect,v.free,v.paid,v.innervate,v.ticks,v.follow,v.raw,v.short,v.mana)
 if profile~="shipped" then
  if not major then assert.are.equal(0,v.innervate,"Major OFF") end
  assert.is_true(v.actual>=3,"real fallback progression")
  assert.are.equal(0,v.short,"true pre-press short")
  if profile=="reserve" then assert.are.equal(0,v.raw,"strict new policy raw safety") end
 end
 return v
end
describe("COSMOS-BALANCE-MANA-RESERVE-v1",function()
 for _,seed in ipairs({91611,91621,91633}) do
  for _,pct in ipairs({0,0.05,0.25,1}) do
   for _,major in ipairs({false,true}) do
    it("seed "..seed.." initial "..pct.." major "..tostring(major),function()
     local a=trial("shipped",seed,pct,major)
     local b=trial("current",seed,pct,major)
     local c=trial("reserve",seed,pct,major)
     print("BALANCE_RESERVE_MATCH",seed,pct,major,b.actual,c.actual,b.wrath,c.wrath,b.starfire,c.starfire,b.insect,c.insect,b.ticks,c.ticks,b.paid,c.paid,b.mana,c.mana,b.raw,c.raw,b.short,c.short,b.innervate,c.innervate)
    end)
   end
  end
 end
end)
