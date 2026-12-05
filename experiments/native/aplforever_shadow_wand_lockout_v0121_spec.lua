-- Shadow wand final-tail hypothesis, independently controlled client observation.
-- Exact stored Draft candidate; no upstream modifications.
local headless=require("Game.harness.headless")
local fake=require("Game.State.helpers.fake_api")
local stock=require("Forever.helpers.priest_world").Shadow
local root=assert(os.getenv("APLFOREVER_ROOT"))
local f=assert(io.open(root.."/roles/Priest/Current/APL_Priest_Shadow_v1.0_Draft.txt","rb"))
local current=assert(f:read("*a"));f:close()
local old="actions.final_fallback+=/shoot,if=action.shoot.known&mana.pct_lo<12&!action.shoot.channeling&!action.mind_flay.channeling"
local new="actions.final_fallback+=/shoot,if=action.shoot.known&ranged.wand&mana.pct_lo<12&!action.shoot.channeling&!action.mind_flay.channeling"
local at=assert(current:find(old,1,true))
assert.is_nil(current:find(old,at+#old,1,true))
local expected=current:sub(1,at-1)..new..current:sub(at+#old)
local af=assert(io.open(root.."/roles/Priest/Candidates/APL_Priest_Shadow_v1.1_Draft.txt","rb"))
local alt=assert(af:read("*a"));af:close()
assert.are.equal(expected,alt,"stored complete candidate differs from one equipment guard")
local function install(H,profile)
 assert.are.same({},H.loadErrors);assert.are.same({},H.Hekili.Class.loadErrors or {})
 if profile~="shipped" then
  local lists,warnings=H.Hekili:ImportSimcAPL("Priest_Shadow","APLForever-Shadow-Wand-"..profile,profile=="current" and current or alt,stock.PACK)
  for _,k in ipairs({"precombat","default","upkeep","major_cooldowns","minor_cooldowns","final_fallback"}) do assert.is_table(lists[k]) end
  assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
  assert.is_falsy((warnings or ""):find("Unknown key",1,true))
  local pack=H.Hekili.DB.profile.packs[stock.PACK];pack.lists=lists;pack.builtIn=false
  H.Hekili:LoadScripts();H.Hekili:ReviewPacks()
  for k in pairs(lists) do assert.is_true(H.Hekili:IsListActive(stock.PACK,k),k) end
 end
 assert.are.same({},H.errors)
 local t=H.Hekili.DB.profile.toggles
 t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
 t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
 t.defensives.value=false;t.interrupts.value=false;t.movement.value=false
end
local function trial(profile,clock,pct,wand,lock,knownWithoutWand)
 local ch=stock.character()
 ch.power.value=ch.power.max*pct
 if knownWithoutWand then ch.known[#ch.known+1]=5019 end
 if wand then
  ch.known[#ch.known+1]=5019
  ch.items={[18]={249385,"Brilliant Wand","INVTYPE_RANGEDRIGHT",2,19}}
 end
 -- The pinned fake API has empty LossOfControl methods. Supply the same
 -- controlled plain client event before core loads, not a Belief write.
 local orig=fake.new;local events={}
 fake.new=function()
  local api,ctl=orig()
  api.C_LossOfControl.GetActiveLossOfControlDataCount=function() return #events end
  api.C_LossOfControl.GetActiveLossOfControlData=function(i) return events[i] end
  return api,ctl
 end
 local ok,H=pcall(headless.new,{character=ch,pack=stock.PACK,now=clock})
 fake.new=orig
 assert.is_true(ok,tostring(H))
 install(H,profile)
 H.ctl.distance.target=20;H.ctl.inRange.target=true
 if wand then H.ctl.ranged={1.2,52,82,0,0,1} end
 H.ctl.auras.player.HELPFUL={{name="Shadowform",icon=0,spellId=15473,applications=1,duration=3600,expirationTime=H.ctl.now+3600,sourceUnit="player",isFromPlayerOrPlayerPet=true}}
 H.Fire("PLAYER_TARGET_CHANGED");H.Fire("UNIT_AURA","player")
 H.Fire("UNIT_POWER_FREQUENT","player","MANA");H.Fire("SPELL_UPDATE_USABLE");H.Fire("SPELL_UPDATE_COOLDOWN")
 assert.is_true(H.Hekili.Engine.Subscribe("Primary",function() end))
 local now=H.ctl.now+0.2;assert.is_true(headless.cycle(H,now))
 H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED")
 if lock then events[1]={lockoutSchool=32,startTime=now,duration=12,locType="SCHOOL_INTERRUPT"} end
 local out={}
 for i=1,3 do
  now=now+0.2
  local yes,err=headless.cycle(H,now);assert.is_true(yes,tostring(err));assert.are.same({},H.errors)
  local O=H.Hekili.Engine.Output.Primary;local rec=O.count>0 and O.recs[1]
  out[i]=rec and rec.actionName or "NO_ACTION"
  local S=H.Hekili.State;S.reset("Primary",true)
  assert.are.equal(lock,not not S.locked_out_shadow,"actual plain lockout observation")
  assert.are.equal(wand or knownWithoutWand==true,not not S.action.shoot.known,"actual wand known")
  assert.are.equal(wand,not not S.ranged.wand,"actual equipped wand")
  assert.is_true(S.buff.shadowform.up,"actual form observation")
  print("SHADOW_WAND",profile,clock,pct,tostring(wand),tostring(lock),i,out[i],S.mana.pct_lo,tostring(S.locked_out_shadow),tostring(S.action.shoot.known))
  if not wand and (not knownWithoutWand or profile=="alternative") then assert.are_not.equal("shoot",out[i]) end
  if lock and pct==1 then assert.is_true(S.mana.pct_lo>=12,"isolate non-Mana block, not original gate") end
  if pct==0 then
   assert.are.equal(0,S.mana.pct_lo,"actual zero-Mana observation")
   -- Use the published first record's own timing and resolved cost, not a
   -- reset-now TTD/resource snapshot as a substitute for the forecast.
   local info={action=out[i],delay=rec and rec.delay,cost=rec and rec.cost,
    forecastFloor=rec and rec.floors and rec.floors.mana,nowFloor=S.mana.lo,
    focus=S.buff.inner_focus.up}
   out["readiness"..i]=info
   print("SHADOW_OOM_ICON",profile,clock,tostring(wand),i,info.action,tostring(info.delay),tostring(info.cost),tostring(info.forecastFloor),info.nowFloor,tostring(info.focus))
  end
 end
 if lock then
  events[1]=nil
  now=now+0.2;local yes,err=headless.cycle(H,now);assert.is_true(yes,tostring(err))
  local O=H.Hekili.Engine.Output.Primary
  out.recovered=O.count>0 and O.recs[1].actionName or "NO_ACTION"
  print("SHADOW_WAND_RECOVER",profile,clock,pct,tostring(wand),out.recovered)
 end
 return out
end
describe("Shadow final wand fallback, source-backed plain lockout",function()
 for _,clock in ipairs({1000,7200}) do
  for _,lane in ipairs({{1,true,true},{1,true,false},{0.05,true,true},{0.05,true,false},{1,false,true},{1,false,false}}) do
   local pct,wand,lock=lane[1],lane[2],lane[3]
   it(clock.." "..pct.." "..tostring(wand).." "..tostring(lock),function()
    local shipped=trial("shipped",clock,pct,wand,lock)
    local b=trial("current",clock,pct,wand,lock)
    local c=trial("alternative",clock,pct,wand,lock)
    for i=1,3 do assert.are.equal(b[i],c[i],"equipment-only change leaves valid equipment paths unchanged") end
    if lock then assert.are.equal(b.recovered,c.recovered) end
   end)
  end
 end
end)

describe("Shadow trained Shoot without a wand",function()
 for _,clock in ipairs({1000,7200}) do
  for _,pct in ipairs({1,0.05}) do
   it("missing equipment "..clock.." "..pct,function()
    trial("shipped",clock,pct,false,true,true)
    local b=trial("current",clock,pct,false,true,true)
    local c=trial("alternative",clock,pct,false,true,true)
    for i=1,3 do
     assert.are_not.equal("shoot",c[i])
     if pct==0.05 then assert.are.equal("shoot",b[i],"positive trained-but-unequipped defect") end
    end
   end)
  end
 end
end)

-- Unlocked OOM is the primary new regression: no LossOfControl event.
describe("Shadow unlocked zero-Mana equipment boundary",function()
 for _,clock in ipairs({1000,7200}) do
  for _,wand in ipairs({false,true}) do
   it("unlocked OOM "..clock.." wand="..tostring(wand),function()
    trial("shipped",clock,0,wand,false,not wand)
    local b=trial("current",clock,0,wand,false,not wand)
    local c=trial("alternative",clock,0,wand,false,not wand)
    for i=1,3 do
     assert.are.equal("shoot",b[i],"positive zero-Mana fallback control")
     if wand then assert.are.equal(b[i],c[i],"equipped-wand parity")
     else assert.are_not.equal("shoot",c[i],"cannot recommend a missing weapon") end
    end
   end)
  end
 end
end)

local loop=require("Game.harness.loop")
local smite=require("Forever.helpers.priest_world").Smite
local shadow={shadow_word_pain=true,devouring_plague=true,mind_blast=true,mind_flay=true,shadow_word_death=true,vampiric_embrace=true}
local offensive={shadow_word_pain=true,devouring_plague=true,mind_blast=true,mind_flay=true,shadow_word_death=true,smite=true}
local function combat(profile,seed,lane)
 local zero=lane=="zero_no_wand" or lane=="zero_wand"
 local unequipped=lane=="trained_no_wand" or lane=="trained_no_wand_normal" or lane=="zero_no_wand"
 local wand=lane~="no_wand" and not unequipped
 local locked=not zero and lane~="normal" and lane~="low_normal" and lane~="trained_no_wand_normal"
 local initial=stock.WORLD.max*(zero and 0 or ((lane=="low" or lane=="low_normal" or unequipped) and 0.05 or 1))
 local lockEnd=loop.PULL+(lane=="short_lock" and 4 or 12)
 local v={badWand=0,wandRequires=0,wandClock=0,shot=0,shotLocked=0,shootPress=0,normal=0,raw=0,ties=0,otherRefused=0,short=0,blocked=0,tap=0,clips=0,after=0}
 local C=setmetatable({WORLD=setmetatable({power=initial,ranged=wand and smite.WORLD.ranged or nil,
 distance=20,mobHealth=1e9,script=function(W,e) stock.WORLD.script(W,e);W.moveTo(e,20) end},{__index=stock.WORLD}),
 OBSERVE=setmetatable({plainPower={[0]="ooc"},powerMax=true},{__index=stock.OBSERVE})},{__index=stock})
 C.character=function()
  local c=stock.character()
  if unequipped then c.known[#c.known+1]=5019 end
  if wand then c.known[#c.known+1]=5019;c.items={[18]={249385,"Brilliant Wand","INVTYPE_RANGEDRIGHT",2,19}} end
  return c
 end
 -- Smite resolver owns the released wand effect and channel length; no
 -- reimplementation, no live damage claim. Initialise the released kit map.
 smite.character()
 C.resolve=function(key,H,e)
  local p=key=="shoot" and smite.resolve(key,H) or stock.resolve(key,H)
  if key=="shoot" then
   local requireOld=p.requires
   p.requires=function(W,e)
    if not wand then return false,"no wand" end
    if requireOld then return requireOld(W,e) end
    return true
   end
   local effect=p.channel.effect
   p.channel.effect=function(W,e,...)
    if e.kind=="player" then
     v.shot=v.shot+1
     if locked and W.t>=loop.PULL and W.t<lockEnd then v.shotLocked=v.shotLocked+1 end
    end
    return effect(W,e,...)
   end
  elseif shadow[key] then
   local old=p.requires
   p.requires=function(W,e)
    if locked and W.t<lockEnd then return false,"shadow school locked" end
    if old then return old(W,e) end
    return true
   end
  end
  return p
 end
 C.usable=function(H)
  local a=stock.usable(H)
  -- Source world legality checked independently in resolve.requires; the
  -- plain LoC read, rather than extra privileged cooldown/usable writes,
  -- is how the actual priority learns of the lockout.
  if wand then a[#a+1]={5019,function() return true,false end} end
  return a
 end
 local orig=fake.new;local clients={}
 fake.new=function()
  local api,ctl=orig();local entry={ctl=ctl};clients[#clients+1]=entry
  api.C_LossOfControl.GetActiveLossOfControlDataCount=function()
   return locked and entry.start and ctl.now>=entry.start and ctl.now<entry.start+lockEnd and 1 or 0
  end
  api.C_LossOfControl.GetActiveLossOfControlData=function(i)
   if i==1 and entry.start then return {lockoutSchool=32,startTime=entry.start,duration=lockEnd,locType="SCHOOL_INTERRUPT"} end
  end
  return api,ctl
 end
 local ok,L=pcall(loop.new,C);fake.new=orig;assert.is_true(ok,tostring(L))
 for _,x in ipairs(clients) do x.start=x.ctl.now+loop.GAP end
 local H=L.us;install(H,profile)
 if wand then H.ctl.ranged={1.2,52,82,0,0,1} end
 local obs=require("Game.harness.observer");local oldNew=obs.new;local snapshot
 obs.new=function(W,k)
  if not snapshot then
   local e=W.ents[1];assert.are.equal(initial,e.power)
   snapshot=W.emit({kind="gain",src=e,pt=0,rage=0});assert.are.equal(initial,snapshot.power)
  end
  return oldNew(W,k)
 end
 local installed=false
 local good,rr=pcall(loop.run,L,seed,{duration=45,on=function(w)
  if installed then return end;installed=true
  local press=w.W.press
  w.W.press=function(e,key,p)
   local pre=w.W.res(e,p.pt);local left=(e.castUntil or 0)-w.W.t;local settled=not e.hardSpell and not e.channel
   local oldChannel=e.channel
   local accepted,why=press(e,key,p)
   if e==w.us and w.W.t>=loop.PULL then
    if not wand and key=="shoot" then
     v.badWand=v.badWand+1
     assert.is_false(accepted,"cannot shoot without a wand")
     if why=="requires:no wand" then v.wandRequires=v.wandRequires+1
     elseif why=="casting" and settled and left>0 and left<=loop.TIE then v.wandClock=v.wandClock+1
     else error("unexpected unequipped Shoot refusal: "..tostring(why).." remainder="..tostring(left).." settled="..tostring(settled)) end
    end
    if zero and accepted and offensive[key] and not v.firstPaid and (p.cost or 0)>0 then
     v.firstPaid={t=w.W.t,key=key,pre=pre,cost=p.cost}
     print("SHADOW_OOM_FIRST_PAID",profile,seed,lane,w.W.t,key,pre,p.cost)
    end
    if (p.cost or 0)>pre+1e-6 then v.short=v.short+1 end
    if locked and w.W.t<lockEnd and shadow[key] then v.blocked=v.blocked+1 end
    if accepted and key=="shoot" then v.shootPress=v.shootPress+1 end
    if lane=="low" or lane=="low_normal" or lane=="short_lock" then
     if accepted then print("SHADOW_WAND_ACCEPT",profile,seed,lane,w.W.t,key,pre,e.power,tostring(w.W.t<lockEnd and locked),p.cost or 0,tostring(oldChannel~=nil)) end
    end
    if accepted and oldChannel and oldChannel.spell==5019 and oldChannel.ends>w.W.t+1e-9 and e.channel~=oldChannel then v.clips=v.clips+1 end
    if not accepted then
     v.raw=v.raw+1
     if why=="casting" and settled and left>0 and left<=loop.TIE then v.ties=v.ties+1 else v.otherRefused=v.otherRefused+1 end
     print("SHADOW_WAND_REFUSAL",profile,seed,lane,key,why,w.W.t,string.format("%.17g",left),tostring(settled))
    end
   end
   return accepted,why
  end
 end},{{H=H}})
 obs.new=oldNew;assert.is_true(good,tostring(rr));assert.is_table(snapshot)
 assert.are.equal(0,rr.errors);assert.are.equal(0,rr.raises)
 local keys={};for k,ids in pairs(stock.IDS) do for _,id in ipairs(ids) do keys[id]=k end end
 for _,ev in ipairs(rr.W.truth) do
  if ev.kind=="cast" and ev.src==rr.us and ev.t>=loop.PULL then
   local key=keys[ev.spell]
   if offensive[key] then v.normal=v.normal+1;if ev.t>=lockEnd then v.after=v.after+1 end end
   if key=="dark_sacrifice" or key=="shadow_word_death" then v.tap=v.tap+1 end
  end
 end
 v.mana=rr.us.power;v.counts=rr.pressedBy
 print("SHADOW_WAND_F3",profile,seed,lane,v.shot,v.shotLocked,v.shootPress,v.normal,v.after,v.raw,v.short,v.blocked,v.clips,v.tap,v.mana,v.ties,v.otherRefused,v.badWand,v.wandRequires,v.wandClock)
 return v
end
describe("Shadow actual wand shots and post-lockout progression",function()
 for _,seed in ipairs({94711,94721,94733}) do
  for _,lane in ipairs({"locked","normal","low","low_normal","short_lock","no_wand","trained_no_wand","trained_no_wand_normal"}) do
   it(seed.." "..lane,function()
    combat("shipped",seed,lane)
    local b=combat("current",seed,lane);local c=combat("alternative",seed,lane)
    assert.are.equal(0,c.short);assert.are.equal(0,c.blocked);assert.are.equal(0,c.tap)
    assert.are.equal(0,c.badWand);assert.are.equal(0,c.otherRefused)
    assert.is_true(c.raw<=b.raw,"no added refused presses");assert.is_true(c.after>=3,"actual spell recovery")
    if lane=="trained_no_wand" or lane=="trained_no_wand_normal" then
     assert.is_true(b.wandRequires>0,"positive independent equipment refusal")
     assert.are.equal(b.badWand,b.wandRequires+b.wandClock,"classify every invalid equipment request")
     assert.are.equal(0,c.wandRequires);assert.are.equal(0,c.wandClock)
     assert.are.equal(0,c.shot);assert.are.equal(0,b.shot)
     assert.is_true(c.normal>=3)
     assert.is_true(c.after>=b.after,"post-lockout offensive completion not reduced")
    else
     assert.are.equal(0,b.otherRefused)
     assert.are.same(b.counts,c.counts,"unaffected accepted action parity")
     assert.are.equal(b.shot,c.shot);assert.are.equal(b.mana,c.mana)
     assert.are.equal(b.raw,c.raw)
    end
   end)
  end
 end
end)

-- Reproduce the unresolved zero-Mana icon without assuming a new guard is needed.
describe("Shadow zero-Mana readiness versus actual progression",function()
 for _,clock in ipairs({1000,7200}) do
  it("published first record at "..clock,function()
   for _,profile in ipairs({"shipped","alternative"}) do
    local q=trial(profile,clock,0,false,false,true)
    for i=1,3 do
     local rec=q["readiness"..i]
     if rec.action=="mind_flay" then
      assert.is_number(rec.delay);assert.is_number(rec.cost)
      assert.is_false(rec.focus,"no observed Inner Focus in paid diagnostic")
      assert.is_true(rec.cost>0,"paid Mind Flay sentinel")
      assert.is_true(rec.delay>loop.REACT,"paid ready-now icon with zero observed Mana")
     end
    end
   end
  end)
 end
 for _,seed in ipairs({94711,94721,94733}) do
  for _,lane in ipairs({"zero_no_wand","zero_wand"}) do
   it(seed.." "..lane,function()
    local shipped=combat("shipped",seed,lane)
    local b=combat("current",seed,lane)
    local c=combat("alternative",seed,lane)
    print("SHADOW_OOM_MATCH",seed,lane,shipped.normal,b.normal,c.normal,shipped.shot,b.shot,c.shot,shipped.raw,b.raw,c.raw,shipped.short,b.short,c.short,shipped.mana,b.mana,c.mana)
    assert.are.equal(0,c.short,"actual pre-press Mana shortage")
    assert.are.equal(0,c.badWand);assert.are.equal(0,c.otherRefused)
    assert.are.equal(0,c.tap);assert.are.equal(0,c.blocked)
    assert.is_table(c.firstPaid,"paid recovery must actually occur")
    assert.is_true(c.firstPaid.pre+1e-6>=c.firstPaid.cost)
    assert.is_true(c.normal>=3,"actual paid follow-ons")
    if lane=="zero_wand" then
     assert.are.same(b.counts,c.counts);assert.are.equal(b.mana,c.mana)
     assert.are.equal(b.raw,c.raw);assert.are.equal(b.shot,c.shot)
    else assert.are.equal(0,c.shot) end
   end)
  end
 end
end)
