-- Shadow wand final-tail hypothesis, independently controlled client observation.
-- No stored candidate, no upstream modifications; complete in-memory alternative.
local headless=require("Game.harness.headless")
local fake=require("Game.State.helpers.fake_api")
local stock=require("Forever.helpers.priest_world").Shadow
local root=assert(os.getenv("APLFOREVER_ROOT"))
local f=assert(io.open(root.."/roles/Priest/Current/APL_Priest_Shadow_v1.0_Draft.txt","rb"))
local current=assert(f:read("*a"));f:close()
local old="actions.final_fallback+=/shoot,if=action.shoot.known&mana.pct_lo<12&!action.shoot.channeling&!action.mind_flay.channeling"
local new="actions.final_fallback+=/shoot,if=action.shoot.known&!action.shoot.channeling&!action.mind_flay.channeling"
local at=assert(current:find(old,1,true))
assert.is_nil(current:find(old,at+#old,1,true))
local alt=current:sub(1,at-1)..new..current:sub(at+#old)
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
local function trial(profile,clock,pct,wand,lock)
 local ch=stock.character()
 ch.power.value=ch.power.max*pct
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
  assert.are.equal(wand,not not S.action.shoot.known,"actual wand known")
  assert.is_true(S.buff.shadowform.up,"actual form observation")
  print("SHADOW_WAND",profile,clock,pct,tostring(wand),tostring(lock),i,out[i],S.mana.pct_lo,tostring(S.locked_out_shadow),tostring(S.action.shoot.known))
  if not wand then assert.are_not.equal("shoot",out[i]) end
  if lock and pct==1 then assert.is_true(S.mana.pct_lo>=12,"isolate non-Mana block, not original gate") end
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
    if pct==1 and wand and lock then
     for i=1,3 do assert.are_not.equal("shoot",b[i]);assert.are.equal("shoot",c[i]) end
     assert.are.equal(b.recovered,c.recovered)
     assert.are_not.equal("shoot",c.recovered)
    else
     for i=1,3 do assert.are.equal(b[i],c[i],"unaffected first recommendation") end
     if lock then assert.are.equal(b.recovered,c.recovered) end
    end
   end)
  end
 end
end)
