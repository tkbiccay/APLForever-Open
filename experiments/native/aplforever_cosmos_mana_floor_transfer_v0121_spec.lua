-- Independent transfer of #166 scratch-only Mana lower-bound diagnostic.
local loop=require("Game.harness.loop")
local root=assert(os.getenv("APLFOREVER_ROOT"))
local mode=assert(os.getenv("APLFOREVER_FLOOR_MODE"))
assert.is_true(mode=="stock" or mode=="scratch")
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local roles={
 {id="Mage_Arcane",stock=assert(require("Forever.helpers.mage_world").Arcane),apl={current=read("roles/Mage/Current/APL_Mage_Arcane_v1.0_Draft.txt"),candidate=read("roles/Mage/Candidates/APL_Mage_Arcane_v1.1_Draft.txt")},profiles={"shipped","current","candidate"}},
 {id="Mage_Frost",stock=assert(require("Forever.helpers.mage_world").Frost),apl={current=read("roles/Mage/Current/APL_Mage_Frost_v1.0_Draft.txt")},profiles={"shipped","current"}},
 {id="Shaman_Elemental",stock=assert(require("Forever.helpers.shaman_world").Elemental),apl={current=read("roles/Shaman/Current/APL_Shaman_Elemental_v1.0_Draft.txt")},profiles={"shipped","current"}}
}
local offense={scorch=true,fire_blast=true,fireball=true,frostfire_bolt=true,pyroblast=true,arcane_blast=true,arcane_missiles=true,arcane_wrath=true,blizzard=true,frostbolt=true,ice_lance=true,cone_of_cold=true,lightning_bolt=true,chain_lightning=true,flame_shock=true,earth_shock=true,fire_nova=true}
local majorKeys={arcane_power=true,presence_of_mind=true,cold_snap=true,elemental_mastery=true,read_ley_line=true,evocation=true,mana_tide_totem=true}
local function trial(role,profile,seed,pct,plain)
 local F=role.stock
 local initial=F.WORLD.max*pct/100
 local obs={}
 for k,v in pairs(F.OBSERVE) do obs[k]=v end
 if plain then obs.plainPower={[0]="always"} end
 local C=setmetatable({OBSERVE=obs,WORLD=setmetatable({power=initial,targetLevel=-1,mobHealth=1e9},{__index=F.WORLD})},{__index=F})
 local L=loop.new(C);local H=L.us
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL(role.id,"APLForever-Mana-Floor-Transfer-"..profile,role.apl[profile],C.PACK)
  assert.is_table(lists.default);assert.is_table(lists.final_fallback)
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true));assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  H.Hekili.DB.profile.packs[C.PACK].lists=lists;H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(C.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local major=pct==100
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=major;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
 local v={raw=0,short=0,accepted=0,actual=0,major=0}
 local installed=false
 local rr=loop.run(L,seed,{duration=pct==100 and 90 or 105,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1;print("MANA_TRANSFER_SHORT",mode,role.id,profile,seed,pct,plain,w.W.t,key,pre,p.cost) end
    if ok then v.accepted=v.accepted+1;if majorKeys[key] then v.major=v.major+1 end
    else v.raw=v.raw+1;if v.raw<=5 then print("MANA_TRANSFER_REFUSED",mode,role.id,profile,seed,pct,plain,w.W.t,key,why,pre,p.cost) end end
   end
   return ok,why
  end
 end},{{H=H}})
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 assert.is_true(math.abs(rr.us.power0-initial)<1e-6)
 local raw=0;for _,n in pairs(rr.refused or {}) do raw=raw+n end
 assert.are.equal(raw,v.raw)
 local keys={};for key,ids in pairs(C.IDS) do for _,id in ipairs(ids) do keys[id]=key end end
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL and offense[keys[ev.spell]] then v.actual=v.actual+1 end
 end
 print("MANA_TRANSFER_WORLD",mode,role.id,profile,seed,pct,tostring(plain),v.actual,v.accepted,v.raw,v.short,v.major,rr.us.power)
 if profile~="shipped" and not major then assert.are.equal(0,v.major,"Major OFF") end
end
describe("COSMOS-MANA-FLOOR-TRANSFER-v1 "..mode,function()
 for _,role in ipairs(roles) do
  for _,seed in ipairs({70511,70521,70533}) do
   for _,pct in ipairs({100,0}) do
    it(role.id.." hidden seed "..seed.." mana "..pct,function()
     for _,profile in ipairs(role.profiles) do trial(role,profile,seed,pct,false) end
    end)
   end
  end
  it(role.id.." independent plain observation control",function()
   for _,profile in ipairs(role.profiles) do trial(role,profile,70511,0,true) end
  end)
 end
end)
