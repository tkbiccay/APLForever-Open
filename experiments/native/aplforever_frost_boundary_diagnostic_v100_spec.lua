-- Diagnostic only: PR225 remains failed/closed. No APL is published here.
-- T1/T2 from independent static review, 2026-12-14. Never interpret a passing
-- diagnostic execution as a passed castability or promotion gate.
return function(describe,it,assert)
 local headless=require("Game.harness.headless")
 local loop=require("Game.harness.loop")
 local stock=require("Forever.helpers.mage_world").Frost
 local root=assert(os.getenv("APLFOREVER_ROOT"))
 local f=assert(io.open(root.."/roles/Mage/Current/APL_Mage_Frost_v1.0_Draft.txt","rb"))
 local current=assert(f:read("*a"));f:close()
 local anchor="actions=call_action_list,name=defensives,if=toggle.defensives"
 local i,j=current:find(anchor,1,true);assert.is_number(i)
 -- Reconstructed bytes checked against exact PR225 candidate before commit.
 -- SHA256 7e1e5ae03f77b8ff1055e5728779bd609ce5d66850b1c1bf9958caaf757e9fd8.
 local candidate=current:sub(1,i-1).."actions=call_action_list,name=interrupts,if=toggle.interrupts&combat>0\nactions+=/call_action_list,name=defensives,if=toggle.defensives"..current:sub(j+1)..
 "\nactions.interrupts=counterspell,use_off_gcd=1,if=action.counterspell.known&toggle.interrupts&combat>0&target.casting&action.counterspell.in_range&mana.lo>=action.counterspell.cost\n"
 local unguarded,n=current:gsub("&!action%.blizzard%.channeling","")
 assert.are.equal(1,n,"one Blizzard guard only")
 local apl={current=current,candidate=candidate,unguarded=unguarded}
 local function install(H,profile)
  local hk=H.Hekili
  assert.are.same({},H.loadErrors);assert.are.same({},hk.Class.loadErrors or {})
  if profile~="shipped" then
   local lists,warnings=hk:ImportSimcAPL("Mage_Frost","FrostDiagnostic-"..profile,apl[profile],stock.PACK)
   assert.is_table(lists.default);assert.is_table(lists.final_fallback)
   if profile=="candidate" then assert.is_table(lists.interrupts) end
   assert.is_falsy((warnings or ""):find("Unsupported action",1,true))
   assert.is_falsy((warnings or ""):find("Unknown key",1,true))
   hk.DB.profile.packs[stock.PACK].lists=lists;hk:LoadScripts();hk:ReviewPacks()
   for k in pairs(lists) do assert.is_true(hk:IsListActive(stock.PACK,k),k) end
  end
  local t=hk.DB.profile.toggles
  t.cooldowns.value=false;t.cooldowns.override=false;t.cooldowns.infusion=false
  t.minor_cooldowns.value=false;t.minor_cooldowns.override=false
  t.defensives.value=false;t.interrupts.value=false;t.movement.value=false;t.potions.value=false;t.potions.override=false
  t.mode.value="single"
  return t
 end
 -- T1: transition a real test API observation after two warm updates.
 -- Only the full-refresh diagnostic arm writes the engine's fullNext.
 local function transition(profile,mode)
  local char=stock.character()
  char.power={type=0,token="MANA",max=char.power.max,value=char.power.max}
  local H=headless.new({character=char,pack=stock.PACK})
  local hk=H.Hekili;local t=install(H,profile)
  t.interrupts.value=true;t.interrupts.separate=mode~="inline"
  H.ctl.exists.target=true;H.ctl.inRange.target=true;H.ctl.distance.target=20
  H.ctl.power[0]=char.power.max
  H.Fire("PLAYER_TARGET_CHANGED");H.Fire("SPELL_UPDATE_USABLE")
  H.ctl.combat=true;H.Fire("PLAYER_REGEN_DISABLED");H.Fire("UNIT_POWER_UPDATE","player","MANA")
  local phase=0;local observations={}
  for _,name in ipairs({"Primary","Interrupts"}) do
   assert.is_true(hk.Engine.Subscribe(name,function()
    local S=hk.State;local o=hk.Engine.Output[name]
    local rec=o and o.count>0 and o.recs[1]
    -- State.lua L516 exports the same native UnitPower facade that the
    -- full reset reads at L6914. Read-only diagnostic, not an APL expression.
    -- Output callbacks may run after simulated resource changes; cache alone
    -- is NOT the observed pool. Do not reset or feed this value into selection.
    local observed,observedLo=S.UnitPower("player",0)
    local row={phase=phase,display=name,power=H.ctl.power[0],cached=S.mana.actual,
     observed=observed,observedLo=observedLo or observed,
     floor=S.mana.actual_lo,key=rec and rec.actionName or "NO_ACTION",
     delay=rec and rec.delay or -1,cost=rec and rec.cost or -1,
     pickFloor=rec and rec.floors and rec.floors.mana or -1}
    observations[#observations+1]=row
    print("FROST_T1",profile,mode,row.phase,row.display,row.power,row.cached,row.floor,row.key,row.delay,row.cost,row.pickFloor,row.observed,row.observedLo)
   end))
  end
  local start=H.ctl.now
  for k=1,8 do
   phase=k
   if k==3 then
    -- Deliberate isolated API transition, not a claimed completed game cast.
    H.ctl.power[0]=0;H.Fire("UNIT_POWER_UPDATE","player","MANA")
    H.ctl.targetCast={bar=42,channel=false}
    H.Fire("UNIT_SPELLCAST_START","target",nil,nil,42)
    H.Fire("UNIT_SPELLCAST_INTERRUPTIBLE","target")
   end
   if mode=="full-refresh" then hk.State.fullNext=true end
   local ok,err=headless.cycle(H,start+k*0.4)
   assert.is_true(ok,tostring(err));assert.are.same({},H.errors)
  end
  local warm,zeroPrimary,first,late=0,0,0,0
  for _,row in ipairs(observations) do
   if row.display=="Primary" and row.phase<=2 and row.observedLo>=100 then warm=warm+1 end
   if row.display=="Primary" and row.phase>=3 and row.observed==0 and row.observedLo==0 then zeroPrimary=zeroPrimary+1 end
   if row.phase>=3 and row.key=="counterspell" then
    if row.phase==3 then first=first+1 else late=late+1 end
    print("FROST_T1_CASTABILITY_FAILED",profile,mode,row.phase,row.display,row.power,row.cached,row.delay,row.pickFloor)
   end
  end
  assert.is_true(warm>0,"warm Primary resource observation missing")
  assert.is_true(zeroPrimary>0,"zero Mana did not reach native Primary state")
  -- Normal arm records the outcome, including failure, rather than waiving it.
  -- Counterfactual must actually suppress picks to support the proposed cause.
  if mode=="full-refresh" then assert.are.equal(0,first+late,"full-refresh counterfactual not clean") end
  print("FROST_T1_CLASSIFICATION",profile,mode,first,late,
   first+late>0 and "CASTABILITY_FAILED" or "NO_FALSE_PICK_OBSERVED")
  return {first=first,late=late}
 end
 describe("Frost T1 diagnostic only: recurring resource refresh",function()
  for _,profile in ipairs({"candidate","shipped"}) do
   for _,mode in ipairs({"normal","full-refresh","inline"}) do
    it(profile.." "..mode,function() transition(profile,mode) end)
   end
  end
 end)
 -- T2: identical world seeds, only the Blizzard channeling predicate removed
 -- in the in-memory alternative. Read truth AFTER selection for scoring only.
 local function progression(profile,seed)
  local C=setmetatable({SCENARIO="game",WORLD=setmetatable({power=6348,attackers=3,distance=4,mobHealth=1e9},{__index=stock.WORLD})},{__index=stock})
  local L=loop.new(C);local H=L.us;local hk=H.Hekili;local t=install(H,profile)
  t.interrupts.value=true;t.interrupts.separate=false;t.mode.value="aoe"
  assert(hk.DB.profile.specs[hk.State.spec.id]).aoe=3;hk:SettingsChanged()
  local installed=false;local observed=0;local failures={};local boundary=0
  local r=loop.run(L,seed,{duration=45,on=function(w,_,time)
   if time>=loop.PULL and hk.State.active_enemies>=3 then observed=observed+1 end
   if installed then return end;installed=true
   local press=w.W.press
   w.W.press=function(e,key,p)
    local now=w.W.t;local ch=e.channel;local ends=e.castUntil or 0
    local spell=ch and ch.spell or e.hardSpell or -1
    local chanEnd=ch and ch.ends or -1
    local nextTick=ch and math.min(ch.t0+(ch.n+1)*ch.tick,ch.ends) or -1
    local remaining=ends-now
    local tickRemaining=nextTick-now
    local mana=e.power
    local rec=hk.Engine.Output.Primary.recs[1]
    local selected=rec and rec.actionName or "none";local delay=rec and rec.delay or -1
    -- This is post-selection state, NOT a claim to have sampled the APL walk.
    local postChannel=hk.State.action.blizzard.channeling
    local good,why=press(e,key,p)
    if e==w.us and now>=loop.PULL then
     if not good then
      local inWindow=ch~=nil and why=="casting" and
       ((remaining>0 and remaining<=w.W.QUEUE+1e-9) or
        (tickRemaining>0 and tickRemaining<=w.W.QUEUE+1e-9))
      if inWindow then boundary=boundary+1 end
      failures[#failures+1]={key=key,why=why,time=now,channel=ch~=nil,
       remaining=remaining,tickRemaining=tickRemaining,boundary=inWindow}
      print("FROST_T2_REFUSAL",profile,seed,now,key,tostring(why),
       mana,p.cost,selected,delay,tostring(p.clip),spell,chanEnd,nextTick,
       remaining,tickRemaining,tostring(postChannel),w.W.QUEUE,tostring(inWindow))
     elseif key=="blizzard" or (ch and remaining<=w.W.QUEUE+1e-9) then
      print("FROST_T2_ACCEPT",profile,seed,now,key,spell,chanEnd,remaining,tickRemaining,tostring(postChannel))
     end
    end
    return good,why
   end
  end},{{H=H}})
  assert.are.equal(0,r.errors);assert.are.equal(0,r.raises);assert.is_true(observed>0)
  local raw=0;for _,count in pairs(r.refused or {}) do raw=raw+count end
  local counts=r.pressedBy or {}
  assert.are.equal(raw,#failures,"all raw refusals must be captured")
  assert.are.equal(0,counts.counterspell or 0)
  assert.is_true((counts.blizzard or 0)>0,"Blizzard must actually be exercised")
  print("FROST_T2_PROGRESS",profile,seed,raw,boundary,counts.blizzard or 0,counts.frostbolt or 0,r.us.power,
   raw>0 and "CASTABILITY_FAILED" or "NO_RAW_REFUSALS")
  return {raw=raw,boundary=boundary,failures=failures,counts=counts}
 end
 describe("Frost T2 diagnostic only: channel boundary",function()
  for _,seed in ipairs({30417,30503,30509}) do
   it(tostring(seed),function()
    local a,b,c=progression("current",seed),progression("unguarded",seed),progression("shipped",seed)
    local label="UNRESOLVED"
    if a.raw==0 then label="BASELINE_NOT_REPRODUCED"
    elseif a.raw==a.boundary and b.raw==0 then label="GUARD_REMOVAL_HYPOTHESIS_SUPPORTED"
    elseif a.raw>0 and b.raw>0 and c.raw>0 and
     a.raw==a.boundary and b.raw==b.boundary and c.raw==c.boundary then label="SHARED_BOUNDARY_HYPOTHESIS_SUPPORTED" end
    print("FROST_T2_CLASSIFICATION",seed,label,a.raw,b.raw,c.raw)
    -- No safety waiver: this measures signatures, not permission to publish.
    -- Exact refused actions and times require inspection across all seeds.
   end)
  end
 end)
end
