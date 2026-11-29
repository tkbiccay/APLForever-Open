-- COSMOS-BALANCE-LEVELLING-v1. Source trainer/talent boundary controls; no new rotation.
local loop=require("Game.harness.loop")
local stock=assert(require("Forever.helpers.druid_loop_world").Balance)
local ws=require("Forever.helpers.wowsims")
local learn=ws.learn("DRUID")
local header=ws.header("druid_balance")
local root=assert(os.getenv("APLFOREVER_ROOT"))
local f=assert(io.open(root.."/roles/Druid/Current/APL_Druid_Balance_DPS_v1.0_Draft.txt","rb"))
local current=assert(f:read("*a"));f:close()
local offence={wrath=true,starfire=true,moonfire=true,insect_swarm=true,hurricane=true}
assert.are.equal(20,learn[2912]);assert.are.equal(20,learn[5570]);assert.are.equal(40,learn[24858]);assert.are.equal(40,learn[29166])
local function trial(profile,seed,level,pct)
 local B=ws.content(stock,{pack=stock.PACK,level=level,learn=learn,talents=header.talents,race=ws.race("druid_balance")})
 local initial=stock.WORLD.max*pct
 local C=setmetatable({WORLD=setmetatable({power=initial,distance=20,mobHealth=1e9},{__index=B.WORLD})},{__index=B})
 function C.character()
  local c=B.character()
  c.form=0 -- no pre-existing Moonkin aura in a below-unlock fixture
  local blocked={}
  for key,id in pairs({insect_swarm=5570,moonkin_form=24858}) do
   if not c.talents[id] or c.talents[id]==0 then
    for _,rank in ipairs(B.IDS[key] or {}) do blocked[rank]=true end
   end
  end
  local known={}
  for _,id in ipairs(c.known) do if not blocked[id] then known[#known+1]=id end end
  c.known=known
  return c
 end
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile=="current" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Druid_Balance","APLForever-Balance-level-"..level,current,C.PACK)
  for _,k in ipairs({"precombat","default","mana_recovery","major_cooldowns","aoe","upkeep","eclipse_spenders","final_fallback"}) do assert.is_table(lists[k]) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local S=H.Hekili.State
 local known={}
 for _,k in ipairs({"wrath","starfire","insect_swarm","moonkin_form","innervate"}) do known[k]=S:IsKnown(k) end
 assert.is_true(known.wrath)
 assert.are.equal(level>=20,known.starfire)
 assert.are.equal(level>=27,known.insect_swarm,"source export order grants Insect on eighteenth point")
 assert.are.equal(level>=47,known.moonkin_form,"source export order grants Moonkin on thirty-eighth point")
 assert.are.equal(level>=40,known.innervate)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local v={raw=0,short=0,unknown=0,actual=0,shift=0,wrath=0,starfire=0,insect_swarm=0,innervate=0,follow=0}
 local installed=false
 local rr=loop.run(L,seed,{duration=75,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local d=(e.castUntil or 0)-w.W.t
   local ended=not e.hardSpell and not e.channel
   local ok,why=press(e,key,p)
   if e==w.us then
    if known[key]==false then v.unknown=v.unknown+1 end
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1 end
    if not ok then
     v.raw=v.raw+1
     print("BALANCE_LEVEL_REFUSAL",profile,seed,level,pct,w.W.t,key,why,pre,p.cost or 0,string.format("%.17g",d),tostring(ended))
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-initial)<1e-6)
 local raw=0;for _,x in pairs(rr.refused or {}) do raw=raw+x end
 -- A callback is installed during the first poll; disclose rather than assume complete early tracing.
 print("BALANCE_LEVEL_RAW",profile,seed,level,pct,raw,v.raw)
 local keys={};for key,ids in pairs(C.IDS) do for _,id in ipairs(ids) do keys[id]=key end end
 local first=false
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us then
   local key=keys[ev.spell]
   if key=="moonkin_form" then v.shift=v.shift+1 end
   if key=="innervate" then v.innervate=v.innervate+1 end
   if offence[key] and ev.t>=loop.PULL then
    v.actual=v.actual+1
    if key=="wrath" or key=="starfire" or key=="insect_swarm" then v[key]=v[key]+1 end
    if first then v.follow=v.follow+1 end
    first=true
   end
   if known[key]==false then v.unknown=v.unknown+1 end
  end
 end
 print("BALANCE_LEVEL_WORLD",profile,seed,level,pct,tostring(known.starfire),tostring(known.insect_swarm),tostring(known.moonkin_form),tostring(known.innervate),v.actual,v.wrath,v.starfire,v.insect_swarm,v.shift,v.innervate,raw,v.short,v.unknown,rr.us.power,rr.us.form)
 if profile=="current" then
  assert.are.equal(0,raw,"strict refusal gate")
  assert.are.equal(0,v.short);assert.are.equal(0,v.unknown)
  assert.are.equal(0,v.innervate,"Major OFF")
  assert.is_true(v.actual>=3 and v.follow>=2,"actual fallback progression")
  if not known.moonkin_form then assert.are.equal(0,v.shift)
  elseif pct==1 then assert.are.equal(1,v.shift,"full Mana learned form control") end
 end
end
describe("COSMOS-BALANCE-LEVELLING-v1",function()
 for _,seed in ipairs({92611,92621,92633}) do
  for _,level in ipairs({19,20,26,27,39,40,46,47}) do
   for _,pct in ipairs({0,1}) do
    it("seed "..seed.." L"..level.." Mana "..pct,function()
     trial("shipped",seed,level,pct)
     trial("current",seed,level,pct)
    end)
   end
  end
 end
end)
