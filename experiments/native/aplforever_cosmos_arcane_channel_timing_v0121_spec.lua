-- COSMOS-ARCANE-CHANNEL-TIMING-v1. Passive pre-press cast/channel ledger; default vs bounded reaction.
local loop=require("Game.harness.loop")
local root=assert(os.getenv("APLFOREVER_ROOT"))
local mode=os.getenv("APLFOREVER_CAST_MODE") or "released"
assert.is_true(mode=="released" or mode=="scratch")
local function read(path)
 local f=assert(io.open(root.."/"..path,"rb"));local s=assert(f:read("*a"));f:close();return s
end
local roles={
 {id="Mage_Arcane",stock=assert(require("Forever.helpers.mage_world").Arcane),apl={current=read("roles/Mage/Current/APL_Mage_Arcane_v1.0_Draft.txt"),candidate=read("roles/Mage/Candidates/APL_Mage_Arcane_v1.1_Draft.txt")},profiles={"shipped","current","candidate"}},
}
local offense={scorch=true,fire_blast=true,fireball=true,frostfire_bolt=true,pyroblast=true,arcane_blast=true,arcane_missiles=true,arcane_wrath=true,blizzard=true,frostbolt=true,ice_lance=true,cone_of_cold=true,lightning_bolt=true,chain_lightning=true,flame_shock=true,earth_shock=true,fire_nova=true}
local majorKeys={arcane_power=true,presence_of_mind=true,cold_snap=true,elemental_mastery=true,read_ley_line=true,evocation=true,mana_tide_totem=true}
local function trial(role,profile,seed,pct,plain,reaction)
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
 local v={raw=0,short=0,accepted=0,actual=0,major=0,tie=0,other=0}
 local installed=false
 local function ledger(w,label,key,p)
  local e=w.us;local ch=e.channel;local bar=H.ctl.casting;local client=H.ctl.channel
  local rec=H.Hekili.Engine.Output.Primary.recs[1]
  local aura=e.auras[400589]
  local t=w.W.t
  print("ARCANE_CAST_LEDGER",profile,seed,reaction,label,t,key or "none",e.castUntil or 0,e.gcdUntil or 0,ch and ch.spell or "none",ch and ch.ends or 0,ch and math.min(ch.t0+(ch.n+1)*ch.tick,ch.ends) or 0,ch and ch.n or 0,bar and bar[2]/1000-H.ctl.now or "none",client and client.spell or "none",client and client[2]/1000-H.ctl.now or "none",aura and aura.expires-t or 0,rec and rec.actionName or "none",rec and rec.delay or "none",p and tostring(p.clip) or "none",p and p.spell or "none",p and p.cost or "none",w.W.QUEUE)
 end
 local rr=loop.run(L,seed,{duration=90,reaction=reaction,on=function(w,_,time)
  if time>=60 and time<=70 then ledger(w,"post_poll",nil,nil) end
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt)
   if e==w.us and w.W.t>=loop.PULL then ledger(w,"pre_press",key,p) end
   local delta=(e.castUntil or 0)-w.W.t
   local ended=not e.hardSpell and not e.channel
   local ok,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL and not ok then
    local tied=why=="casting" and ended and delta>0 and delta<=loop.TIE
    if tied then v.tie=v.tie+1 else v.other=v.other+1 end
    print("ARCANE_CAST_REFUSAL_CLASS",mode,profile,seed,reaction,key,why,string.format("%.17g",delta),tostring(ended),tostring(tied))
   end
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
 for _,ev in ipairs(rr.W.truth) do
  if ev.src==rr.us and ev.t>=60 and ev.t<=70 and (ev.kind=="cast" or ev.kind=="castStart" or ev.kind=="castStop" or ev.kind=="channelStop") then
   print("ARCANE_CAST_EVENT",profile,seed,reaction,ev.t,ev.kind,ev.spell or "none",ev.ends or ev.chanEnds or "none")
  end
 end
 print("ARCANE_TIMING_WORLD",mode,profile,seed,reaction,v.actual,v.accepted,v.raw,v.short,v.major,rr.us.power,v.tie,v.other)
 return v
end
describe("COSMOS-ARCANE-CHANNEL-TIMING-v1",function()
 local role=roles[1]
 for _,seed in ipairs({70533,80511,80521}) do
  it("matched timing control "..seed,function()
   for _,profile in ipairs(role.profiles) do
    local a=trial(role,profile,seed,100,false,0)
    assert.are.equal(0,a.short);assert.is_true(a.actual>=4)
    if mode=="released" then
     local b=trial(role,profile,seed,100,false,0.2)
     print("ARCANE_TIMING_MATCH",profile,seed,a.actual,b.actual,a.raw,b.raw,a.short,b.short,a.major,b.major)
     assert.are.equal(0,b.short);assert.is_true(b.actual>=4)
     if (profile=="candidate" and seed==70533) or (profile=="current" and seed==80521) then
      assert.are.equal(1,a.raw,"original raw refusal must reproduce")
      assert.are.equal(1,a.tie,"completed cast clock tie hypothesis")
      assert.are.equal(0,a.other)
     end
    else
     assert.are.equal(0,a.raw,"scratch must eliminate raw refusal")
    end
   end
  end)
 end
end)

-- F0/F2 predicate isolation: the sentinel refuses intentionally AFTER casting,
-- GCD, cooldown and cost checks. These are guard unit controls, not combat casts.
describe("COSMOS-SETTLED-CAST-NEGATIVE-CONTROLS-v1 "..mode,function()
 local world=require("Game.harness.world")
 local cases={
  {name="settled-tie",delta=1.4210854715202004e-14,expect=mode=="scratch" and "requires:sentinel" or "casting"},
  {name="settled-exact",delta=0,expect="requires:sentinel"},
  {name="settled-long",delta=0.001,expect="casting"},
  {name="active-hard-tie",delta=1.4210854715202004e-14,hard=true,expect="casting"},
  {name="active-channel-tie",delta=1.4210854715202004e-14,channel=true,expect="casting"},
  {name="settled-tie-gcd",delta=1.4210854715202004e-14,gcd=0.1,expect=mode=="scratch" and "gcd" or "casting"},
  {name="settled-tie-cost",delta=1.4210854715202004e-14,cost=101,expect=mode=="scratch" and "cost" or "casting"},
  {name="settled-tie-cooldown",delta=1.4210854715202004e-14,cd=0.2,expect=mode=="scratch" and "cooldown" or "casting"}
 }
 for _,c in ipairs(cases) do
  it(c.name,function()
   local W=world.new(90511)
   W.t=64
   local e={power=100,pt=0,res={},castUntil=W.t+c.delta,gcdUntil=W.t+(c.gcd or 0),cdUntil={probe=W.t+(c.cd or 0)}}
   if c.hard then e.hardSpell=133 end
   if c.channel then e.channel={spell=12051,ends=e.castUntil,t0=56,tick=1,n=7} end
   local ok,why=W.press(e,"probe",{spell=133,cost=c.cost or 0,pt=0,gcd=1.5,requires=function() return false,"sentinel" end})
   print("ARCANE_CAST_GUARD",mode,c.name,tostring(ok),why)
   assert.is_false(ok);assert.are.equal(c.expect,why)
   assert.are.equal(0,#W.truth,"refused guard must not produce truth effects")
  end)
 end
end)
