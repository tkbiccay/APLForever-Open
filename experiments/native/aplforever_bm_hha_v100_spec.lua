-- Exact full profiles; compare ordering, not synthetic damage or live Hawk uptime.
local loop=require("Game.harness.loop")
local stock=assert(require("Forever.helpers.hunter_world").BeastMasteryTurret)
local root=assert(os.getenv("APLFOREVER_ROOT"))
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local apl={
 current=read("roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt"),
 candidate=read("roles/Hunter/Candidates/APL_Hunter_BeastMastery_v1.6_Draft.txt")
}
-- Preserve the whole v1.6 pack except the Hawk/Arcane ordering. Keep the
-- original direct Hawk and Arcane fallbacks for unknown kit and non-ranged lanes.
local needle="actions+=/summon_hawk,if=action.summon_hawk.in_range&pet.hawk.count<2"
local guard="target.outside8&action.summon_hawk.known&action.arcane_shot.known&action.summon_hawk.in_range&action.arcane_shot.in_range"
local insert="actions+=/restart_sequence,name=hha,if="..guard.."&window.hha.done\n"..
 "actions+=/sequence,name=hha,mode=continue,if="..guard.."&time>0:summon_hawk:summon_hawk:arcane_shot\n"..needle
local n
apl.sequence,n=apl.candidate:gsub("actions%+=/summon_hawk,if=action%.summon_hawk%.in_range&pet%.hawk%.count<2",insert)
assert.are.equal(1,n)
local offence={summon_hawk=true,arcane_shot=true,serpent_sting=true,aimed_shot=true,multi_shot=true,raptor_strike=true,mongoose_bite=true,strider_kick=true}
local function trial(profile,seed,lane)
 local initial=stock.WORLD.max*lane.pct
 local C=setmetatable({WORLD=setmetatable({distance=12,power=initial,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Hunter_BeastMastery","APLForever-BM-HHA-"..profile,apl[profile],C.PACK)
  for _,k in ipairs({"precombat","default","melee","major_cooldowns"}) do assert.is_table(lists[k],k) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=lane.major;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false;t.defensives.value=false;t.movement.value=false;t.interrupts.value=false
 local S=H.Hekili.State
 assert.is_true(S:IsKnown("summon_hawk") and S:IsKnown("arcane_shot") and S:IsKnown("bestial_wrath"))
 local installed=false
 local raw,short=0,0
 local rr=loop.run(L,seed,{duration=lane.duration,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if not ok then raw=raw+1 end
    if (p.cost or 0)>pre+1e-6 then short=short+1 end
    if key=="summon_hawk" or key=="arcane_shot" then
     print("BM_HHA_PRESS",profile,seed,lane.name,w.W.t,key,tostring(ok),pre,p.cost or 0,p.cooldown or 0,why or "none")
    end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-initial)<1e-6)
 local keys={};for key,ids in pairs(stock.IDS) do for _,id in ipairs(ids) do keys[id]=key end end
 local v={raw=raw,short=short,actual=0,hawk=0,arcane=0,autos=0,cost=0,sequence={},mana=rr.us.power}
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL then
   local key=keys[ev.spell]
   if ev.spell==75 then v.autos=v.autos+1 end
   if offence[key] then v.actual=v.actual+1;v.cost=v.cost+(ev.cost or 0) end
   if key=="summon_hawk" or key=="arcane_shot" then
    v.sequence[#v.sequence+1]=key
    if key=="summon_hawk" then v.hawk=v.hawk+1 else v.arcane=v.arcane+1 end
    print("BM_HHA_CAST",profile,seed,lane.name,ev.t,key,ev.cost or 0)
   end
  end
 end
 local refused=0;for _,count in pairs(rr.refused or {}) do refused=refused+count end
 assert.are.equal(refused,raw)
 local c=rr.pressedBy or {}
 local major=(c.bestial_wrath or 0)+(c.rapid_fire or 0)+(c.blood_fury or 0)+(c.berserking or 0)+(c.use_items or 0)
 print("BM_HHA_SUMMARY",profile,seed,lane.name,v.actual,v.hawk,v.arcane,v.autos,v.cost,v.mana,raw,short,major,table.concat(v.sequence,":"))
 if profile~="shipped" then
  assert.are.equal(0,raw,"custom refusal")
  assert.are.equal(0,short,"actual pre-press shortage")
  assert.is_true(v.actual>=4,"actual offensive progression")
  if not lane.major then assert.are.equal(0,major,"Major OFF") end
  if lane.major and lane.pct==1 then assert.is_true((c.bestial_wrath or 0)>=1,"full Mana healthy-pet control") end
 end
 return v
end
describe("BM v1.0.0 HHA ordering",function()
 for _,seed in ipairs({40111,40123,40127}) do
  for _,lane in ipairs({{name="short-full-off",pct=1,major=false,duration=25},{name="long-empty-off",pct=0,major=false,duration=95},{name="long-full-on",pct=1,major=true,duration=95}}) do
   it(seed.." "..lane.name,function()
    local shipped=trial("shipped",seed,lane)
    local current=trial("current",seed,lane)
    local candidate=trial("candidate",seed,lane)
    local sequence=trial("sequence",seed,lane)
    print("BM_HHA_MATCH",seed,lane.name,shipped.actual,current.actual,candidate.actual,sequence.actual,candidate.hawk,sequence.hawk,candidate.arcane,sequence.arcane,candidate.mana,sequence.mana)
    assert.is_true(current.hawk+candidate.hawk>0,"positive Hawk control")
   end)
  end
 end
end)
